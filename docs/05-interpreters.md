# Interpreters

An interpreter transforms the value of a mapping entry before it is set on the object (import) or written to the file
(export). You select it per mapping entry; its configuration appears below the selection.

Interpreters can be chained with `nested`, applied conditionally with `conditional` and applied to each element of an
array with `iterator`.

## Bundled interpreters

| Type | Input | Configuration | Returns |
| --- | --- | --- | --- |
| `asset_by_path` | file name | `path` (asset folder) | The asset `<path>/<value>`, or `null` |
| `asset_url` | URL | see [asset_url](#asset_url-and-assets_url) | An asset downloaded from the URL |
| `assets_url` | array of URLs | as `asset_url` | An array of assets, or `null` if none could be created |
| `carbon` | date string | `date_format` (PHP date format, optional) | A `Carbon` date, or `null` for an empty value |
| `checkbox` | any | – | `true`/`false` for values like `1`, `yes`, `on`, `true` and their opposites; `null` for an empty string or an unknown word |
| `conditional` | any | `condition` (expression), `true_interpreter`, `false_interpreter` | The result of the interpreter chosen by the condition |
| `default_value` | ignored | `value` | The configured value |
| `definition` | ignored | `definition` (ID of an import definition using the `raw` provider) | Imports the current row with that definition and returns the imported object, or an array of objects if it did not import exactly one |
| `donotsetonempty` | any | – | The value; for `null`, `''` or an empty array the field is not set at all |
| `expression` | any | `expression` | The result of the Symfony expression, see [Expression variables](#expression-variables) |
| `external_image` | URL / `ExternalImage` | – | Import: an `ExternalImage` for a valid URL; export: the URL of the `ExternalImage` |
| `href` | ID | `type` (`object`, `asset`, `document`), `class` (for objects) | The element with that ID, or `null` |
| `import_rule` | any | `rules` | The value after applying the matching import rules, see [Import rules](#import-rules) |
| `iterator` | array | `interpreter` | The array with the interpreter applied to every element (`[]` for `null`) |
| `link` | URL or text / `Link` | – | Import: a `Link` (direct link for a valid URL, the value as text); export: the href of the `Link` |
| `mapping` | scalar | `mapping` (list of `from` → `to`), `return_null_when_not_found` | The mapped value; unmapped values are returned unchanged or as `null` |
| `metadata` | element | `class` (`ElementMetadata` or `ObjectMetadata`), `metadata` (JSON object of metadata values) | A metadata wrapper for advanced many-to-many relations |
| `multi_href` | object ID | `class` | An array with the object of that ID; the unchanged value if none was found |
| `nested` | any | `interpreters` (list) | The value after passing it through every interpreter in order |
| `object_resolver` | any | `class`, `field`, `match_unpublished` | The object whose `field` equals the value if exactly one matches, otherwise `null` |
| `quantity_value` | number | `unit` (unit ID) | A `QuantityValue` with the unit; `''` becomes a `null` value |
| `specific_object` | ignored | `objectId` | The object with the configured ID |
| `twig` | any | `template` | The rendered Twig template, see [Expression variables](#expression-variables) |
| `type_casting` | any | `toType` (`int`, `float`, `string`, `boolean`) | The value cast to that type |

With CoreShop installed:

| Type | Input | Configuration | Returns |
| --- | --- | --- | --- |
| `coreshop_currency` | ISO code | – | The CoreShop currency with that code |
| `coreshop_money` | amount | `isFloat`, `currency` (currency ID) | A `Money` value in the configured currency (non-numeric characters are stripped, `,` is read as decimal point); `null` without a currency |
| `coreshop_price` | number | `isFloat` | The price as integer; with `isFloat` the value is multiplied by 100 |
| `coreshop_stores` | ignored | `stores` (store IDs) | The configured store IDs |

## asset_url and assets_url

`asset_url` downloads the file at the URL and creates an asset. The URL is stored in the asset metadata `origin_url`
and an MD5 hash of the content in `origin_hash`, so later imports can find the asset again.

| Setting (key) | Description |
| --- | --- |
| Target folder (`asset_folder`) | Asset folder for new assets; created if missing |
| Reuse identical assets (`deduplicate_by_url`) | Reuse the asset already downloaded from this URL (`origin_url`) instead of downloading it again |
| `deduplicate_by_hash` | Reuse an asset with the same content (`origin_hash`) |
| `use_content_disposition` | Take the file name from the `Content-Disposition` header; otherwise the last URL segment is used |
| Relocate existing objects (`relocate_existing_objects`) | Move a reused asset into the target folder |
| Rename existing objects (`rename_existing_objects`) | Rename a reused asset to the downloaded file name |

The download uses the PSR-18 HTTP client of the application. A URL that is not valid or does not answer with
status 200 fails the row.

## Expression variables

`expression`, `conditional` (condition) and `twig` (template) see these variables:

| Variable | Content |
| --- | --- |
| `value` | The incoming value |
| `object` | The object being imported or exported |
| `data` | The current row (import) or the values collected so far (export) |
| `data_set` | The data set of the provider (import) |
| `map` | The mapping entry |
| `definition` | The definition |
| `params` | The run params |
| `configuration` | The interpreter configuration |
| `container` | The service container (`expression` and `conditional` only) |

```text
value ~ ' (' ~ data['unit'] ~ ')'
object.getId() ? value : 'new'
params['channel'] == 'b2b' ? value * 0.9 : value
```

The expressions run in CoreShop's expression language (`coreshop.expression_language`).

## Import rules

The `import_rule` interpreter applies a list of rules to the value. Each rule has a name, an *active* flag,
conditions and actions. Rules are checked in order; an active rule whose conditions are all met (or that has no
conditions) applies its actions in order, and each action returns the new value. The `object` action works on the
value returned so far, while the `value` variable of expressions always holds the original input.

| Kind | Type | Configuration | What it does |
| --- | --- | --- | --- |
| Condition | `expression` | `expression` | Met if the expression is truthy |
| Action | `expression` | `expression` | Returns the result of the expression |
| Action | `object` | `object` (object ID) | Returns that object; if the value is an array, appends the object |

Conditions and actions see the variables `value`, `object`, `map`, `data`, `params`, `data_set` and `container`.

The rule editor in Studio can export the rules of a mapping entry to an XLSX file and import them again, which helps
when many rules are maintained outside Pimcore.

## Custom interpreters

Implement `InterpreterInterface`, see [Extending](08-extending.md#interpreters). Custom import rule conditions and
actions are described there as well.
