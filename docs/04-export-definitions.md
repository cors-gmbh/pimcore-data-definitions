# Export definitions

An export definition fetches data objects of one class, reads the mapped fields of each object and writes them to a
file through an export provider.

## Settings

| Setting | Description |
| --- | --- |
| Name | Unique name; the console commands accept it instead of the ID |
| Provider | File format, see [Export providers](#export-providers). Configured in the *Provider settings* tab |
| Class | Data object class to export |
| Fetcher | Selects the objects, see [Fetcher](#fetcher) |
| Runner | Export runner called before and after each object; none is bundled, see [Extending](08-extending.md#runners) |
| Stop on exception | Abort the export on the first failing object; off logs the error and continues |
| Fetch unpublished | Also export unpublished objects |
| Enable inheritance | Read inherited values while exporting |
| Failure notification document | Email document sent after an export with errors |
| Success notification document | Email document sent after an export without errors |

## Mapping

The *Mapping* tab lists the fields of the class as *From column*. For each field you choose:

| Column | Description |
| --- | --- |
| To column | Name of the column in the export file |
| Getter | Reads values that are not plain object fields, see [Getters](#getters). Without a getter, `get<FromColumn>()` is called |
| Interpreter | Transforms the value before it is written, see [Interpreters](05-interpreters.md) |

## Fetcher

| Type | Configuration | What it does |
| --- | --- | --- |
| `objects` | `unpublished` (*Fetch unpublished objects*) | Lists the objects of the class, ordered by ID, in batches of 50 |

`objects` reads these run params:

| Param | Description |
| --- | --- |
| `root` | Object ID; only objects in this subtree (including the object itself) |
| `only_direct_children` | `true`: only direct children of `root` |
| `ids` | JSON array of object IDs |
| `condition` | SQL condition added to the object listing |
| `query` | Full-text search |

## Export providers

| Type | Writes | Provider settings |
| --- | --- | --- |
| `csv` | CSV with a header row built from the column names | `delimiter`, `enclosure`, `escape` |
| `excel` | XLSX with a header row built from the column names | – |
| `json` | JSON array of objects | – |
| `xml` | XML with an `<export>` root, one `<object>` per object, values as `<property name="…">` and arrays as `<collection>` | `xsltPath` (asset path of an XSLT stylesheet applied to the result) |

The export file is written to the path in the `file` run param, a path on the server. Without `file`, nothing is
written.

```bash
bin/console data-definitions:export -d product-export -p '{"file": "/var/exports/products.csv", "root": 42}'
```

The XSLT transformation runs the `xsltproc` command, which has to be installed on the server.

## Getters

A getter reads a value of the object for a mapping entry.

| Type | Configuration | What it returns |
| --- | --- | --- |
| `localizedfield` | `language` | The localized field in the configured language |
| `objectbrick` | `class` (brick), `brickField` | The field of the brick |
| `fieldcollection` | `class` (collection type), `field` | The field of every item of that type, keyed by item index |
| `classificationstore` | `field`, `groupConfig`, `keyConfig` | The value of one classification store key |
| `classificationstore_field` | – | All active values of the classification store, keyed `<groupId>-<keyId>-<language>` |

With CoreShop installed:

| Type | Configuration | What it returns |
| --- | --- | --- |
| `coreshop_store_price` | `stores` (store IDs) | The price per store, keyed by store ID |
| `coreshop_store_values` | `stores` (store IDs), `type` | The store values of the given type per store, keyed by store ID |

A getter implementing `DynamicColumnGetterInterface` returns several columns at once, see
[Extending](08-extending.md#getters).
