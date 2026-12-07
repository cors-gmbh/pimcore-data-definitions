# Getting started

This page explains the building blocks of a definition, where to find them in Studio and what an installation needs
besides the bundle itself.

## Concepts

A **definition** is a named, reusable configuration. There are two kinds:

| Kind | Reads from | Writes to | Built from |
| --- | --- | --- | --- |
| Import definition | a provider (file, database, raw data) | data objects of one class | provider, loader, filter, runner, interpreters, setters, persister, cleaner |
| Export definition | data objects of one class (fetcher) | a file (export provider) | fetcher, runner, getters, interpreters, export provider |

Every building block is a service registered under a short type name (for example `csv`, `primary_key`, `expression`).
A definition stores only these type names and their configuration, so you can replace any of them with your own
service, see [Extending](08-extending.md).

The **mapping** connects columns: for an import, a column of the provider (*from column*) to a field of the class
(*to column*); for an export, a field of the class to a column of the export file. Each mapping entry can run an
[interpreter](05-interpreters.md) to transform the value and a [setter](03-import/03-setters.md) or
[getter](04-export-definitions.md#getters) to read or write fields that are not plain object fields.

Every execution of a definition is recorded as a [run](07-runs.md) with status, counters and a log.

## Studio

The bundle adds the group *Automation & Integration → Data Definitions* to the Studio main navigation:

| Entry | Content |
| --- | --- |
| Import Definitions | List of import definitions; each opens with the tabs *Settings*, *Provider settings*, *Mapping* and *Runs* |
| Export Definitions | List of export definitions with the same tabs |
| Runs | The runs of all definitions |

A typical import:

1. *Import Definitions → Add*, enter a name.
2. *Settings*: choose the provider and the class, set the object path and key (see
   [Import definitions](03-import/01-import-definitions.md)).
3. *Provider settings*: configure the provider, for example delimiter and example data of a CSV file. The example
   data defines the columns available in the mapping.
4. *Mapping*: assign provider columns to class fields, mark at least one entry as *Primary identifier* so existing
   objects are found again, configure interpreters and setters where needed. Save.
5. *Run import*: choose or upload the file and start the run. Follow it in the *Runs* tab.

## Permissions

Definitions and runs are protected by two Pimcore user permissions. Assign them to users or roles in Studio; admin
users have both.

| Permission | Grants |
| --- | --- |
| `data_definitions_permission_data_definitions_import` | Import definitions and their runs |
| `data_definitions_permission_data_definitions_export` | Export definitions and their runs |

## Workers

The bundle defines its messenger transports itself (Doctrine transport on the default connection):

| Transport | Used by | Retries |
| --- | --- | --- |
| `data_definitions_run` | Runs started from Studio (default) and `--async` runs from the console | none, a failed run is recorded as `failed` |
| `data_definitions_import` | Rows queued by `data-definitions:async-import` | 5, starting after 5 minutes, then moved to `data_definitions_import_failed` |

Keep a worker running for each transport you use, for example with Supervisor:

```bash
bin/console messenger:consume data_definitions_run
bin/console messenger:consume data_definitions_import
```

Run history older than `runs.retention_days` is removed by Pimcore's maintenance job (`pimcore:maintenance`), see
[Configuration](02-configuration.md).

## Updating an existing installation

The run history tables `data_definitions_run` and `data_definitions_run_log` are created by
`pimcore:bundle:install` on new installations. On an installation that was installed before the run history existed,
create them with the bundle's migration:

```bash
bin/console doctrine:migrations:migrate --prefix='Instride\Bundle\DataDefinitionsBundle\Migrations'
```

Definitions saved as PHP files by older versions (`var/config/importdefinitions.php`,
`var/config/exportdefinitions.php`) can be converted to YAML with the `convert-to-yaml` commands, see
[Commands](06-commands.md).

> [!NOTE]
> The classic admin (ExtJS) UI is gone. Custom configuration UIs for your own services are React components in the
> Studio plugin, see [Extending](08-extending.md#studio-configuration-components).
