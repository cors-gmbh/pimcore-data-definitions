# Setters

A setter writes the (interpreted) value of a mapping entry into the object. Without a setter, the importer calls
`$object->setValue($toColumn, $value)`, which is enough for plain fields. For localized fields, object bricks, field
collections and classification stores the mapping preselects the matching setter.

## Bundled setters

| Type | Configuration | What it does |
| --- | --- | --- |
| `localizedfield` | `language` | Sets the localized field in the configured language |
| `objectbrick` | `class` (brick), `brickField` (brick field of the class) | Creates the brick if missing and sets the field inside it |
| `fieldcollection` | `class` (collection type), `field` (field collection field of the class), `keys` | Updates the matching collection item or appends a new one, see below |
| `classificationstore` | `field`, `groupConfig` (group ID), `keyConfig` (key ID) | Activates the group if needed and sets the key value |
| `key` | – | Sets the object key from the value (made a valid key) |
| `object_type` | – | Sets the object type: `folder`, `variant`, anything else becomes `object` |
| `relation` | – | Adds the value (an element or a list of elements) to a relation field, keeping existing relations |

With CoreShop installed:

| Type | Configuration | What it does |
| --- | --- | --- |
| `coreshop_store_price` | `stores` (store IDs) | Calls `set<Field>($value, $store)` for every selected store |
| `coreshop_store_values` | `stores` (store IDs), `type` | Calls `set<Field>OfType($type, $value, $store)` for every selected store |

## Field collections

A field collection can hold several items, so the setter needs to know which item a row belongs to. The `keys`
setting lists the columns that identify an item as `from:to` pairs, separated by commas: `from` is the provider
column, `to` the field of the collection item.

```text
keys: addressId:id,type:type
```

For each row the setter looks for an item of the configured type whose `id` equals the row's `addressId` and whose
`type` equals the row's `type`:

- found: the mapped field of that item is set;
- not found: a new item is created with the key fields and the mapped field, and appended.

Use the same `keys` value on every mapping entry of the same collection. For complex collections a custom
interpreter or setter is often simpler.

## Custom setters

Implement `SetterInterface` to write values your own way, see [Extending](../08-extending.md#setters).
