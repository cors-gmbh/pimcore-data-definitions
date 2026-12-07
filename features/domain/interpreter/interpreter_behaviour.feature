@domain @data_definitions_interpreter
Feature: How interpreters treat the values of a CSV file
  In order to rely on an interpreter for every row of a real file
  As a developer of an import
  I want each interpreter to handle the edge cases of its values

  Background:
    Given the site operates on a store in "Austria"
    And there is a pimcore class "Product"
    And the definition has a input field "sku"
    And the definition has a input field "text"
    And the definition has a checkbox field "flag"
    And the definition has a numeric field "number"
    And the definition has a date field "date"
    And the definition has a image field "image"
    And the definition has a external image field "externalImage"
    And the definition has a money currency field "money"
    And there is an image asset "/images/asset1.jpg"
    And there is an import definition "Products" for definition
    And the import definition uses the provider "csv" with the configuration:
      | key        | value |
      | csvExample | sku   |
      | delimiter  | ,     |
      | enclosure  | "     |

  Scenario Outline: The checkbox interpreter reads "<value>" as <expected>
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter |
      | sku        | sku      | true    |             |
      | flag       | flag     | false   | checkbox    |
    And there is a file "products.csv" with the content:
      """
      sku,flag
      A-1,<value>
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | flag | <expected> |

    Examples:
      | value | expected |
      | 1     | true     |
      | true  | true     |
      | TRUE  | true     |
      | on    | true     |
      | 0     | false    |
      | false | false    |
      | no    | false    |
      |       | false    |
      | maybe | false    |

  Scenario Outline: The conditional interpreter runs the interpreter of the branch the condition chooses
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                                                                                                                           |
      | sku        | sku      | true    |             |                                                                                                                                                                                                                                                             |
      | name       | text     | false   | conditional | {"condition": "value == \"test1\"", "true_interpreter": {"type": "expression", "interpreterConfig": {"expression": "data['name'] ~ '-true'"}}, "false_interpreter": {"type": "expression", "interpreterConfig": {"expression": "data['name'] ~ '-false'"}}} |
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,<name>
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | text | <expected> |

    Examples:
      | name  | expected    |
      | test1 | test1-true  |
      | test2 | test2-false |

  Scenario Outline: The mapping interpreter maps "<value>" to <expected> when unknown values become <fallback>
    Given the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | tag        | text     | false   |
    And the import definition interprets the column "text" with "mapping":
      """
      {
        "mapping": [
          {"from": "blub", "to": "blub2"},
          {"from": "blub2", "to": "blub3"}
        ],
        "return_null_when_not_found": <fallback>
      }
      """
    And there is a file "products.csv" with the content:
      """
      sku,tag
      A-1,<value>
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | text | <expected> |

    Examples:
      | value   | fallback | expected |
      | blub    | true     | blub2    |
      | blub2   | false    | blub3    |
      | blub123 | true     | null     |
      | blub123 | false    | blub123  |

  Scenario: The expression interpreter can call PHP functions
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                 |
      | sku        | sku      | true    |             |                                                   |
      | name       | text     | false   | expression  | {"expression": "strtoupper(substr(value, 0, 1))"} |
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,name2
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | text | N |

  Scenario: The nested interpreter chains interpreters, the iterator applies one to every item
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                                                                                                                                                                                                                                                                       |
      | sku        | sku      | true    |             |                                                                                                                                                                                                                                                                                                                         |
      | tags       | text     | false   | nested      | {"interpreters":[{"type":"expression","interpreterConfig":{"expression":"explode(';', value)"}},{"type":"iterator","interpreterConfig":{"interpreter":{"type":"expression","interpreterConfig":{"expression":"substr(value, 0, 1)"}}}},{"type":"expression","interpreterConfig":{"expression":"implode(';', value)"}}]} |
    And there is a file "products.csv" with the content:
      """
      sku,tags
      A-1,super;duper;object
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | text | s;d;o |

  Scenario: The iterator interpreter fails a row whose value is no list
    Given the import definition does not stop on exceptions
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                                               |
      | sku        | sku      | true    |             |                                                                                 |
      | tags       | text     | false   | iterator    | {"interpreter": {"type": "default_value", "interpreterConfig": {"value": "x"}}} |
    And there is a file "products.csv" with the content:
      """
      sku,tags
      A-1,a;b
      """
    When I import the file "products.csv" with the import definition
    Then there should be 0 objects of definition

  Scenario: The donotsetonempty interpreter keeps the stored value when the column is empty
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter     |
      | sku        | sku      | true    |                 |
      | name       | text     | false   | donotsetonempty |
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,Chair
      A-2,Table
      """
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,
      A-2,Desk
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | text  |
      | A-1 | Chair |
      | A-2 | Desk  |

  Scenario: Without an interpreter an empty column empties the field
    Given the import definition maps:
      | fromColumn | toColumn | primary |
      | sku        | sku      | true    |
      | name       | text     | false   |
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,Chair
      """
    And I import the file "products.csv" with the import definition
    And there is a file "products.csv" with the content:
      """
      sku,name
      A-1,
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | text |
      | A-1 |      |

  Scenario: The asset_by_path interpreter sets nothing for an asset that does not exist
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter   | interpreterConfig   |
      | sku        | sku      | true    |               |                     |
      | image      | image    | false   | asset_by_path | {"path": "/images"} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,asset1.jpg
      A-2,asset2.jpg
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | image              |
      | A-1 | /images/asset1.jpg |
      | A-2 | null               |

  Scenario: The external_image interpreter ignores values that are no URL
    Given the import definition maps:
      | fromColumn | toColumn      | primary | interpreter    |
      | sku        | sku           | true    |                |
      | image      | externalImage | false   | external_image |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://images.example.test/photo-1604614440637
      A-2,not a url
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | externalImage                                   |
      | A-1 | https://images.example.test/photo-1604614440637 |
      | A-2 |                                                 |

  Scenario: The asset_url interpreter downloads the file into the folder of the configuration
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig               |
      | sku        | sku      | true    |             |                                 |
      | image      | image    | false   | asset_url   | {"path": "/downloads/products"} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/img/logo-full.jpg
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | image          | /downloads/products/logo-full.jpg |
      | image.mimeType | image/jpeg                        |

  # Suspected bug: AssetUrlInterpreter::getFileName() looks the header up as $headers['Content-Disposition'], but the
  # PSR-18 client of the app (Symfony's Psr18Client) returns lower-case header names, so the configured
  # "use_content_disposition" never takes effect and the file is named after the URL.
  @wip
  Scenario: The asset_url interpreter names the file after the Content-Disposition header when configured
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                       |
      | sku        | sku      | true    |             |                                                         |
      | image      | image    | false   | asset_url   | {"path": "/downloads", "use_content_disposition": true} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/attachment?id=7
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | image | /downloads/named-by-header.jpg |

  Scenario: The asset_url interpreter reuses the asset of a URL it downloaded before
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                  |
      | sku        | sku      | true    |             |                                                    |
      | image      | image    | false   | asset_url   | {"path": "/downloads", "deduplicate_by_url": true} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/photo.jpg
      A-2,https://assets.example.test/photo.jpg
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | image                |
      | A-1 | /downloads/photo.jpg |
      | A-2 | /downloads/photo.jpg |

  Scenario: The asset_url interpreter reuses an asset with the same content
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig                                   |
      | sku        | sku      | true    |             |                                                     |
      | image      | image    | false   | asset_url   | {"path": "/downloads", "deduplicate_by_hash": true} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/first.jpg
      A-2,https://mirror.example.test/second.jpg
      A-3,https://assets.example.test/other.jpg
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | image                |
      | A-1 | /downloads/first.jpg |
      | A-2 | /downloads/first.jpg |
      | A-3 | /downloads/other.jpg |

  # Suspected bug: without deduplication AssetUrlInterpreter creates a new asset under the file name of the URL every
  # time; the second row (or the next import) with the same URL fails with a DuplicateFullPathException instead of
  # getting an asset of its own.
  @wip
  Scenario: Without deduplication every row downloads its own asset
    Given the import definition does not stop on exceptions
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig      |
      | sku        | sku      | true    |             |                        |
      | image      | image    | false   | asset_url   | {"path": "/downloads"} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/photo.jpg
      A-2,https://assets.example.test/photo.jpg
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | image                  |
      | A-1 | /downloads/photo.jpg   |
      | A-2 | /downloads/photo_1.jpg |

  Scenario: A URL that cannot be downloaded fails the row
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig      |
      | sku        | sku      | true    |             |                        |
      | image      | image    | false   | asset_url   | {"path": "/downloads"} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,https://assets.example.test/missing.jpg
      """
    When I try to import the file "products.csv" with the import definition
    Then the import should have failed with "Unable to download asset from URL https://assets.example.test/missing.jpg"

  Scenario: A value that is no URL fails the row of the asset_url interpreter
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter | interpreterConfig      |
      | sku        | sku      | true    |             |                        |
      | image      | image    | false   | asset_url   | {"path": "/downloads"} |
    And there is a file "products.csv" with the content:
      """
      sku,image
      A-1,photo.jpg
      """
    When I try to import the file "products.csv" with the import definition
    Then the import should have failed with "is not a valid URL"

  Scenario Outline: The type_casting interpreter casts "<value>" to <type>
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter  | interpreterConfig    |
      | sku        | sku      | true    |              |                      |
      | value      | <field>  | false   | type_casting | {"toType": "<type>"} |
    And there is a file "products.csv" with the content:
      """
      sku,value
      A-1,<value>
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | <field> | <expected> |

    Examples:
      | type    | field  | value | expected |
      | int     | number | 42.7  | 42       |
      | float   | number | 42.7  | 42.7     |
      | string  | text   | 42.7  | 42.7     |
      | boolean | flag   | 0     | false    |
      | boolean | flag   | yes   | true     |

  Scenario: The carbon interpreter reads a date without a format
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter |
      | sku        | sku      | true    |             |
      | date       | date     | false   | carbon      |
    And there is a file "products.csv" with the content:
      """
      sku,date
      A-1,2026-12-24
      A-2,
      """
    When I import the file "products.csv" with the import definition
    Then the objects of definition should be:
      | sku | date       |
      | A-1 | 2026-12-24 |
      | A-2 | null       |

  Scenario Outline: The coreshop_price interpreter reads "<value>" as <expected> cents
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter    | interpreterConfig      |
      | sku        | sku      | true    |                |                        |
      | price      | number   | false   | coreshop_price | {"isFloat": <isFloat>} |
    And there is a file "products.csv" with the content:
      """
      sku,price
      A-1,"<value>"
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | number | <expected> |

    Examples:
      | value | isFloat | expected |
      | 10.5  | true    | 1050     |
      | 10,55 | true    | 1055     |
      | 1050  | false   | 1050     |

  Scenario: The coreshop_money interpreter falls back to the currency of the configuration
    Given the import definition maps:
      | fromColumn | toColumn | primary | interpreter    | interpreterConfig                                |
      | sku        | sku      | true    |                |                                                  |
      | price      | money    | false   | coreshop_money | {"isFloat": true, "currency": "%currency(EUR)%"} |
    And there is a file "products.csv" with the content:
      """
      sku,price
      A-1,"10,50"
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | money | 1050 EUR |

  # Suspected bug: MoneyInterpreter::resolveCurrency() is called with the amount already converted to cents, so it can
  # never find the currency code of the value ("10.50 USD") and always falls back to the configured currency.
  @wip
  Scenario: The coreshop_money interpreter uses the currency code of the value
    Given the site has a currency "Dollar" with iso "USD"
    And the import definition maps:
      | fromColumn | toColumn | primary | interpreter    | interpreterConfig                                |
      | sku        | sku      | true    |                |                                                  |
      | price      | money    | false   | coreshop_money | {"isFloat": true, "currency": "%currency(EUR)%"} |
    And there is a file "products.csv" with the content:
      """
      sku,price
      A-1,10.50 USD
      """
    When I import the file "products.csv" with the import definition
    Then the object of definition with the "sku" "A-1" should have:
      | money | 1050 USD |
