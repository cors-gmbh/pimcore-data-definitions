@domain @data_definitions_filter
Feature: Filtering rows of an import
  In order to import only the rows I want
  As a developer of an import
  I want a filter to drop rows before they become objects

  Background:
    Given there is a pimcore class "Product"
    And the definition has a input field "name"
    And the definition has a input field "note"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "csv" with the configuration:
      | key        | value |
      | csvExample | name  |
      | delimiter  | ,     |
      | enclosure  | "     |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | name       | name     | true    |
      | note       | note     | false   |

  Scenario: Rows the filter rejects are not imported
    Given the import definition uses the filter "simple"
    And there is a file "products.csv" with the content:
      """
      name,doFilter
      test1,1
      test2,1
      test3,0
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | name  |
      | test3 |

  Scenario: Without a filter every row is imported
    Given there is a file "products.csv" with the content:
      """
      name,doFilter
      test1,1
      test2,0
      """
    When I import the file "products.csv" with the import definition
    Then there should be 2 objects of definition

  Scenario: A filtered row leaves an existing object untouched
    Given the import definition uses the filter "simple"
    And there is a file "products.csv" with the content:
      """
      name,note,doFilter
      test1,first,0
      """
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      name,note,doFilter
      test1,second,1
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | name  | note  |
      | test1 | first |
