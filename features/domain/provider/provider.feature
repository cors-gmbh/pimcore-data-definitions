@domain @data_definitions_provider
Feature: Reading the rows of an import from its source
  In order to import from files, assets, storages and databases
  As a developer of an import
  I want the provider of an import definition to read the rows and to offer their columns for the mapping

  Background:
    Given there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "name"
    And there is an import definition "Products" for definition
    And there is an asset "/example.xml" with the content:
      """
      <products>
        <product sku="A-1"><name>Chair</name></product>
      </products>
      """
    And there is a database table "behat_products" with the rows:
      | sku | name  |
      | A-1 | Chair |
      | A-2 | Table |

  Scenario Outline: The <type> provider offers the columns of its configuration for the mapping
    Given the import definition uses the provider "<type>" configured with <config>
    Then the import definition should offer the columns "<columns>"

    Examples:
      | kind     | type         | config                                                                                                                                                                                                                                  | columns   |
      | provider | csv          | {"csvExample": "sku;name\nA-1;Chair", "delimiter": ";", "enclosure": "\"", "csvHeaders": ""}                                                                                                                                            | sku, name |
      | provider | excel        | {"exampleFile": "", "excelHeaders": "sku,name"}                                                                                                                                                                                         | sku, name |
      | provider | json         | {"jsonExample": "[{\"sku\": \"A-1\", \"name\": \"Chair\"}]"}                                                                                                                                                                            | sku, name |
      | provider | raw          | {"headers": "sku,name"}                                                                                                                                                                                                                 | sku, name |
      | provider | sql          | {"query": "SELECT sku, name FROM behat_products"}                                                                                                                                                                                       | sku, name |
      | provider | external_sql | {"host": "%database(host)%", "port": "%database(port)%", "username": "%database(user)%", "password": "%database(password)%", "database": "%database(dbname)%", "adapter": "pdo_mysql", "query": "SELECT sku, name FROM behat_products"} | sku, name |

  # Suspected bug: the xml provider offers the raw "@attributes" array of the example element as a column of its own
  # next to the "attr_" columns it derives from it, a column that cannot be mapped to a field.
  @wip
  Scenario Outline: The xml provider offers the elements and attributes of the example file as columns
    Given the import definition uses the provider "<type>" configured with <config>
    Then the import definition should offer the columns "<columns>"

    Examples:
      | kind     | type | config                                                                                      | columns        |
      | provider | xml  | {"exampleFile": "%asset(/example.xml)%", "exampleXPath": "//product", "xPath": "//product"} | name, attr_sku |

  Scenario: Every import provider is covered by an example
    Then every type of the "import provider" registry should be covered by the examples of this feature

  Scenario: The csv provider reads the rows of a file with the delimiter and enclosure of its configuration
    Given the import definition uses the provider "csv" with the configuration:
      | key       | value |
      | delimiter | ;     |
      | enclosure | '     |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    And there is a file "products.csv" with the content:
      """
      sku;name
      A-1;'Chair; red'
      A-2;Table
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | name       |
      | A-1 | Chair; red |
      | A-2 | Table      |

  Scenario: The excel provider reads the first sheet of a spreadsheet, the first row are the column names
    Given the import definition uses the provider "excel"
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    And there is a spreadsheet "products.xlsx" with the rows:
      | sku | name  | ignored |
      | A-1 | Chair | x       |
      | A-2 |       |         |
    When I import the file "products.xlsx" with the import definition
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |
      | A-2 | null  |

  Scenario: The json provider reads a list of objects
    Given the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "name": "Chair"}, {"sku": "A-2", "name": "Table"}]
      """
    When I import the file "products.json" with the import definition
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |
      | A-2 | Table |

  Scenario: The json provider imports nothing from a file that does not exist
    Given the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
    When I import the file "missing.json" with the import definition
    Then there should be 0 objects of definition

  Scenario: The xml provider reads the elements of its xpath, attributes with the prefix "attr_"
    Given the import definition uses the provider "xml" with the configuration:
      | key   | value     |
      | xPath | //product |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | attr_sku   | sku      | true    |
      | name       | name     | false   |
    And there is a file "products.xml" with the content:
      """
      <?xml version="1.0" encoding="UTF-8"?>
      <catalog>
        <products>
          <product sku="A-1"><name><![CDATA[Chair & co]]></name></product>
          <product sku="A-2"><name>Table</name></product>
        </products>
        <product-groups>
          <product sku="G-1"><name>Group</name></product>
        </product-groups>
      </catalog>
      """
    When I import the file "products.xml" with the import definition
    Then the objects of definition should be:
      | sku | name       |
      | A-1 | Chair & co |
      | A-2 | Table      |
      | G-1 | Group      |

  Scenario: The raw provider imports the rows of the params
    Given the import definition uses the provider "raw" with the configuration:
      | key     | value    |
      | headers | sku,name |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    When I run the import definition with the params:
      | key  | value                                                              |
      | data | [{"sku": "A-1", "name": "Chair"}, {"sku": "A-2", "name": "Table"}] |
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |
      | A-2 | Table |

  Scenario: The sql provider imports the rows of its query on the Pimcore database
    Given the import definition uses the provider "sql" with the configuration:
      | key   | value                                                                 |
      | query | SELECT sku, UPPER(name) AS name FROM behat_products WHERE sku = 'A-2' |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    When I run the import definition with the params:
      | key | value |
    Then the objects of definition should be:
      | sku | name  |
      | A-2 | TABLE |

  Scenario: The external_sql provider imports the rows of its query on the database of its configuration
    Given the import definition uses the provider "external_sql" with the configuration:
      | key      | value                                |
      | host     | %database(host)%                     |
      | port     | %database(port)%                     |
      | username | %database(user)%                     |
      | password | %database(password)%                 |
      | database | %database(dbname)%                   |
      | adapter  | pdo_mysql                            |
      | query    | SELECT sku, name FROM behat_products |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    When I run the import definition with the params:
      | key | value |
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |
      | A-2 | Table |

  Scenario: A file provider reads the file of an asset
    Given there is an asset "/imports/products.json" with the content:
      """
      [{"sku": "A-1", "name": "Chair"}]
      """
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    When I run the import definition with the params:
      | key   | value                  |
      | asset | /imports/products.json |
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |

  Scenario: A file provider reads a file of a storage
    Given there is an asset "/imports/products.json" with the content:
      """
      [{"sku": "A-1", "name": "Chair"}]
      """
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | false   |
    When I run the import definition with the params:
      | key     | value                 |
      | storage | pimcore.asset.storage |
      | file    | imports/products.json |
    Then the objects of definition should be:
      | sku | name  |
      | A-1 | Chair |

  Scenario Outline: A file provider refuses a source that does not exist
    Given the import definition uses the provider "csv" with the configuration:
      | key       | value |
      | delimiter | ,     |
      | enclosure | "     |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
    When I try to run the import definition with the params:
      | key     | value     |
      | <key>   | <value>   |
      | <key 2> | <value 2> |
    Then the import should have failed with "<message>"

    Examples:
      | key     | value                 | key 2 | value 2     | message                                                         |
      | asset   | /imports/missing.csv  | other | x           | Asset "/imports/missing.csv" not found                          |
      | storage | pimcore.asset.storage | file  | missing.csv | File "missing.csv" in Storage "pimcore.asset.storage" not found |
      | other   | x                     | none  | x           | No file or asset given                                          |
