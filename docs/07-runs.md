# Runs

Every execution of an import or export definition is recorded as a run, with status, params, counters and its own
log.

## What a run records

| Field | Content |
| --- | --- |
| Status | `queued`, `running`, `stopping`, `finished`, `finished_with_errors`, `failed`, `cancelled` |
| Trigger | `gui` (Studio), `cli` (console), `api` (code), `rerun` |
| User | The Pimcore user who started it |
| Params | Stored exactly as given (any JSON structure) and passed unchanged to the import or export |
| Progress | `total` and `processed` rows |
| Counters | Created, updated, skipped and errors (shown as *Exported* for exports) |
| Log | The log records of the run, see [Logging](#logging) |

Runs are stored in the tables `data_definitions_run` and `data_definitions_run_log`. Inside the services of a
definition the run ID is available as `$params['runId']`.

A run ends as `finished_with_errors` when rows failed or errors were logged, and as `failed` when the import or export
threw an exception.

## Studio

- **Run import** / **Run export** in the footer of a definition opens the start dialog. It shows a form field for
  every param the services of the definition describe (see [Describing run params](#describing-run-params)) and a
  JSON editor for the complete params object, so params without a form field can always be passed. Uploaded files
  are stored as assets in the upload folder (`runs.upload_folder`) and passed as `asset` param.
- The **Runs** tab of a definition shows its history with live progress, the params of every run and the log
  (filter by level, full-text search, context and exception per record). Runs can be stopped, run again, or run again
  with changed params.
- *Automation & Integration → Data Definitions → Runs* lists the runs of all definitions.

Runs started from Studio are executed by a worker by default:

```bash
bin/console messenger:consume data_definitions_run
```

The transport never retries: a failed run stays `failed` and can be run again. With *Run in the background (worker)*
switched off, the run is executed within the request; use this only for small runs, long runs can hit request
timeouts.

Live progress uses the Mercure hub of Pimcore Studio when it is configured.

## Logging

Every record of the Monolog channels `import_definition` and `export_definition` written while a run executes is
stored with the run: the records of the importer and exporter, of your services logging to these channels, and of
every filter, runner, interpreter, setter, persister and cleaner of an import that implements `LoggerAwareInterface`
(the importer hands them its logger). The records still reach the regular Monolog handlers. Failed rows are logged with their row index and the exception.

The minimum level and the maximum number of records per run are configured with `runs.log_level` and
`runs.max_log_entries`, see [Configuration](02-configuration.md).

## Stopping

Stopping a queued run cancels it. Stopping a running run sets it to `stopping`; it finishes the current row and ends
as `cancelled`. The cleaner of a stopped import does not run.

## Describing run params

Any service of a definition (provider, fetcher, loader, filter, runner, cleaner, persister, interpreter, setter,
getter) can describe the params it reads by implementing `ParamsSchemaProviderInterface`. The start dialog renders a
form field for each:

```php
use Instride\Bundle\DataDefinitionsBundle\Model\DataDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Run\ParamsSchema\ParamField;
use Instride\Bundle\DataDefinitionsBundle\Run\ParamsSchema\ParamsSchemaProviderInterface;
use Instride\Bundle\DataDefinitionsBundle\Runner\RunnerInterface;

final class ChannelRunner implements RunnerInterface, ParamsSchemaProviderInterface
{
    public function getParamsSchema(DataDefinitionInterface $definition): array
    {
        return [
            new ParamField('channel', 'select', 'Channel', required: true, options: ['b2b' => 'B2B', 'b2c' => 'B2C']),
            new ParamField('since', 'date', 'Changed since'),
            new ParamField('mapping', 'json', 'Extra mapping', description: 'Any JSON structure'),
        ];
    }

    // preRun() and postRun() …
}
```

`ParamField` takes `name`, `type`, `label`, `required`, `default`, `description`, `options` and `group`. Field types:
`text`, `textarea`, `number`, `boolean`, `select`, `multiselect`, `date`, `asset` (path and upload), `object` (ID),
`json` (any structure).

Projects can add, replace or remove fields per definition with the `data_definitions.run.params_schema` event:

```php
use Instride\Bundle\DataDefinitionsBundle\Run\ParamsSchema\ParamsSchemaEvent;
use Symfony\Component\EventDispatcher\Attribute\AsEventListener;

#[AsEventListener(event: 'data_definitions.run.params_schema')]
final class ParamsSchemaListener
{
    public function __invoke(ParamsSchemaEvent $event): void
    {
        if ($event->getDefinition()->getName() === 'products') {
            $event->addField(['name' => 'supplier', 'type' => 'text', 'required' => true]);
        }
    }
}
```

`ParamsSchemaEvent` also offers `getType()` (`import` or `export`), `getFields()` and `removeField($name)`.

## Starting runs from code

Use the public `RunManager` service:

```php
use Instride\Bundle\DataDefinitionsBundle\Entity\Run;
use Instride\Bundle\DataDefinitionsBundle\Run\RunManager;
use Instride\Bundle\DataDefinitionsBundle\Run\RunTrigger;

$definition = $runManager->getDefinition(Run::TYPE_IMPORT, 'products');   // ID or name

// queued for the data_definitions_run worker
$run = $runManager->start(Run::TYPE_IMPORT, $definition, ['asset' => '/imports/products.csv'], RunTrigger::API, $userId);

// executed in this process
$run = $runManager->start(Run::TYPE_IMPORT, $definition, $params, RunTrigger::API, $userId, async: false);
```

`RunManager` also offers `rerun($run)` and `requestStop($run)`.
