# Configuration

The bundle works without configuration. This page lists the keys of the `data_definitions` configuration tree and
explains where definitions are stored.

## Reference

```yaml
# config/packages/data_definitions.yaml
data_definitions:
    runs:
        log_level: info                          # minimum level of log records stored per run
        max_log_entries: 50000                   # log records stored per run, 0 = unlimited
        retention_days: 30                       # finished runs older than this are removed by the maintenance job, 0 = keep forever
        upload_folder: '/Data Definitions/Uploads' # asset folder for files uploaded when starting a run in Studio

    config_location:
        import_definitions:
            write_target:
                type: symfony-config             # symfony-config, settings-store or disabled
                options:
                    directory: '%kernel.project_dir%/var/config/import-definitions'
        export_definitions:
            write_target:
                type: symfony-config
                options:
                    directory: '%kernel.project_dir%/var/config/export-definitions'
```

| Key | Default | Description |
| --- | --- | --- |
| `runs.log_level` | `info` | Minimum level stored in the run log: `debug`, `info`, `notice`, `warning`, `error`, `critical`, `alert`, `emergency` |
| `runs.max_log_entries` | `50000` | Maximum log records per run; further records are dropped and counted in the run message. `0` disables the limit |
| `runs.retention_days` | `30` | Finished, failed and cancelled runs created more than this many days ago are deleted (with their log) by the maintenance task `data_definitions_run_cleanup`. `0` keeps them |
| `runs.upload_folder` | `/Data Definitions/Uploads` | Files uploaded in the start dialog are stored as assets in a dated subfolder (`YYYY-MM-DD`) of this folder |
| `config_location.import_definitions` | `symfony-config` in `var/config/import-definitions` | Where import definitions are written, see below |
| `config_location.export_definitions` | `symfony-config` in `var/config/export-definitions` | Where export definitions are written, see below |

The tree also contains `driver`, `resources` and `pimcore_admin.install`, which register the definitions as CoreShop
resources. Leave them at their defaults.

## Definition storage

Definitions are Pimcore location-aware configurations, like Data Hub configurations or perspectives:

| `write_target.type` | Behaviour |
| --- | --- |
| `symfony-config` | Each definition is a YAML file named after its ID in `options.directory`. Commit the folder to deploy definitions with your code |
| `settings-store` | Definitions are stored in the Pimcore settings store (database) |
| `disabled` | Definitions cannot be saved in Studio; use this on production when the YAML files are deployed |

A definition file looks like this (shortened):

```yaml
# var/config/import-definitions/1.yaml
data_definitions:
    import_definitions:
        1:
            id: 1
            name: products
            provider: csv
            class: Product
            loader: primary_key
            objectPath: /products
            key: '@sku'
            cleaner: none
            configuration:
                delimiter: ','
                enclosure: '"'
            mapping:
                -   fromColumn: sku
                    toColumn: sku
                    primaryIdentifier: true
                    interpreter: null
                    interpreterConfig: null
                    setter: null
                    setterConfig: null
```

The keys of an import definition are `id`, `name`, `provider`, `class`, `runner`, `stopOnException`,
`failureNotificationDocument`, `successNotificationDocument`, `loader`, `objectPath`, `cleaner`, `key`, `filter`,
`persister`, `renameExistingObjects`, `relocateExistingObjects`, `skipNewObjects`, `skipExistingObjects`,
`createVersion`, `omitMandatoryCheck`, `forceLoadObject`, `configuration`, `mapping`, `creationDate` and
`modificationDate`. Export definitions use `id`, `name`, `fetcher`, `fetcherConfig`, `fetchUnpublished`, `provider`,
`class`, `configuration`, `runner`, `stopOnException`, `enableInheritance`, `failureNotificationDocument`,
`successNotificationDocument`, `mapping` (with `getter`/`getterConfig` instead of `setter`/`setterConfig`),
`creationDate` and `modificationDate`. The meaning of each setting is described in
[Import definitions](03-import/01-import-definitions.md) and [Export definitions](04-export-definitions.md).
