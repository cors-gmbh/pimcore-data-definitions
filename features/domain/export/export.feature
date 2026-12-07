@domain @data_definitions_export
Feature: Exporting objects into files
  In order to hand product data to other systems
  As a developer of an export
  I want an export definition to fetch objects, read their values with getters and interpreters and write them in the
  format of its provider

  Background:
    Given the site operates on a store in "Austria"
    And there is a classification store group "Technical" with the input keys "weight, color"
    And there is a pimcore field-collection "Price"
    And the definition has a input field "code"
    And the definition has a input field "amount"
    And there is a pimcore class "Product"
    And the definitions parent class is set to "Instride\Bundle\DataDefinitionsBundle\Behat\Model\StorePriceProduct"
    And the definition has a input field "sku"
    And the definition has a textarea field "storePrices"
    And the definition has a localized input field "name"
    And the definition has a classification store field "specs"
    And the definition has a field-collection field "prices" for field-collection "Price"
    And the definition has a brick field "dimensions"
    And there is a pimcore brick "Dimensions"
    And the definition has a input field "width"
    And the definition is allowed for behat-class "Product" in field "dimensions"
    And there is an import definition "Products" for behat-class "Product"
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition stores the objects in "@'/products' ~ folder"
    And the import definition names the objects "@sku"
    And the import definition maps:
      | fromColumn | toColumn                            | primary | interpreter | setter               | setterConfig                                                                                                        |
      | sku        | sku                                 | true    |             |                      |                                                                                                                     |
      | name       | name                                | false   |             | localizedfield       | {"language": "de"}                                                                                                  |
      | weight     | specs~weight                        | false   |             | classificationstore  | {"field": "specs", "keyConfig": "%classification-key(weight)%", "groupConfig": "%classification-group(Technical)%"} |
      | amount     | fieldcollection~prices~Price~amount | false   |             | fieldcollection      | {"field": "prices", "class": "%class(Price)%", "keys": "code:code"}                                                 |
      | width      | brick~dimensions~Dimensions~width   | false   |             | objectbrick          | {"brickField": "dimensions", "class": "%class(Dimensions)%"}                                                        |
      | price      | storePrice                          | false   |             | coreshop_store_price | {"stores": ["%store(Austria)%"]}                                                                                    |
      | published  | published                           | false   | checkbox    |                      |                                                                                                                     |
    And there is a file "products.json" with the content:
      """
      [
        {"sku": "A-1", "name": "Stuhl", "weight": "12 kg", "code": "EUR", "amount": "10", "width": "40", "price": 1050, "published": "1", "folder": ""},
        {"sku": "B-2", "name": "Tisch", "weight": "30 kg", "code": "EUR", "amount": "20", "width": "120", "price": 2050, "published": "1", "folder": ""},
        {"sku": "C-3", "name": "Lampe", "weight": "2 kg", "code": "EUR", "amount": "5", "width": "15", "price": 500, "published": "1", "folder": "/archive"},
        {"sku": "D-4", "name": "Regal", "weight": "50 kg", "code": "EUR", "amount": "80", "width": "90", "price": 8000, "published": "0", "folder": ""}
      ]
      """
    And I import the file "products.json" with import definition "Products"
    And there is an export definition "Export" for behat-class "Product"

  Scenario Outline: The <type> export provider writes every published object
    Given the export definition uses the provider "<type>" configured with <config>
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
      | key        | key      |
    When I export the export definition into the file "<file>"
    Then the exported rows of "<file>" should be:
      | sku | key |
      | A-1 | A-1 |
      | B-2 | B-2 |
      | C-3 | C-3 |

    Examples:
      | kind     | type  | file          | config                                |
      | provider | csv   | products.csv  | {"delimiter": ",", "enclosure": "\""} |
      | provider | json  | products.json | {}                                    |
      | provider | xml   | products.xml  | {}                                    |
      | provider | excel | products.xlsx | {}                                    |

  Scenario Outline: The <type> getter
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn   | toColumn | getter | getterConfig |
      | sku          | sku      |        |              |
      | <fromColumn> | value    | <type> | <config>     |
    When I export the export definition into the file "products.json" with the params:
      | key       | value       |
      | condition | sku = 'A-1' |
    Then the exported rows of "products.json" should be:
      | sku | value      |
      | A-1 | <expected> |

    Examples:
      | kind   | type                      | fromColumn                          | config                                                                                                              | expected                                                                                                                                                                                                                              |
      | getter | classificationstore       | specs                               | {"field": "specs", "keyConfig": "%classification-key(weight)%", "groupConfig": "%classification-group(Technical)%"} | 12 kg                                                                                                                                                                                                                                 |
      | getter | classificationstore_field | specs                               | {}                                                                                                                  | {"%classification-group(Technical)%-%classification-key(weight)%-en":"12 kg","%classification-group(Technical)%-%classification-key(weight)%-de":"12 kg","%classification-group(Technical)%-%classification-key(weight)%-fr":"12 kg"} |
      | getter | fieldcollection           | fieldcollection~prices~Price~amount | {"field": "prices", "class": "%class(Price)%", "keys": "code:code"}                                                 | ["10"]                                                                                                                                                                                                                                |
      | getter | localizedfield            | name                                | {"language": "de"}                                                                                                  | Stuhl                                                                                                                                                                                                                                 |
      | getter | objectbrick               | brick~dimensions~Dimensions~width   | {"brickField": "dimensions", "class": "%class(Dimensions)%"}                                                        | 40                                                                                                                                                                                                                                    |
      | getter | coreshop_store_price      | storePrice                          | {"stores": ["%store(Austria)%"]}                                                                                    | {"%store(Austria)%":1050}                                                                                                                                                                                                             |

  Scenario Outline: The <type> getter of the CoreShop product
    Given there is an import definition "CoreShop products" for class "CoreShopProduct"
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition omits the mandatory check
    And the import definition maps:
      | fromColumn | toColumn    | primary | interpreter    | interpreterConfig | setter                | setterConfig                                      |
      | sku        | sku         | true    |                |                   |                       |                                                   |
      | price      | storeValues | false   | coreshop_price | {"isFloat": true} | coreshop_store_values | {"stores": ["%store(Austria)%"], "type": "price"} |
    And there is a file "coreshop.json" with the content:
      """
      [{"sku": "A-1", "price": "19.90"}]
      """
    And I import the file "coreshop.json" with the import definition
    And there is an export definition "CoreShop export" for class "CoreShopProduct"
    And the export definition uses the provider "json"
    And the export definition exports unpublished objects too
    And the export definition exports:
      | fromColumn  | toColumn | getter | getterConfig                                      |
      | sku         | sku      |        |                                                   |
      | storeValues | value    | <type> | {"stores": ["%store(Austria)%"], "type": "price"} |
    When I export the export definition into the file "coreshop.json"
    Then the exported rows of "coreshop.json" should be:
      | sku | value                     |
      | A-1 | {"%store(Austria)%":1990} |

    Examples:
      | kind   | type                  |
      | getter | coreshop_store_values |

  Scenario: Every getter and every export provider is covered by an example
    Then every type of the "getter" registry should be covered by the examples of this feature
    And every type of the "export provider" registry should be covered by the examples of this feature

  Scenario: Without a getter the value of the field with the name of the column is exported, a missing field as empty
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | number   |
      | unknown    | unknown  |
    When I export the export definition into the file "products.json" with the params:
      | key       | value       |
      | condition | sku = 'A-1' |
    Then the file "products.json" should contain the JSON:
      """
      [{"number": "A-1", "unknown": null}]
      """

  Scenario: An interpreter transforms the exported value
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn | interpreter | interpreterConfig                                      |
      | sku        | sku      | expression  | {"expression": "value ~ ' (' ~ object.getKey() ~ ')'"} |
    When I export the export definition into the file "products.json" with the params:
      | key       | value       |
      | condition | sku = 'A-1' |
    Then the file "products.json" should contain the JSON:
      """
      [{"sku": "A-1 (A-1)"}]
      """

  Scenario: The csv export provider writes the delimiter and enclosure of its configuration
    Given the export definition uses the provider "csv" with the configuration:
      | key       | value |
      | delimiter | ;     |
      | enclosure | '     |
    And the export definition exports:
      | fromColumn | toColumn | getter         | getterConfig       |
      | sku        | sku      |                |                    |
      | name       | name     | localizedfield | {"language": "de"} |
    When I export the export definition into the file "products.csv" with the params:
      | key       | value                 |
      | condition | sku IN ('A-1', 'B-2') |
    Then the file "products.csv" should contain:
      """
      sku;name
      A-1;Stuhl
      B-2;Tisch
      """

  Scenario: The xml export provider writes arrays as collections
    Given the export definition uses the provider "xml"
    And the export definition exports:
      | fromColumn                          | toColumn | getter          | getterConfig                                                        |
      | sku                                 | sku      |                 |                                                                     |
      | fieldcollection~prices~Price~amount | amounts  | fieldcollection | {"field": "prices", "class": "%class(Price)%", "keys": "code:code"} |
    When I export the export definition into the file "products.xml" with the params:
      | key       | value       |
      | condition | sku = 'A-1' |
    Then the file "products.xml" should contain the XML:
      """
      <?xml version="1.0" encoding="UTF-8"?>
      <export>
        <object>
          <property name="sku"><![CDATA[A-1]]></property>
          <collection name="amounts">
            <property key="0"><![CDATA[10]]></property>
          </collection>
        </object>
      </export>
      """

  Scenario: The xml export provider transforms the file with the XSLT of its configuration
    Given there is an asset "/export.xsl" with the content:
      """
      <?xml version="1.0" encoding="UTF-8"?>
      <xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
        <xsl:template match="/export">
          <products>
            <xsl:for-each select="object">
              <product sku="{property[@name='sku']}"/>
            </xsl:for-each>
          </products>
        </xsl:template>
      </xsl:stylesheet>
      """
    And the export definition uses the provider "xml" with the configuration:
      | key      | value       |
      | xsltPath | /export.xsl |
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I export the export definition into the file "products.xml" with the params:
      | key       | value                 |
      | condition | sku IN ('A-1', 'B-2') |
    Then the file "products.xml" should contain the XML:
      """
      <?xml version="1.0"?>
      <products>
        <product sku="A-1"/>
        <product sku="B-2"/>
      </products>
      """

  Scenario Outline: The objects fetcher only exports the objects that match the params
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I export the export definition into the file "products.json" with the params:
      | key   | value   |
      | <key> | <value> |
    Then the "sku" of the exported objects in "products.json" should be "<skus>"

    Examples:
      | key       | value                                                      | skus          |
      | root      | %object(/products/archive)%                                | C-3           |
      | ids       | [%object(/products/A-1)%, %object(/products/archive/C-3)%] | A-1, C-3      |
      | condition | sku <> 'B-2'                                               | A-1, C-3      |
      | unknown   | ignored                                                    | A-1, B-2, C-3 |

  Scenario: The objects fetcher only exports the direct children of the root when asked to
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I export the export definition into the file "products.json" with the params:
      | key                  | value               |
      | root                 | %object(/products)% |
      | only_direct_children | true                |
    Then the "sku" of the exported objects in "products.json" should be "A-1, B-2"

  Scenario: Unpublished objects are only exported when the definition says so
    Given the export definition uses the provider "json"
    And the export definition exports unpublished objects too
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I export the export definition into the file "products.json"
    Then the "sku" of the exported objects in "products.json" should be "A-1, B-2, C-3, D-4"

  # Suspected bug: the "query" param of the objects fetcher searches the table search_backend_data, which Pimcore
  # 2026 no longer has (the search moved to the Generic Data Index), so any query fails the export.
  @wip
  Scenario: The objects fetcher only exports the objects that match the full text query
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    When I export the export definition into the file "products.json" with the params:
      | key   | value |
      | query | Tisch |
    Then the "sku" of the exported objects in "products.json" should be "B-2"

  # Suspected bug: the csv, json, xml and excel export providers are shared services that keep the rows (or the
  # writer) of an export in a property and never reset it, so a second export in the same process (a worker, a
  # rerun, the web server) also writes the rows of the first one.
  @wip
  Scenario Outline: A second <type> export in the same process only writes its own objects
    Given the export definition uses the provider "<type>" configured with <config>
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    And I export the export definition into the file "first.<extension>" with the params:
      | key       | value       |
      | condition | sku = 'A-1' |
    When I export the export definition into the file "second.<extension>" with the params:
      | key       | value       |
      | condition | sku = 'B-2' |
    Then the exported rows of "second.<extension>" should be:
      | sku |
      | B-2 |

    Examples:
      | type  | extension | config                                |
      | csv   | csv       | {"delimiter": ",", "enclosure": "\""} |
      | json  | json      | {}                                    |
      | xml   | xml       | {}                                    |
      | excel | xlsx      | {}                                    |

  Scenario: An object that fails is left out and the export goes on when the definition does not stop on exceptions
    Given the export definition uses the provider "json"
    And the export definition does not stop on exceptions
    And the export definition exports:
      | fromColumn | toColumn | interpreter | interpreterConfig                                                 |
      | sku        | sku      | expression  | {"expression": "value == 'B-2' ? object.unknownMethod() : value"} |
    When I export the export definition into the file "products.json"
    Then the "sku" of the exported objects in "products.json" should be "A-1, C-3"

  Scenario: An object that fails stops the export when the definition stops on exceptions
    Given the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn | interpreter | interpreterConfig                                                 |
      | sku        | sku      | expression  | {"expression": "value == 'B-2' ? object.unknownMethod() : value"} |
    When I try to export the export definition into the file "export.json"
    Then the export should have failed with "unknownMethod"
    And the file "export.json" should not have been written
