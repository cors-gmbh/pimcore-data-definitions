@domain @data_definitions_setter
Feature: Setting values that are no plain field of the class
  In order to import into localized fields, bricks, field-collections, classification stores and object properties
  As a developer of an import
  I want a setter to write the interpreted value where it belongs

  Background:
    Given the site operates on a store in "Austria"
    And there is a classification store group "Technical" with the input keys "weight, color"
    And there is a pimcore field-collection "Price"
    And the definition has a input field "code"
    And the definition has a input field "amount"
    And there is a pimcore class "Product"
    And the definitions parent class is set to "Instride\Bundle\DataDefinitionsBundle\Behat\Model\StorePriceProduct"
    And the definition allows variants
    And the definition has a input field "sku"
    And the definition has a textarea field "storePrices"
    And the definition has a localized input field "name"
    And the definition has a object relations field "related"
    And the definition has a classification store field "specs"
    And the definition has a field-collection field "prices" for field-collection "Price"
    And the definition has a brick field "dimensions"
    And there is a pimcore brick "Dimensions"
    And the definition has a input field "width"
    And the definition is allowed for behat-class "Product" in field "dimensions"
    And there is an instance of behat-class "Product" with key "existing"
    And there is an import definition "Products" for behat-class "Product"
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |

  Scenario Outline: The <type> setter
    Given the import definition maps:
      | fromColumn | toColumn   | primary | interpreter   | interpreterConfig   | setter | setterConfig |
      | sku        | sku        | true    |               |                     |        |              |
      | value      | <toColumn> | false   | <interpreter> | <interpreterConfig> | <type> | <config>     |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "code": "EUR", "value": <value>}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | <field> | <expected> |

    Examples:
      | kind   | type                 | toColumn                            | value               | interpreter | interpreterConfig                               | config                                                                                                              | field                       | expected                  |
      | setter | classificationstore  | specs~weight                        | "12 kg"             |             |                                                 | {"field": "specs", "keyConfig": "%classification-key(weight)%", "groupConfig": "%classification-group(Technical)%"} | specs.Technical.weight      | 12 kg                     |
      | setter | fieldcollection      | fieldcollection~prices~Price~amount | "10"                |             |                                                 | {"field": "prices", "class": "%class(Price)%", "keys": "code:code"}                                                 | prices.0.amount             | 10                        |
      | setter | key                  | key                                 | "My chair/1"        |             |                                                 | {}                                                                                                                  | key                         | My chair-1                |
      | setter | localizedfield       | name                                | "Stuhl"             |             |                                                 | {"language": "de"}                                                                                                  | name@de                     | Stuhl                     |
      | setter | objectbrick          | brick~dimensions~Dimensions~width   | "40"                |             |                                                 | {"brickField": "dimensions", "class": "%class(Dimensions)%"}                                                        | dimensions.Dimensions.width | 40                        |
      | setter | object_type          | o_type                              | "variant"           |             |                                                 | {}                                                                                                                  | type                        | variant                   |
      | setter | relation             | related                             | %object(/existing)% | href        | {"type": "object", "class": "%class(Product)%"} | {}                                                                                                                  | related                     | /existing                 |
      | setter | coreshop_store_price | storePrice                          | 1050                |             |                                                 | {"stores": ["%store(Austria)%"]}                                                                                    | storePrices                 | {"%store(Austria)%":1050} |

  Scenario Outline: The <type> setter of the CoreShop product
    Given there is an import definition "CoreShop products" for class "CoreShopProduct"
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition omits the mandatory check
    And the import definition maps:
      | fromColumn | toColumn    | primary | interpreter    | interpreterConfig | setter | setterConfig                                      |
      | sku        | sku         | true    |                |                   |        |                                                   |
      | price      | storeValues | false   | coreshop_price | {"isFloat": true} | <type> | {"stores": ["%store(Austria)%"], "type": "price"} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "price": "19.90"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of class "CoreShopProduct" with the "sku" "A-1" should have:
      | storeValues | Austria: 1990 |

    Examples:
      | kind   | type                  |
      | setter | coreshop_store_values |

  Scenario: Every setter is covered by an example
    Then every type of the "setter" registry should be covered by the examples of this feature

  Scenario: The fieldcollection setter updates the item with the same keys and adds an item for new keys
    Given the import definition maps:
      | fromColumn | toColumn                            | primary | setter          | setterConfig                                                        |
      | sku        | sku                                 | true    |                 |                                                                     |
      | amount     | fieldcollection~prices~Price~amount | false   | fieldcollection | {"field": "prices", "class": "%class(Price)%", "keys": "code:code"} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "code": "EUR", "amount": "10"}, {"sku": "A-1", "code": "CHF", "amount": "11"}]
      """
    And I import the file "products.json" with the import definition
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "code": "EUR", "amount": "12"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | prices.0.code   | EUR  |
      | prices.0.amount | 12   |
      | prices.1.code   | CHF  |
      | prices.1.amount | 11   |
      | prices.2.amount | null |

  Scenario: The relation setter adds to the existing relations and never twice
    Given there is an instance of behat-class "Product" with key "other"
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                               | setter   |
      | sku        | sku      | true    |             |                                                 |          |
      | related    | related  | false   | href        | {"type": "object", "class": "%class(Product)%"} | relation |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "related": %object(/existing)%}]
      """
    And I import the file "products.json" with the import definition
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "related": %object(/other)%}, {"sku": "A-1", "related": %object(/existing)%}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | related | /existing, /other |

  Scenario: Without the relation setter a relation field is replaced
    Given there is an instance of behat-class "Product" with key "other"
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig             |
      | sku        | sku      | true    |             |                               |
      | related    | related  | false   | multi_href  | {"class": "%class(Product)%"} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "related": %object(/existing)%}, {"sku": "A-1", "related": %object(/other)%}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | related | /other |

  Scenario: The localizedfield setter writes one language and keeps the others
    Given the import definition maps:
      | fromColumn | toColumn | primary | setter         | setterConfig       |
      | sku        | sku      | true    |                |                    |
      | name_de    | name     | false   | localizedfield | {"language": "de"} |
      | name_en    | name     | false   | localizedfield | {"language": "en"} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "name_de": "Stuhl", "name_en": "Chair"}]
      """
    And I import the file "products.json" with the import definition
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "name_de": "Sessel"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | name@de | Sessel |
      | name@en | Chair  |

  Scenario: The classificationstore setter writes several keys of one group
    Given the import definition maps:
      | fromColumn | toColumn     | primary | setter              | setterConfig                                                                                                        |
      | sku        | sku          | true    |                     |                                                                                                                     |
      | weight     | specs~weight | false   | classificationstore | {"field": "specs", "keyConfig": "%classification-key(weight)%", "groupConfig": "%classification-group(Technical)%"} |
      | color      | specs~color  | false   | classificationstore | {"field": "specs", "keyConfig": "%classification-key(color)%", "groupConfig": "%classification-group(Technical)%"}  |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "weight": "12 kg", "color": "red"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | specs.Technical.weight | 12 kg |
      | specs.Technical.color  | red   |

  Scenario: The type of an object can only be set with the object_type setter
    Given the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | type       | o_type   | false   |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "type": "variant"}]
      """
    When I try to import the file "products.json" with the import definition
    Then the import should have failed with "Type has to be used with ObjectType Setter!"
