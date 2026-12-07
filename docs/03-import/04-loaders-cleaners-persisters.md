# Loaders, cleaners and persisters

These three services decide which object a row updates, how it is saved and what happens to objects an import no
longer delivers. Each is selected by type in the *Settings* tab of an import definition.

## Loaders

A loader returns the existing object for a row, or `null` to create a new one.

| Type | What it does |
| --- | --- |
| `primary_key` (default) | Searches the class listing (published and unpublished objects, variants and folders) for the object whose *Primary identifier* fields equal the raw row values of their from columns |

`primary_key` compares the uninterpreted column values. It fails the row if no mapping entry is marked as primary
identifier, or if more than one object matches.

## Persisters

A persister saves the object after all fields are set.

| Type | What it does |
| --- | --- |
| `persister` (default) | `$object->save()` |

Write your own persister to save differently, for example without triggering events or as a draft.

## Cleaners

A cleaner handles objects that a previous run of the same definition imported and the current run did not. The
bundle keeps the IDs of the imported objects per definition (table `data_definitions_import_log`); after each import
the cleaner receives the objects that are no longer part of it, and the list is replaced by the current IDs.

| Type | What it does |
| --- | --- |
| `none` | Nothing |
| `deleter` | Deletes the objects |
| `unpublisher` | Unpublishes the objects |
| `reference_cleaner` | Deletes objects nothing refers to, unpublishes the others |

> [!WARNING]
> Only objects of rows the current run processed count as present. Objects of rows that failed, were filtered or
> were skipped (*Skip existing objects*, *Skip new objects*) count as missing, and so does every object that is not
> in a partial file (for example with `limit`, or a delta file). A run that was stopped skips the cleaner.

The first run of a definition with a cleaner only records the imported objects; there is nothing to compare with yet.

## Custom services

See [Extending](../08-extending.md) for `LoaderInterface`, `PersisterInterface` and `CleanerInterface`.
