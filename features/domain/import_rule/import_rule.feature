@domain @data_definitions_import_rule
Feature: Changing imported values with import rules
  In order to clean up and enrich the data of a source while importing it
  As a developer of an import
  I want the import_rule interpreter to apply the actions of every active rule whose conditions hold

  Background:
    Given there is a pimcore class "Category"
    And the definition has a input field "name"
    And there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "size"
    And the definition has a relation field "category"
    And the definition has a object relations field "categories"
    And there is an instance of behat-class "Category" with key "default"
    And there is an instance of behat-class "Category" with key "sale"
    And there is an import definition "Products" for behat-class "Product"
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |

  Scenario Outline: The <type> <kind> of an import rule
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig |
      | sku        | sku      | true    |             |                   |
      | value      | <field>  | false   | import_rule | <rules>           |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "value": <value>}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | <field> | <expected> |

    Examples:
      | kind      | type       | field | value | rules                                                                                                                                                                                                                    | expected |
      | condition | expression | size  | "S"   | {"rules": [{"name": "small", "active": true, "conditions": [{"type": "expression", "configuration": {"expression": "value == 'S'"}}], "actions": [{"type": "expression", "configuration": {"expression": "'small'"}}]}]} | small    |
      | action    | expression | size  | "m"   | {"rules": [{"name": "upper", "active": true, "conditions": [], "actions": [{"type": "expression", "configuration": {"expression": "value ~ '-' ~ data['sku']"}}]}]}                                                      | m-A-1    |

  # Suspected bug: see the object action below.
  @wip
  Scenario Outline: The <type> <kind> of an import rule sets an object
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig |
      | sku        | sku      | true    |             |                   |
      | value      | <field>  | false   | import_rule | <rules>           |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "value": <value>}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | <field> | <expected> |

    Examples:
      | kind   | type   | field      | value | rules                                                                                                                                            | expected |
      | action | object | categories | []    | {"rules": [{"name": "sale", "active": true, "conditions": [], "actions": [{"type": "object", "configuration": {"object": "%object(/sale)%"}}]}]} | /sale    |

  Scenario: Every condition and action of import rules is covered by an example
    Then every type of the "import rule" registry should be covered by the examples of this feature

  Scenario Outline: A rule only changes the value when its conditions hold
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                                                                                                                                                                         |
      | sku        | sku      | true    |             |                                                                                                                                                                                                                                                                                                           |
      | size       | size     | false   | import_rule | {"rules": [{"name": "small", "active": true, "conditions": [{"type": "expression", "configuration": {"expression": "value == 'S'"}}, {"type": "expression", "configuration": {"expression": "data['shop'] == 'eu'"}}], "actions": [{"type": "expression", "configuration": {"expression": "'small'"}}]}]} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "size": "<size>", "shop": "<shop>"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | size | <expected> |

    Examples:
      | size | shop | expected |
      | S    | eu   | small    |
      | S    | us   | S        |
      | M    | eu   | M        |

  Scenario: An inactive rule is not applied
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                  |
      | sku        | sku      | true    |             |                                                                                                                                                    |
      | size       | size     | false   | import_rule | {"rules": [{"name": "small", "active": false, "conditions": [], "actions": [{"type": "expression", "configuration": {"expression": "'small'"}}]}]} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "size": "S"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | size | S |

  # Suspected bug: the object action passes the object id of its configuration (a string, the form field is a text
  # field) to Concrete::getById(), which only takes an int, so every import with an object action fails with a
  # TypeError.
  @wip
  Scenario: The actions of a rule are applied in their order, the object action replaces a single value
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                                                                                        |
      | sku        | sku      | true    |             |                                                                                                                                                                                                                          |
      | category   | category | false   | import_rule | {"rules": [{"name": "category", "active": true, "conditions": [], "actions": [{"type": "expression", "configuration": {"expression": "null"}}, {"type": "object", "configuration": {"object": "%object(/default)%"}}]}]} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "category": "unknown"}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | category | /default |

  # Suspected bug: the object action passes the object id of its configuration (a string, the form field is a text
  # field) to Concrete::getById(), which only takes an int, so every import with an object action fails with a
  # TypeError.
  @wip
  Scenario: The object action adds the object to a list of objects
    Given the import definition maps:
      | fromColumn | toColumn   | primary | interpreter | interpreterConfig                                                                                                                                                                                                                                                                         |
      | sku        | sku        | true    |             |                                                                                                                                                                                                                                                                                           |
      | categories | categories | false   | import_rule | {"rules": [{"name": "default", "active": true, "conditions": [], "actions": [{"type": "expression", "configuration": {"expression": "[]"}}, {"type": "object", "configuration": {"object": "%object(/default)%"}}, {"type": "object", "configuration": {"object": "%object(/sale)%"}}]}]} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "categories": ""}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | categories | /default, /sale |

  # Suspected bug: the expression action and the conditions always see the value of the source as "value", not the
  # value the rules before them returned, so a rule cannot build on an earlier one (the object action does).
  @wip
  Scenario: A rule sees the value the rule before it returned
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                                                                                                                                                                                                                                 |
      | sku        | sku      | true    |             |                                                                                                                                                                                                                                                                                                                                                                   |
      | size       | size     | false   | import_rule | {"rules": [{"name": "trim", "active": true, "conditions": [], "actions": [{"type": "expression", "configuration": {"expression": "trim(value)"}}]}, {"name": "small", "active": true, "conditions": [{"type": "expression", "configuration": {"expression": "value == 'S'"}}], "actions": [{"type": "expression", "configuration": {"expression": "'small'"}}]}]} |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "size": " S "}]
      """
    When I import the file "products.json" with the import definition
    Then the object of behat-class "Product" with the "sku" "A-1" should have:
      | size | small |
