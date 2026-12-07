@ui_studio @data_definitions_navigation
Feature: Opening the Data Definitions in Pimcore Studio
  In order to manage imports and exports
  As an administrator
  I want Studio to lead me to the import definitions, the export definitions and the runs

  Background:
    Given I am logged in to Pimcore Studio as an administrator

  Scenario: The main navigation lists the Data Definitions
    When I open the main navigation
    Then the "Automation & Integration > Data Definitions" navigation entry should contain exactly:
      | Import Definitions |
      | Export Definitions |
      | Runs               |

  Scenario: Every panel of the Data Definitions opens without errors
    Then every registered panel of the group "data definitions" should open without errors

  Scenario Outline: The <panel> panel opens from the main navigation
    When I open the CoreShop <panel> panel
    Then the CoreShop <panel> panel should be open
    And the CoreShop <panel> panel should load without errors

    Examples:
      | panel                |
      | import definitions   |
      | export definitions   |
      | data definition runs |

  Scenario: The import definitions panel opens with existing definitions and runs
    Given there is a pimcore class "Product"
    And the definition has a input field "sku"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1"}]
      """
    And I start a run of the import definition with the file "products.json"
    When I open the CoreShop import definitions panel
    Then the CoreShop import definitions panel should load without errors
    When I open the CoreShop data definition runs panel
    Then the CoreShop data definition runs panel should load without errors
