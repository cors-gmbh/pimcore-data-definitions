@domain @data_definitions_import
Feature: Importing objects
  In order to keep my objects in sync with an external source
  As a developer of an import
  I want each row of the source to create or update exactly one object

  Background:
    Given there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "name"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "csv" with the configuration:
      | key        | value |
      | csvExample | sku   |
      | delimiter  | ,     |
      | enclosure  | "     |
    And the import definition maps:
      | fromColumn | toColumn  | primary |
      | sku        | sku       | true    |
      | name       | name      | false   |
      | published  | published | false   |
    And there is a file "products.csv" with the content:
      """
      sku,name,published
      A-1,Chair,1
      A-2,Table,1
      A-3,Lamp,0
      """

  Scenario: Every row creates an object
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | name  | published |
      | A-1 | Chair | true      |
      | A-2 | Table | true      |
      | A-3 | Lamp  | false     |

  Scenario: Importing again updates the objects with the same primary key instead of creating new ones
    Given I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,name,published
      A-1,Armchair,1
      A-4,Shelf,1
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | name     |
      | A-1 | Armchair |
      | A-2 | Table    |
      | A-3 | Lamp     |
      | A-4 | Shelf    |

  Scenario: A primary key made of two columns
    Given the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | name     | true    |
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,Chair
      A-1,Armchair
      """
    When I import the file "products.csv" with the import definition
    Then there should be 4 objects of definition

  Scenario: A columns missing in the source leaves the field of an existing object untouched
    Given I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku
      A-1
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | name      | Chair |
      | published | true  |

  Scenario: New objects are skipped
    Given I import the file "products.csv" with the import definition
    And the import definition skips new objects
    And there is a file "products.csv" with the content:
      """
      sku,name,published
      A-1,Armchair,1
      A-4,Shelf,1
      """
    When I import the file "products.csv" with the import definition
    Then there should be 3 objects of definition
    And the object of definition with the "sku" "A-1" should have:
      | name | Armchair |

  Scenario: Existing objects are skipped
    Given I import the file "products.csv" with the import definition
    And the import definition skips existing objects
    And there is a file "products.csv" with the content:
      """
      sku,name,published
      A-1,Armchair,1
      A-4,Shelf,1
      """
    When I import the file "products.csv" with the import definition
    Then there should be 4 objects of definition
    And the object of definition with the "sku" "A-1" should have:
      | name | Chair |

  Scenario: New objects are stored in the folder and under the key of the definition
    Given the import definition stores the objects in "/products/imported"
    And the import definition names the objects "@sku ~ '-' ~ name"
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should be at "/products/imported/A-1-Chair"
    And the object of definition with the "sku" "A-3" should be at "/products/imported/A-3-Lamp"

  Scenario: The folder can be an expression on the row
    Given the import definition stores the objects in "@'/products/' ~ (published == '1' ? 'active' : 'inactive')"
    And the import definition names the objects "@sku"
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should be at "/products/active/A-1"
    And the object of definition with the "sku" "A-3" should be at "/products/inactive/A-3"

  Scenario: Two rows with the same key get unique keys
    Given the import definition names the objects "product"
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | key       |
      | A-1 | product   |
      | A-2 | product_1 |
      | A-3 | product_2 |

  Scenario: Existing objects keep their key and folder unless the definition renames and relocates them
    Given the import definition stores the objects in "/products"
    And the import definition names the objects "@sku"
    And I import the file "products.csv" with the import definition
    And the import definition stores the objects in "/archive"
    And the import definition names the objects "@name"
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should be at "/products/A-1"

  Scenario: Existing objects are renamed and relocated
    Given the import definition stores the objects in "/products"
    And the import definition names the objects "@sku"
    And I import the file "products.csv" with the import definition
    And the import definition stores the objects in "/archive"
    And the import definition names the objects "@name"
    And the import definition renames existing objects
    And the import definition relocates existing objects
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should be at "/archive/Chair"
    And there should be 3 objects of definition

  Scenario: The CSV offset and limit params import a part of the file
    When I run the import definition with the params:
      | key    | value        |
      | file   | products.csv |
      | offset | 1            |
      | limit  | 1            |
    Then the objects of definition should be:
      | sku |
      | A-2 |

  # Suspected bug: with "csvHeaders" configured, CsvProvider::getData() builds its buffer with Writer::from(''), which
  # league/csv reads as a file path, so every import of a file without a header row fails with "Path must not be empty".
  @wip
  Scenario: A file without a header row uses the headers of the configuration
    Given the import definition uses the provider "csv" with the configuration:
      | key        | value              |
      | csvHeaders | sku,name,published |
      | delimiter  | ;                  |
      | enclosure  | "                  |
    And there is a file "products.csv" with the content:
      """
      B-1;"Desk; oak";1
      B-2;Stool;0
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | name      | published |
      | B-1 | Desk; oak | true      |
      | B-2 | Stool     | false     |

  Scenario: An import without a primary identifier fails
    Given the import definition maps:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I try to import the file "products.csv" with the import definition
    Then the import should have failed with "No primary identifier defined!"
    And there should be 0 objects of definition

  Scenario: The import stops at the first failing row
    Given the definition has a mandatory input field "ean"
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | ean        | ean      | false   |
    And there is a file "products.csv" with the content:
      """
      sku,ean
      A-1,4006381333931
      A-2,
      A-3,4006381333948
      """
    When I try to import the file "products.csv" with the import definition
    Then the import should have failed with "ean"
    And the objects of definition should be:
      | sku |
      | A-1 |

  Scenario: Without stopping on exceptions the failing row is skipped and the import goes on
    Given the definition has a mandatory input field "ean"
    And the import definition does not stop on exceptions
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | ean        | ean      | false   |
    And there is a file "products.csv" with the content:
      """
      sku,ean
      A-1,4006381333931
      A-2,
      A-3,4006381333948
      """
    When I try to import the file "products.csv" with the import definition
    Then the import should not have failed
    And the objects of definition should be:
      | sku |
      | A-1 |
      | A-3 |

  Scenario: Omitting the mandatory check saves objects with empty mandatory fields
    Given the definition has a mandatory input field "ean"
    And the import definition omits the mandatory check
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | ean        | ean      | false   |
    And there is a file "products.csv" with the content:
      """
      sku,ean
      A-1,
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | ean  |
      | A-1 | null |

  Scenario: An object found twice by its primary key fails the row
    Given there is an instance of behat-class "Product" with key "first"
    And the object-instance has following values:
      | key | value | type  |
      | sku | A-1   | input |
    And there is an instance of behat-class "Product" with key "second"
    And the object-instance has following values:
      | key | value | type  |
      | sku | A-1   | input |
    When I try to import the file "products.csv" with the import definition
    Then the import should have failed with "Object with the same primary key was found multiple times"
