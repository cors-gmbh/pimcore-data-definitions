@domain @data_definitions_cleaner
Feature: Cleaning up objects that left the source
  In order to keep only the objects of the current source
  As a developer of an import
  I want a cleaner to handle the objects of an earlier import that the current one no longer contains

  Background:
    Given there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a relation field "related"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "csv" with the configuration:
      | key        | value |
      | csvExample | sku   |
      | delimiter  | ,     |
      | enclosure  | "     |
    And the import definition maps:
      | fromColumn | toColumn  | primary | interpreter     | interpreterConfig                                                        |
      | sku        | sku       | true    |                 |                                                                          |
      | published  | published | false   |                 |                                                                          |
      | related    | related   | false   | object_resolver | {"class": "%class(Product)%", "field": "sku", "match_unpublished": true} |
    And there is a file "products.csv" with the content:
      """
      sku,published,related
      A-1,1,
      A-2,1,
      A-3,1,A-2
      A-4,1,
      """

  Scenario Outline: The <type> cleaner handles the objects missing in the next import
    Given the import definition uses the cleaner "<type>"
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,published,related
      A-1,1,
      A-3,1,A-2
      """
    When I import the file "products.csv" with the import definition
    Then the "sku" of the objects of definition should be "<remaining>"
    And the "sku" of the published objects of definition should be "<published>"

    Examples:
      | kind    | type              | remaining          | published          |
      | cleaner | none              | A-1, A-2, A-3, A-4 | A-1, A-2, A-3, A-4 |
      | cleaner | deleter           | A-1, A-3           | A-1, A-3           |
      | cleaner | unpublisher       | A-1, A-2, A-3, A-4 | A-1, A-3           |
      | cleaner | reference_cleaner | A-1, A-2, A-3      | A-1, A-3           |

  Scenario: Every cleaner is covered by an example
    Then every type of the "cleaner" registry should be covered by the examples of this feature

  Scenario: The deleter removes every object of an import with no rows
    Given the import definition uses the cleaner "deleter"
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,published,related
      """
    When I import the file "products.csv" with the import definition
    Then there should be 0 objects of definition

  Scenario: The unpublisher unpublishes every object of an import with no rows
    Given the import definition uses the cleaner "unpublisher"
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,published,related
      """
    When I import the file "products.csv" with the import definition
    Then there should be 4 unpublished objects of definition

  Scenario: A cleaner only touches the objects of its own definition
    Given the import definition uses the cleaner "deleter"
    And there is an instance of behat-class "Product" with key "manual"
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,published,related
      A-1,1,
      """
    When I import the file "products.csv" with the import definition
    Then the "key" of the objects of definition should start with "manual"
    And there should be 2 objects of definition

  Scenario: An object that returns to the source after being unpublished is published again
    Given the import definition uses the cleaner "unpublisher"
    And I import the file "products.csv" with the import definition
    And there is a file "removed.csv" with the content:
      """
      sku,published,related
      A-1,1,
      """
    And I import the file "removed.csv" with the import definition
    When I import the file "products.csv" with the import definition
    Then there should be 4 published objects of definition

  # Suspected bug: a row that fails is left out of the list of imported objects the cleaner compares against, so the
  # deleter deletes the existing object of a row that is still in the source but failed this time (data loss when one
  # bad value appears in a feed).
  @wip
  Scenario: The deleter keeps the object of a row that failed
    Given the definition has a mandatory input field "ean"
    And the import definition uses the cleaner "deleter"
    And the import definition does not stop on exceptions
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | ean        | ean      | false   |
    And there is a file "products.csv" with the content:
      """
      sku,ean
      A-1,4006381333931
      A-2,4006381333948
      """
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,ean
      A-1,4006381333931
      A-2,
      """
    When I import the file "products.csv" with the import definition
    Then the "sku" of the objects of definition should be "A-1, A-2"
