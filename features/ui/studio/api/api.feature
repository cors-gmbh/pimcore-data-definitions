@ui_studio @data_definitions_api
Feature: The Studio API of the Data Definitions
  In order to keep imports and exports in the hands of the people who may run them
  As an administrator
  I want the Studio API to serve definitions and runs to the users with the permission and to refuse everybody else

  Background:
    # A class of CoreShop: Studio requests index the objects they save synchronously, which needs the search index of
    # the class, and only the classes of the installation have one.
    Given there is an import definition "Products" for class "CoreShopProduct"
    And the import definition omits the mandatory check
    And the import definition uses the provider "raw" with the configuration:
      | key     | value |
      | headers | sku   |
    And the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
    And there is an export definition "Product export" for class "CoreShopProduct"
    And the export definition uses the provider "json"

  Scenario: An administrator reads and changes the definitions
    Given I am logged in to Pimcore Studio as an administrator
    Then the Studio API should answer these requests with "Products":
      | method | path                                                                        |
      | GET    | /data_definitions/import_definitions/list                                   |
      | GET    | /data_definitions/import_definitions/get?id={id:import definition:Products} |
    And the Studio API should answer these requests with "Product export":
      | method | path                                                                              |
      | GET    | /data_definitions/export_definitions/list                                         |
      | GET    | /data_definitions/export_definitions/get?id={id:export definition:Product export} |
    And the Studio API should answer these requests with "raw":
      | method | path                                            |
      | GET    | /data_definitions/import_definitions/get-config |
    When I send these requests to the Studio API:
      | method | path                                           | body                                         |
      | POST   | /data_definitions/import_definitions/add       | name=Categories                              |
      | POST   | /data_definitions/import_definitions/duplicate | id={id:import definition:Products}&name=Copy |
    Then the Studio API should have accepted every request
    And the Studio API should answer these requests with "Categories":
      | method | path                                      |
      | GET    | /data_definitions/import_definitions/list |
    And the Studio API should answer these requests with "Copy":
      | method | path                                      |
      | GET    | /data_definitions/import_definitions/list |

  Scenario: An administrator starts a run and finds it in the run history
    Given I am logged in to Pimcore Studio as an administrator
    When I send these requests to the Studio API:
      | method | path                         | body                                                                                               |
      | POST   | /data-definitions/runs/start | {"type": "import", "definition": "Products", "params": {"data": [{"sku": "A-1"}, {"sku": "A-2"}]}} |
    Then the Studio API should have accepted every request
    And there should be 2 objects of class "CoreShopProduct"
    And the Studio API should answer these requests with "finished":
      | method | path                               |
      | GET    | /data-definitions/runs?type=import |
    And the Studio API should answer these requests with "fields":
      | method | path                                                                 |
      | GET    | /data-definitions/runs/params-schema?type=import&definition=Products |

  Scenario: A user without the permissions of the Data Definitions is refused
    Given there is a Pimcore Studio user "editor" with the permission "objects"
    And I am logged in to Pimcore Studio as "editor"
    Then the Studio API should refuse these requests:
      | method | path                                                                           | body                                                                               |
      | GET    | /data_definitions/import_definitions/list                                      |                                                                                    |
      | GET    | /data_definitions/import_definitions/get?id={id:import definition:Products}    |                                                                                    |
      | POST   | /data_definitions/import_definitions/add                                       | name=Categories                                                                    |
      | DELETE | /data_definitions/import_definitions/delete?id={id:import definition:Products} |                                                                                    |
      | GET    | /data_definitions/export_definitions/list                                      |                                                                                    |
      | GET    | /data-definitions/runs                                                         |                                                                                    |
      | GET    | /data-definitions/runs/params-schema?type=export&definition=Product export     |                                                                                    |
      | POST   | /data-definitions/runs/start                                                   | {"type": "import", "definition": "Products", "params": {"data": [{"sku": "A-1"}]}} |
    And there should be 0 objects of class "CoreShopProduct"

  Scenario: A user with the import permission may use the import definitions, but not the exports
    Given there is a Pimcore Studio user "importer" with the permission "data_definitions_permission_data_definitions_import"
    And I am logged in to Pimcore Studio as "importer"
    Then the Studio API should accept these requests:
      | method | path                                                                        | body                                                                               |
      | GET    | /data_definitions/import_definitions/list                                   |                                                                                    |
      | GET    | /data_definitions/import_definitions/get?id={id:import definition:Products} |                                                                                    |
      | POST   | /data-definitions/runs/start                                                | {"type": "import", "definition": "Products", "params": {"data": [{"sku": "A-1"}]}} |
    And the Studio API should refuse these requests:
      | method | path                                                                       |
      | GET    | /data_definitions/export_definitions/list                                  |
      | GET    | /data-definitions/runs?type=export                                         |
      | GET    | /data-definitions/runs/params-schema?type=export&definition=Product export |
