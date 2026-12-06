@domain @data_definitions_run
Feature: Tracking imports and exports as runs
  In order to follow and repeat imports and exports started from the Studio, the CLI or the API
  As an administrator
  I want every import and export to be a run with a status, counters and a log

  Background:
    Given there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "name"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "json" with the configuration:
      | key         | value            |
      | jsonExample | [{"sku": "A-1"}] |
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                   |
      | sku        | sku      | true    |             |                                                                     |
      | name       | name     | false   | expression  | {"expression": "value == 'broken' ? value.unknownMethod() : value"} |
    And there is a file "existing.json" with the content:
      """
      [{"sku": "A-1", "name": "Chair"}]
      """
    And I import the file "existing.json" with the import definition
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-1", "name": "Armchair"}, {"sku": "A-2", "name": "Table"}, {"sku": "A-3", "name": "Lamp"}]
      """

  Scenario: A run of an import counts the created and the updated objects
    When I start a run of the import definition with the file "products.json"
    Then the run should be "finished"
    And the run should have counted:
      | total     | 3 |
      | processed | 3 |
      | created   | 2 |
      | updated   | 1 |
      | skipped   | 0 |
      | errors    | 0 |
    And there should be 3 objects of definition

  Scenario: A run counts the rows the definition skips
    Given the import definition skips existing objects
    When I start a run of the import definition with the file "products.json"
    Then the run should be "finished"
    And the run should have counted:
      | processed | 3 |
      | created   | 2 |
      | updated   | 0 |
      | skipped   | 1 |

  Scenario: A run with failed rows finishes with errors and logs them
    Given the import definition does not stop on exceptions
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-2", "name": "Table"}, {"sku": "A-3", "name": "broken"}, {"sku": "A-4", "name": "Shelf"}]
      """
    When I start a run of the import definition with the file "products.json"
    Then the run should be "finished_with_errors"
    And the run should have counted:
      | processed | 3 |
      | created   | 2 |
      | errors    | 1 |
    And the run should have logged "Row 1: Products" as "error"
    And the run should have logged "Unable to call method" as "error"

  Scenario: A run that stops on an exception fails with its message
    Given there is a file "products.json" with the content:
      """
      [{"sku": "A-2", "name": "Table"}, {"sku": "A-3", "name": "broken"}, {"sku": "A-4", "name": "Shelf"}]
      """
    When I start a run of the import definition with the file "products.json"
    Then the run should be "failed"
    And the run should have the message "unknownMethod"
    And the run should have logged "Run failed" as "critical"
    And there should be 2 objects of definition

  Scenario: A run without a source fails
    When I start a run of the import definition with the params:
      | key   | value |
      | other | x     |
    Then the run should be "failed"
    And the run should have the message "No file or asset given"

  Scenario: A run of an export counts the exported objects as created
    Given there is an export definition "Export" for definition
    And the export definition uses the provider "json"
    And the export definition exports:
      | fromColumn | toColumn |
      | sku        | sku      |
    And I import the file "products.json" with import definition "Products"
    And the export definition exports unpublished objects too
    When I start a run of the export definition into the file "export.json"
    Then the run should be "finished"
    And the run should have counted:
      | total     | 3 |
      | processed | 3 |
      | created   | 3 |
      | errors    | 0 |
    And the file "export.json" should contain the JSON:
      """
      [{"sku": "A-1"}, {"sku": "A-2"}, {"sku": "A-3"}]
      """

  Scenario: A queued run that is stopped is cancelled and never executed
    Given there is a queued run of the import definition
    When I stop the run
    And I execute the queued run
    Then the run should be "cancelled"
    And the run should have the message "Cancelled before start"
    And there should be 1 object of definition

  Scenario: A queued run is executed once
    Given there is a queued run of the import definition
    When I execute the queued run
    And I execute the queued run
    Then the run should be "failed"
    And the run should have the message "No file or asset given"
    And there should be 1 run of the import definition

  Scenario: A run can be run again with the same params
    Given I start a run of the import definition with the file "products.json"
    And there is a file "products.json" with the content:
      """
      [{"sku": "A-4", "name": "Shelf"}]
      """
    When I run the run again
    Then the run should be "finished"
    And the run should have counted:
      | processed | 1 |
      | created   | 1 |
    And there should be 2 runs of the import definition
    And there should be 4 objects of definition
