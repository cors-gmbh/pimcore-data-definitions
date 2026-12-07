# Commands

The bundle ships console commands to run, list and import definitions.

| Command | Description |
| --- | --- |
| `data-definitions:import` | Run an import definition |
| `data-definitions:export` | Run an export definition |
| `data-definitions:async-import` | Queue every row of an import as a separate message |
| `data-definitions:list:imports` | List import definitions (ID, name, provider) |
| `data-definitions:list:exports` | List export definitions (ID, name, provider) |
| `data-definitions:definition:import:import` | Create or update an import definition from a JSON file |
| `data-definitions:definition:import:export` | Create or update an export definition from a JSON file |
| `data-definition:configuration:importer:convert-to-yaml` | Convert legacy PHP import definitions to YAML files |
| `data-definition:configuration:exporter:convert-to-yaml` | Convert legacy PHP export definitions to YAML files |

## Running a definition

```bash
bin/console data-definitions:import -d products -p '{"asset": "/imports/products.csv"}'
bin/console data-definitions:export -d 3 -p '{"file": "/var/exports/products.csv"}'
```

| Option | Description |
| --- | --- |
| `-d`, `--definition` | ID or name of the definition |
| `-p`, `--params` | Run params as JSON object, passed unchanged to the services of the definition. Defaults to `{}` |
| `--async` | Only create the run and queue it; a `data_definitions_run` worker executes it |
| `--no-history` | Execute directly without recording a run (no run history, no run log) |

Without `--no-history`, every execution is recorded as a [run](07-runs.md). The command prints the run ID, status and
counters, and exits with code `1` when the run failed. `userId` in the params sets the Pimcore user the objects are
saved with; it defaults to `0`.

The params each provider and fetcher reads are listed in [Import providers](03-import/02-providers.md#run-params) and
[Export definitions](04-export-definitions.md#fetcher).

## Queuing rows

```bash
bin/console data-definitions:async-import -d products -p '{"asset": "/imports/products.csv"}'
```

Reads all rows of the provider and dispatches one message per row to the `data_definitions_import` transport. A
worker (`bin/console messenger:consume data_definitions_import`) imports the rows independently. This mode creates no
run, sends no notification and does not run the cleaner.

## Importing definitions

```bash
bin/console data-definitions:definition:import:import var/transfer/products.json
bin/console data-definitions:definition:import:export var/transfer/product-export.json
```

The argument is the path to a JSON export of a definition. A definition with the same name is updated, otherwise a
new one is created. Invalid data is rejected with the validation errors.

## Converting legacy definitions

Older versions stored all definitions in one PHP file. These commands write one YAML file per definition into
`var/config/import-definitions` or `var/config/export-definitions`:

```bash
bin/console data-definition:configuration:importer:convert-to-yaml var/config/importdefinitions.php
bin/console data-definition:configuration:exporter:convert-to-yaml var/config/exportdefinitions.php
```

The file argument is optional and defaults to the paths shown.
