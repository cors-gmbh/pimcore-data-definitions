# Import definitions

An import definition reads rows from a provider and creates or updates one data object of the selected class per row.
This page describes the settings and the order in which the services of a definition are called.

## Settings

The *Settings* tab of an import definition:

| Setting | Description |
| --- | --- |
| Name | Unique name; the console commands accept it instead of the ID |
| Provider | Data source, see [Import providers](02-providers.md). Configured in the *Provider settings* tab |
| Loader | Finds the existing object for a row. Empty means `primary_key`, see [Loaders](04-loaders-cleaners-persisters.md#loaders) |
| Class | Data object class to import into |
| Object path | Parent folder of new objects, created if missing. Prefix with `@` to use an expression, see below |
| Key | Key of new objects. Prefix with `@` to use an expression. Empty generates a unique ID |
| Cleaner | What happens to objects a previous run imported and this run did not, see [Cleaners](04-loaders-cleaners-persisters.md#cleaners) |
| Persister | Saves the object. Empty means `persister`, see [Persisters](04-loaders-cleaners-persisters.md#persisters) |
| Filter | Service that can skip rows; none is bundled, see [Extending](../08-extending.md#filters) |
| Runner | Service called before and after each row; none is bundled, see [Extending](../08-extending.md#runners) |
| Relocate existing objects | Also move existing objects to the object path |
| Rename existing objects | Also set the key of existing objects |
| Skip existing objects | Only create new objects, leave existing ones untouched |
| Skip new objects | Only update existing objects, never create one |
| Create version | Create a Pimcore version when saving; off disables versioning during the import |
| Stop on exception | Abort the run on the first failing row; off logs the error and continues with the next row |
| Omit mandatory check | Save objects even if mandatory fields are empty |
| Force load object | Load the found object with `force` (bypasses the cache), for example when a class was changed |
| Failure notification document | Email document sent after an import with errors |
| Success notification document | Email document sent after an import without errors |

The notification email receives the params `exceptions`, `objectIds`, `className`, `countObjects`,
`countExceptions`, `name` and `provider`.

## Object path and key

*Object path* and *Key* are used as literal values unless they start with `@`. Then the rest is evaluated as a
Symfony expression, with the columns of the current row as variables:

| Setting | Value | Result for the row `{"sku": "A-1", "brand": "acme"}` |
| --- | --- | --- |
| Object path | `/products` | `/products` |
| Object path | `@'/products/' ~ brand` | `/products/acme` |
| Key | `@sku` | `A-1` |
| Key | `@sku ~ '-' ~ brand` | `A-1-acme` |

The key is made a valid and unique object key before saving. Existing objects keep their path and key unless
*Relocate existing objects* or *Rename existing objects* is set.

## Mapping

The *Mapping* tab lists the system columns (`id`, `published`, `key`, `parentId`, `parent`, `type`) and the fields of
the class as *To column*. Localized fields appear once per language, object brick, field collection and
classification store fields once per brick, collection type or key; for these the matching setter is preselected.
For each field you choose:

| Column | Description |
| --- | --- |
| From column | Column of the provider. `Custom` passes no value (`null`), useful with interpreters that produce a value themselves, such as `default_value` or `expression` |
| Primary identifier | Fields used by the `primary_key` loader to find an existing object |
| Interpreter | Transforms the value before it is set, see [Interpreters](../05-interpreters.md) |
| Setter | Writes the value into a field that needs more than `setValue()`, see [Setters](03-setters.md) |

Fields without a from column are not touched. Without a setter, the value is set with `$object->setValue($toColumn, $value)`.

## Processing a row

For every row of the provider, the importer:

1. Asks the loader for an existing object, otherwise creates a new one in the object path with the key.
2. Skips the row if *Skip new objects* or *Skip existing objects* applies.
3. Asks the filter whether to import the row.
4. Calls `preRun()` of the runner.
5. For every mapping entry: runs the interpreter, asks a `SetterRunnerInterface` runner whether to set the field,
   then calls the setter or `setValue()`.
6. Asks a `SaveRunnerInterface` runner whether to save, then calls the persister.
7. Calls `postRun()` of the runner.

After the last row, the cleaner runs with the IDs of all imported objects (skipped when the run was stopped), and the
notification document is sent. Every 50 rows Pimcore's garbage collection runs.

A runner implementing `ImportStartFinishRunnerInterface` is additionally called once before the first and after the
last row.

## Starting an import

Start an import with *Run import* in Studio or with `data-definitions:import` on the console. The provider reads the
file and other inputs from the run params, for example:

```bash
bin/console data-definitions:import -d products -p '{"asset": "/imports/products.csv"}'
```

See [Import providers](02-providers.md) for the params of each provider, [Runs](../07-runs.md) for the run history and
[Commands](../06-commands.md) for all options.
