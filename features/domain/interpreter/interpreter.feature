@domain @data_definitions_interpreter
Feature: Interpreting values while importing
  In order to store a value of the source the way my class needs it
  As a developer of an import
  I want an interpreter to turn the value of a column into the value of the field

  Background:
    Given the site operates on a store in "Austria"
    And there is a quantity value unit "kg"
    And there is an image asset "/images/asset1.jpg"
    And there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "text"
    And the definition has a checkbox field "flag"
    And the definition has a numeric field "number"
    And the definition has a date field "date"
    And the definition has a relation field "relation"
    And the definition has a object relations field "relations"
    And the definition has an advanced object relations field "notes" to the behat-class "Product"
    And the definition has a image field "image"
    And the definition has a asset relations field "assets"
    And the definition has a external image field "externalImage"
    And the definition has a link field "link"
    And the definition has a quantity value field "weight"
    And the definition has a money currency field "money"
    And the definition has a currency select field "priceCurrency"
    And the definition has a store multiselect field "stores"
    And there is an instance of behat-class "Product" with key "existing"
    And the object-instance has following values:
      | key | value | type  |
      | sku | E-1   | input |
    And there is an import definition "Products" for definition
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |

  Scenario Outline: The <type> interpreter
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter   | interpreterConfig |
      | sku        | sku      | true    |               |                   |
      | value      | <field>  | false   | <interpreter> | <config>          |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "value": <value>}]
      """
    When I import the file "products.json" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | <field> | <expected> |

    Examples:
      | kind        | type              | field         | value                                                                          | interpreter       | config                                                                                                                                                                                                                                                                                             | expected                                              |
      | interpreter | asset_by_path     | image         | "asset1.jpg"                                                                   | asset_by_path     | {"path": "/images"}                                                                                                                                                                                                                                                                                | /images/asset1.jpg                                    |
      | interpreter | asset_url         | image         | "https://assets.example.test/photo.jpg"                                        | asset_url         | {"path": "/downloads"}                                                                                                                                                                                                                                                                             | /downloads/photo.jpg                                  |
      | interpreter | assets_url        | assets        | ["https://assets.example.test/a.jpg", "https://assets.example.test/other.jpg"] | assets_url        | {"path": "/downloads"}                                                                                                                                                                                                                                                                             | /downloads/a.jpg, /downloads/other.jpg                |
      | interpreter | carbon            | date          | "24.12.2026"                                                                   | carbon            | {"date_format": "!d.m.Y"}                                                                                                                                                                                                                                                                          | 2026-12-24                                            |
      | interpreter | checkbox          | flag          | "yes"                                                                          | checkbox          | {}                                                                                                                                                                                                                                                                                                 | true                                                  |
      | interpreter | conditional       | text          | "yes"                                                                          | conditional       | {"condition": "value == 'yes'", "true_interpreter": {"type": "default_value", "interpreterConfig": {"value": "on"}}, "false_interpreter": {"type": "default_value", "interpreterConfig": {"value": "off"}}}                                                                                        | on                                                    |
      | interpreter | default_value     | text          | "ignored"                                                                      | default_value     | {"value": "fixed"}                                                                                                                                                                                                                                                                                 | fixed                                                 |
      | interpreter | donotsetonempty   | text          | "chair"                                                                        | donotsetonempty   | {}                                                                                                                                                                                                                                                                                                 | chair                                                 |
      | interpreter | expression        | text          | "chair"                                                                        | expression        | {"expression": "strtoupper(value) ~ '-' ~ data['sku']"}                                                                                                                                                                                                                                            | CHAIR-A-1                                             |
      | interpreter | external_image    | externalImage | "https://images.example.test/a.jpg"                                            | external_image    | {}                                                                                                                                                                                                                                                                                                 | https://images.example.test/a.jpg                     |
      | interpreter | href              | relation      | %object(/existing)%                                                            | href              | {"type": "object", "class": "%class(Product)%"}                                                                                                                                                                                                                                                    | /existing                                             |
      | interpreter | import_rule       | text          | "S"                                                                            | import_rule       | {"rules": [{"name": "size", "active": true, "conditions": [{"type": "expression", "configuration": {"expression": "value == 'S'"}}], "actions": [{"type": "expression", "configuration": {"expression": "'small'"}}]}]}                                                                            | small                                                 |
      | interpreter | iterator          | relations     | [%object(/existing)%]                                                          | iterator          | {"interpreter": {"type": "href", "interpreterConfig": {"type": "object", "class": "%class(Product)%"}}}                                                                                                                                                                                            | /existing                                             |
      | interpreter | link              | link          | "https://www.example.test/"                                                    | link              | {}                                                                                                                                                                                                                                                                                                 | https://www.example.test/ (https://www.example.test/) |
      | interpreter | mapping           | text          | "S"                                                                            | mapping           | {"mapping": [{"from": "S", "to": "small"}, {"from": "L", "to": "large"}], "return_null_when_not_found": true}                                                                                                                                                                                      | small                                                 |
      | interpreter | metadata          | notes         | %object(/existing)%                                                            | nested            | {"interpreters": [{"type": "href", "interpreterConfig": {"type": "object", "class": "%class(Product)%"}}, {"type": "metadata", "interpreterConfig": {"class": "ObjectMetadata", "metadata": "{\"note\": \"imported\"}"}}, {"type": "expression", "interpreterConfig": {"expression": "[value]"}}]} | /existing {"note":"imported"}                         |
      | interpreter | multi_href        | relations     | %object(/existing)%                                                            | multi_href        | {"class": "%class(Product)%"}                                                                                                                                                                                                                                                                      | /existing                                             |
      | interpreter | nested            | text          | "a;b"                                                                          | nested            | {"interpreters": [{"type": "expression", "interpreterConfig": {"expression": "explode(';', value)"}}, {"type": "expression", "interpreterConfig": {"expression": "strtoupper(implode('+', value))"}}]}                                                                                             | A+B                                                   |
      | interpreter | object_resolver   | relation      | "E-1"                                                                          | object_resolver   | {"class": "%class(Product)%", "field": "sku", "match_unpublished": true}                                                                                                                                                                                                                           | /existing                                             |
      | interpreter | quantity_value    | weight        | "12.5"                                                                         | quantity_value    | {"unit": "%unit(kg)%"}                                                                                                                                                                                                                                                                             | 12.5 kg                                               |
      | interpreter | twig              | text          | "chair"                                                                        | twig              | {"template": "{% if value == 'chair' %}seat{% endif %} ({{ data.sku }})"}                                                                                                                                                                                                                          | seat (A-1)                                            |
      | interpreter | type_casting      | number        | "42.7"                                                                         | type_casting      | {"toType": "int"}                                                                                                                                                                                                                                                                                  | 42                                                    |
      | interpreter | coreshop_price    | number        | "10,50"                                                                        | coreshop_price    | {"isFloat": true}                                                                                                                                                                                                                                                                                  | 1050                                                  |
      | interpreter | coreshop_money    | money         | "10.50"                                                                        | coreshop_money    | {"isFloat": true, "currency": "%currency(EUR)%"}                                                                                                                                                                                                                                                   | 1050 EUR                                              |
      | interpreter | coreshop_currency | priceCurrency | "EUR"                                                                          | coreshop_currency | {}                                                                                                                                                                                                                                                                                                 | EUR                                                   |
      | interpreter | coreshop_stores   | stores        | "ignored"                                                                      | coreshop_stores   | {"stores": ["%store(Austria)%"]}                                                                                                                                                                                                                                                                   | %store(Austria)%                                      |

  Scenario Outline: The <type> interpreter that runs another definition
    Given there is a pimcore class "Category"
    And the definition has a input field "name"
    And there is an import definition "Categories" for definition
    And the import definition uses the provider "raw" with the configuration:
      | key     | value    |
      | headers | category |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | category   | name     | true    |
    And import definition "Products" maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | category   | relation | false   |
    And import definition "Products" interprets the column "relation" with import definition "Categories"
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "category": "Chairs"}, {"sku": "A-2", "category": "Chairs"}]
      """
    When I import the file "products.json" with import definition "Products"
    Then the objects of behat-class "Category" should be:
      | name   |
      | Chairs |
    And the object of behat-class "Product" with the "sku" "A-2" should have:
      | relation.name | Chairs |

    Examples:
      | kind        | type       |
      | interpreter | definition |

  # Suspected bug: SpecificObjectInterpreter passes the configured "objectId" to DataObject::getById(int), but the form
  # (SpecificObjectInterpreterType, a TextType) stores it as a string, so every import with this interpreter fails with
  # a TypeError under strict types.
  @wip
  Scenario Outline: The <type> interpreter sets the configured object
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter     | interpreterConfig                   |
      | sku        | sku      | true    |                 |                                     |
      | value      | relation | false   | specific_object | {"objectId": "%object(/existing)%"} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "value": "ignored"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | relation | /existing |

    Examples:
      | kind        | type            |
      | interpreter | specific_object |

  # Suspected bug: HrefInterpreter and MultiHrefInterpreter pass the value to Concrete::getById(int) unchanged; a CSV
  # file delivers every value as a string, so an id read from a CSV file fails the row with a TypeError.
  @wip
  Scenario: The href interpreter resolves an id read from a CSV file
    Given the import definition uses the provider "csv" with the configuration:
      | key        | value |
      | csvExample | sku   |
      | delimiter  | ,     |
      | enclosure  | "     |
    And the import definition maps:
      | fromColumn | toColumn  | primary | interpreter | interpreterConfig                               |
      | sku        | sku       | true    |             |                                                 |
      | related    | relation  | false   | href        | {"type": "object", "class": "%class(Product)%"} |
      | related    | relations | false   | multi_href  | {"class": "%class(Product)%"}                   |
    And there is a file "products.csv" with the content:
      """
      sku,related
      A-1,%object(/existing)%
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | relation  | /existing |
      | relations | /existing |

  Scenario: Every interpreter is covered by an example
    Then every type of the "interpreter" registry should be covered by the examples of this feature
