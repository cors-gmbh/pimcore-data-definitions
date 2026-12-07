# Extending

Every building block of a definition is a tagged service. Register your own service under a new type and it appears
in the selection lists in Studio; definitions store only the type name.

## Extension points

| Extension | Interface (namespace `Instride\Bundle\DataDefinitionsBundle\…`) | Tag | `form-type` |
| --- | --- | --- | --- |
| Import provider | `Provider\ImportProviderInterface` | `data_definitions.import_provider` | yes |
| Export provider | `Provider\ExportProviderInterface` | `data_definitions.export_provider` | yes |
| Loader | `Loader\LoaderInterface` | `data_definitions.loader` | – |
| Filter | `Filter\FilterInterface` | `data_definitions.filter` | – |
| Runner (import) | `Runner\RunnerInterface` | `data_definitions.runner` | – |
| Runner (export) | `Runner\ExportRunnerInterface` | `data_definitions.export_runner` | – |
| Interpreter | `Interpreter\InterpreterInterface` | `data_definitions.interpreter` | yes |
| Setter | `Setter\SetterInterface` | `data_definitions.setter` | yes |
| Getter | `Getter\GetterInterface` | `data_definitions.getter` | yes |
| Fetcher | `Fetcher\FetcherInterface` | `data_definitions.fetcher` | yes |
| Persister | `Persister\PersisterInterface` | `data_definitions.persister` | – |
| Cleaner | `Cleaner\CleanerInterface` | `data_definitions.cleaner` | – |
| Import rule condition | `Rules\Condition\ImportRuleConditionCheckerInterface` | `data_definitions.import_rule.condition` | yes |
| Import rule action | `Rules\Action\ImportRuleProcessorInterface` | `data_definitions.import_rule.action` | yes |

Tag attributes:

| Attribute | Description |
| --- | --- |
| `type` | Type name stored in the definition. Defaults to the class name in snake case (`MyInterpreter` → `my_interpreter`) |
| `form-type` | Symfony form type validating the configuration of the service. Without it, the configuration is discarded when the definition is saved (`NoConfigurationType`) |

Loaders, filters, runners, persisters and cleaners have no configuration; they are selected by type only.

## Registering services

Register a service explicitly when it has a configuration or a fixed type name:

```yaml
services:
    App\DataDefinitions\Interpreter\SlugInterpreter:
        autoconfigure: false
        tags:
            - { name: data_definitions.interpreter, type: slug, form-type: App\Form\Type\SlugInterpreterType }
```

Services without configuration can rely on autoconfiguration: every class implementing one of the interfaces above
(except the import rule ones) is tagged automatically, with the type derived from the class name.

```yaml
services:
    _defaults:
        autowire: true
        autoconfigure: true

    App\DataDefinitions\:
        resource: '../src/DataDefinitions'
```

> [!WARNING]
> An autoconfigured service that also has an explicit tag is registered twice: under the explicit `type` and under the
> type derived from its class name. Set `autoconfigure: false` on services you tag yourself.

A configuration form type is a plain Symfony form type whose fields are the configuration keys:

```php
namespace App\Form\Type;

use Symfony\Component\Form\AbstractType;
use Symfony\Component\Form\Extension\Core\Type\TextType;
use Symfony\Component\Form\FormBuilderInterface;

final class SlugInterpreterType extends AbstractType
{
    public function buildForm(FormBuilderInterface $builder, array $options): void
    {
        $builder->add('separator', TextType::class);
    }
}
```

The fields of the configuration are edited in Studio by a React component, see
[Studio configuration components](#studio-configuration-components).

## Context objects

Most services receive a context object instead of single arguments. All contexts offer `getDefinition()`,
`getParams()` (the run params) and `getConfiguration()`. Only interpreter and fetcher contexts fill
`getConfiguration()`; setters and getters read their configuration from `getMapping()->getSetterConfig()` or
`getMapping()->getGetterConfig()`.

| Context | Additional methods |
| --- | --- |
| `Context\InterpreterContextInterface` | `getValue()`, `getDataRow()`, `getDataSet()`, `getObject()`, `getMapping()` |
| `Context\SetterContextInterface` | `getValue()`, `getDataRow()`, `getDataSet()`, `getObject()`, `getMapping()` |
| `Context\GetterContextInterface` | `getObject()`, `getMapping()` |
| `Context\LoaderContextInterface` | `getDataRow()`, `getDataSet()`, `getClass()` |
| `Context\FilterContextInterface` | `getDataRow()`, `getDataSet()`, `getObject()` |
| `Context\RunnerContextInterface` | `getDataRow()`, `getDataSet()`, `getObject()` (each can be `null`) |
| `Context\FetcherContextInterface` | – |

Filters, runners, interpreters, setters, persisters and cleaners of an import that implement
`Psr\Log\LoggerAwareInterface` get the importer's logger, so their records end up in the [run log](07-runs.md#logging). Cleaners implementing `Model\ParamsAwareInterface` receive the run params. Any service
can describe the params it reads for the Studio start dialog, see [Describing run params](07-runs.md#describing-run-params).

## Interpreters

```php
namespace App\DataDefinitions\Interpreter;

use Instride\Bundle\DataDefinitionsBundle\Context\InterpreterContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Interpreter\InterpreterInterface;
use Symfony\Component\String\Slugger\AsciiSlugger;

final class SlugInterpreter implements InterpreterInterface
{
    public function interpret(InterpreterContextInterface $context): mixed
    {
        $separator = $context->getConfiguration()['separator'] ?? '-';

        return (string) (new AsciiSlugger())->slug((string) $context->getValue(), $separator)->lower();
    }
}
```

Throw `Exception\DoNotSetException` to leave the field untouched. The same interpreter is offered for
import and export mappings; check `$context->getDefinition()` against `Model\ImportDefinitionInterface` or
`Model\ExportDefinitionInterface` if it has to behave differently.

## Setters

```php
use Instride\Bundle\DataDefinitionsBundle\Context\SetterContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Setter\SetterInterface;

final class UppercaseNameSetter implements SetterInterface
{
    public function set(SetterContextInterface $context): void
    {
        $context->getObject()->setName(strtoupper((string) $context->getValue()));
    }
}
```

`$context->getMapping()->getToColumn()` is the target field, `getSetterConfig()` the setter configuration.

## Getters

A getter returns the value for one export column:

```php
use Instride\Bundle\DataDefinitionsBundle\Context\GetterContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Getter\GetterInterface;

final class FullPathGetter implements GetterInterface
{
    public function get(GetterContextInterface $context): mixed
    {
        return $context->getObject()->getFullPath();
    }
}
```

A getter implementing `Getter\DynamicColumnGetterInterface` returns an array instead; its keys become columns of
the export and are merged into the row. Return the same keys in the same order for every object.

## Import providers

```php
use Instride\Bundle\DataDefinitionsBundle\Filter\FilterInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportMapping\FromColumn;
use Instride\Bundle\DataDefinitionsBundle\Provider\ArrayImportDataSet;
use Instride\Bundle\DataDefinitionsBundle\Provider\ImportDataSetInterface;
use Instride\Bundle\DataDefinitionsBundle\Provider\ImportProviderInterface;

final class ApiProvider implements ImportProviderInterface
{
    public function testData(array $configuration): bool
    {
        return true;
    }

    /** The columns offered in the mapping. */
    public function getColumns(array $configuration): array
    {
        return array_map(static function (string $name): FromColumn {
            $column = new FromColumn();
            $column->setIdentifier($name);
            $column->setLabel($name);

            return $column;
        }, ['sku', 'name', 'price']);
    }

    public function getData(
        array $configuration,
        ImportDefinitionInterface $definition,
        array $params,
        ?FilterInterface $filter = null,
    ): ImportDataSetInterface {
        $rows = []; // fetch the rows, each an array keyed by column

        return new ArrayImportDataSet($rows);
    }
}
```

For large sources return a `Provider\ImportDataSet` with an iterator (and an optional row callback) or a
`Provider\TraversableImportDataSet`, so rows are read one by one instead of loading everything into memory.

## Export providers

An export provider receives every row with `addExportData()` and writes the result in `exportData()` after the last
object. `$params` are the run params, for example the target `file`.

```php
use Instride\Bundle\DataDefinitionsBundle\Model\ExportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Provider\ExportProviderInterface;

final class NdjsonProvider implements ExportProviderInterface
{
    private array $rows = [];

    public function addExportData(array $data, array $configuration, ExportDefinitionInterface $definition, array $params): void
    {
        $this->rows[] = json_encode($data);
    }

    public function exportData(array $configuration, ExportDefinitionInterface $definition, array $params): void
    {
        file_put_contents($params['file'], implode("\n", $this->rows));
        $this->rows = [];
    }
}
```

The provider is a shared service; reset its state in `exportData()` so a long-running worker starts the next export
empty.

## Fetchers

A fetcher returns the objects of an export in pages: `count()` returns the total, `fetch($context, $limit, $offset)`
one page of `Concrete` objects. `$context->getParams()` holds the run params, `$context->getConfiguration()` the
fetcher configuration.

## Loaders

```php
use Instride\Bundle\DataDefinitionsBundle\Context\LoaderContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Loader\LoaderInterface;
use Pimcore\Model\DataObject\Concrete;
use Pimcore\Model\DataObject\Product;

final class SkuLoader implements LoaderInterface
{
    public function load(LoaderContextInterface $context): ?Concrete
    {
        return Product::getBySku($context->getDataRow()['sku'] ?? '', ['limit' => 1, 'unpublished' => true]);
    }
}
```

Return `null` to create a new object.

## Filters

A filter decides per row whether it is imported. It runs after the loader, so the object is available.

```php
use Instride\Bundle\DataDefinitionsBundle\Context\FilterContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Filter\FilterInterface;

final class ActiveOnlyFilter implements FilterInterface
{
    public function filter(FilterContextInterface $context): bool
    {
        return (bool) ($context->getDataRow()['isActive'] ?? false);
    }
}
```

## Runners

An import runner is called for every row: `preRun()` after the filter, `postRun()` after the object was saved.
Optional interfaces add more hooks:

| Interface (namespace `…\Runner`) | Method | Called |
| --- | --- | --- |
| `RunnerInterface` | `preRun($context)`, `postRun($context)` | Before and after each row |
| `ImportStartFinishRunnerInterface` | `startImport($context)`, `finishImport($context)` | Once before the first and after the last row |
| `SetterRunnerInterface` | `shouldSetField($object, $map, $value, $data, $definition, $params)` | Before each field is set; return `false` to skip it |
| `SaveRunnerInterface` | `shouldSaveObject($context)` | Before saving; return `false` to skip saving the object |

```php
use Instride\Bundle\DataDefinitionsBundle\Context\RunnerContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Runner\SaveRunnerInterface;

final class OnlyChangedRunner implements SaveRunnerInterface
{
    public function preRun(RunnerContextInterface $context): void
    {
    }

    public function postRun(RunnerContextInterface $context): void
    {
    }

    public function shouldSaveObject(RunnerContextInterface $context): bool
    {
        return $context->getObject()->isFieldDirty('price') || !$context->getObject()->getId();
    }
}
```

An export runner implements `ExportRunnerInterface`: `exportPreRun($context)` is called before the getters of an
object and its return value is the initial row (return an array, for example `[]`); `exportPostRun($context)` is
called after the row was added.

## Persisters

```php
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Persister\PersisterInterface;
use Pimcore\Model\DataObject\Concrete;

final class VersionNotePersister implements PersisterInterface
{
    public function persist(Concrete $object, ImportDefinitionInterface $definition, array $params): void
    {
        $object->save(['versionNote' => $params['versionNote'] ?? null]);
    }
}
```

## Cleaners

A cleaner receives the definition and the IDs of the objects imported by the current run:

```php
use Instride\Bundle\DataDefinitionsBundle\Cleaner\CleanerInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\DataDefinitionInterface;

final class ArchiveCleaner implements CleanerInterface
{
    public function cleanup(DataDefinitionInterface $definition, array $objectIds): void
    {
        // move all objects of the class that are not in $objectIds to an archive folder
    }
}
```

Extend `Cleaner\AbstractCleaner` and call `getObjectsToClean($definition, $objectIds)` to work with the objects the
previous run imported and this one did not, like the bundled cleaners.

## Import rule conditions and actions

```php
use Instride\Bundle\DataDefinitionsBundle\Rules\Condition\AbstractConditionChecker;
use Instride\Bundle\DataDefinitionsBundle\Rules\Model\ImportRuleInterface;
use Pimcore\Model\DataObject\Concrete;

final class IsNewObjectCondition extends AbstractConditionChecker
{
    public function isImportRuleValid(ImportRuleInterface $subject, Concrete $concrete, array $params, array $configuration): bool
    {
        return !$concrete->getId();
    }
}
```

An action implements `Rules\Action\ImportRuleProcessorInterface::apply($rule, $concrete, $value, $configuration, $params)`
and returns the new value. Both need an explicit tag with `type` and `form-type`; they are not autoconfigured.

```yaml
services:
    App\DataDefinitions\Rule\IsNewObjectCondition:
        tags:
            - { name: data_definitions.import_rule.condition, type: is_new, form-type: Instride\Bundle\DataDefinitionsBundle\Form\Type\NoConfigurationType }
```

## Events

The importer and exporter dispatch these events. Import events are `ImportDefinitionEvent`, export events
`ExportDefinitionEvent` (namespace `…\Event`), both with `getDefinition()` and `getSubject()`.

| Event | Subject | Dispatched |
| --- | --- | --- |
| `data_definitions.import.total` | number of rows | Before the first row, if the data set is countable |
| `data_definitions.import.status` | message | On status changes (object imported, skipped, cleaner, …) |
| `data_definitions.import.object.start` | object | Before the fields of a row are set |
| `data_definitions.import.object.finished` | object | After the object was saved |
| `data_definitions.import.object.skipped` | message | When a row is skipped or filtered |
| `data_definitions.import.progress` | – | After each row |
| `data_definitions.import.failure` | message | When a row fails, and at the end of an import with errors |
| `data_definitions.import.success` | – | At the end of an import without errors |
| `data_definitions.import.finished` | – | After the import |
| `data_definitions.export.total` | number of objects | Before the first object |
| `data_definitions.export.status` | message | On status changes |
| `data_definitions.export.object.start` | object | Before the getters of an object run |
| `data_definitions.export.object.finished` | object | After the row was added |
| `data_definitions.export.progress` | – | After each object |
| `data_definitions.export.failure` | message | When an object fails |
| `data_definitions.export.finished` | – | After the export |

Import events of a sub-import started by the `definition` interpreter get the suffix `.child`
(`data_definitions.import.status.child`). Dispatching `data_definitions.stop` asks a running import or export to stop
after the current row; run-based stopping uses this as well. `data_definitions.run.params_schema` is described in
[Runs](07-runs.md#describing-run-params).

## Studio configuration components

The configuration of a service is edited in Studio by a React component, looked up by type in a registry of the
Data Definitions Studio plugin. Types without a registered component show no configuration panel. Register your
component from your own Studio plugin:

```tsx
import React from 'react'
import { container } from '@pimcore/studio-ui-bundle'
import { Form, Input } from 'antd'

interface InterpreterConfigProps {
  type: string
  config: Record<string, any>
  onChange: (config: Record<string, any>) => void
}

const SlugInterpreterConfig: React.FC<InterpreterConfigProps> = ({ config, onChange }) => (
  <Form.Item label="Separator">
    <Input
      value={config.separator ?? ''}
      onChange={e => onChange({ ...config, separator: e.target.value })}
    />
  </Form.Item>
)

// in your plugin's onStartup()
container
  .get<{ register: (type: string, component: React.ComponentType<any>) => void }>('DataDefinitions/Registry/InterpreterConfig')
  .register('slug', SlugInterpreterConfig)
```

| Registry service ID | Components for | Props besides `type`, `config`, `onChange` |
| --- | --- | --- |
| `DataDefinitions/Registry/ProviderConfig` | Import providers | – |
| `DataDefinitions/Registry/ExportProviderConfig` | Export providers | – |
| `DataDefinitions/Registry/InterpreterConfig` | Interpreters | `definitionConfig`, `toColumnConfig` |
| `DataDefinitions/Registry/SetterConfig` | Setters | `definitionConfig`, `toColumnConfig` |
| `DataDefinitions/Registry/GetterConfig` | Getters | `definitionConfig`, `fromColumnConfig` |
| `DataDefinitions/Registry/FetcherConfig` | Fetchers | – |
| `DataDefinitions/Registry/RuleConditionConfig` | Import rule conditions | – |
| `DataDefinitions/Registry/RuleActionConfig` | Import rule actions | – |

The registries are bound in the `onInit` of the Data Definitions plugin. The built-in components are registered in
`src/Resources/assets/pimcore-studio/src/modules/registry-module.ts` and are good starting points.
