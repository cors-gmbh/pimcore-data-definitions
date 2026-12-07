# Import providers

An import provider reads the rows of an import. You configure it in the *Provider settings* tab; the file or data to
read is passed as run params when the import starts.

## Bundled providers

| Type | Reads | Provider settings |
| --- | --- | --- |
| `csv` | CSV file | `delimiter`, `enclosure`, `csvExample` (example rows, the first row defines the columns), `csvHeaders` (header line in the same format, for files without a header row) |
| `excel` | Spreadsheet file (XLSX, XLS, ODS, CSV) | `exampleFile` (asset ID of an example file, defines the columns), `sheetName` (worksheet to read, empty for the first), `skipFirstRow` (first row contains headers), `excelHeaders` (comma-separated column names replacing those in the file) |
| `json` | JSON file containing an array of flat objects | `jsonExample` (example array, defines the columns) |
| `xml` | XML file | `xPath` (selects the nodes to import), `exampleFile` (asset ID), `exampleXPath` (XPath for the example file) |
| `sql` | Pimcore database | `query` (SELECT statement, its columns are the import columns) |
| `external_sql` | Another database via Doctrine DBAL | `host`, `port`, `username`, `password`, `database`, `adapter` (DBAL driver, for example `pdo_mysql`), `query` |
| `raw` | Rows passed in the `data` param | `headers` (comma-separated column names) |

Each row is an associative array whose keys are the columns offered in the mapping. Only the top level becomes
columns: nested values reach the interpreter as arrays (for example for `iterator` or `assets_url`). For deeply nested
JSON or XML, prepare the rows in your own provider or pass them to the `raw` provider.

Provider-specific notes:

- `xml` turns the attributes of a selected node into columns prefixed with `attr_`.
- `sql` and `external_sql` run the query as written. Only give users you trust access to these definitions; the
  `external_sql` password is stored in the definition in plain text.

## Run params

The file-based providers (`csv`, `excel`, `json`, `xml`) read the file from the run params, in this order:

| Param | Description |
| --- | --- |
| `asset` | Asset path of the file. Files uploaded in the Studio start dialog are passed this way |
| `storage` + `file` | Path of the file inside a Flysystem storage (service name of the storage, for example `pimcore.asset.storage`) |
| `file` | Path of the file on the server |

`csv` additionally accepts `offset` (skip the first n rows) and `limit` (import at most n rows). `raw` requires
`data`, a JSON array of rows. `sql` and `external_sql` take no params.

```bash
bin/console data-definitions:import -d products -p '{"asset": "/imports/products.csv"}'
bin/console data-definitions:import -d products -p '{"storage": "pimcore.asset.storage", "file": "imports/products.csv"}'
bin/console data-definitions:import -d products -p '{"file": "/var/data/products.csv", "offset": 100, "limit": 50}'
bin/console data-definitions:import -d products -p '{"data": [{"sku": "A-1", "name": "Anvil"}]}'
```

The Studio start dialog shows a form field for each of these params; see [Runs](../07-runs.md#describing-run-params).

## Custom providers

Implement `ImportProviderInterface` to read from any other source, see
[Extending](../08-extending.md#import-providers).
