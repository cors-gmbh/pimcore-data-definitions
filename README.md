[![CORS - One system. Down to the Core.](https://raw.githubusercontent.com/cors-gmbh/.github/refs/heads/main/cors-banner.jpg)](https://cors.gmbh)

# cors/data-definitions

Data Definitions imports data into Pimcore data objects and exports data objects to files. You configure a definition
once in Pimcore Studio (source, target class, field mapping) and run it as often as you like, from Studio, the console
or a messenger worker. Every part of the pipeline is a tagged service you can replace or extend.

## Features

- Import from CSV, Excel (XLSX), JSON, XML, the Pimcore database, an external database or raw data passed in by code
- Export to CSV, Excel (XLSX), JSON or XML, with an optional XSLT transformation
- Field mapping with 24 interpreters, plus 4 for CoreShop (asset download, relations, expressions, Twig, import rules, prices, …)
- Setters and getters for localized fields, object bricks, field collections, classification stores and CoreShop store values
- Loader, filter, runner, cleaner and persister services to control how objects are found, skipped, saved and cleaned up
- Run history in Studio with live progress, a log per run, stop, re-run and file upload
- Console commands for running, listing and importing definitions

## Requirements

- PHP 8.3 or higher
- Pimcore 2026.2 or higher with Pimcore Studio (`pimcore/studio-backend-bundle` and `pimcore/studio-ui-bundle` 2026.2 or higher)
- CoreShop resource, rule and Pimcore bundles 2026 (installed with the package)
- A messenger worker to run definitions started from Studio
- Optional: CoreShop for the CoreShop interpreters, setters and getters; `xsltproc` for XSLT in XML exports

## Installation

```bash
composer require cors/data-definitions
```

Register the bundle in `config/bundles.php`:

```php
return [
    // ...
    Instride\Bundle\DataDefinitionsBundle\DataDefinitionsBundle::class => ['all' => true],
];
```

Install it and publish the Studio assets:

```bash
bin/console pimcore:bundle:install DataDefinitionsBundle
bin/console assets:install
```

Start a worker for runs started from Studio:

```bash
bin/console messenger:consume data_definitions_run
```

Then open *Automation & Integration → Data Definitions* in Studio. See [Getting started](docs/01-getting-started.md)
for permissions, workers and updating an existing installation.

## Documentation

- [Getting started](docs/01-getting-started.md) – concepts, Studio, permissions, workers, updating
- [Configuration](docs/02-configuration.md) – `data_definitions` configuration reference and definition storage
- [Import definitions](docs/03-import/01-import-definitions.md) – settings, object key and path, mapping, what happens per row
- [Import providers](docs/03-import/02-providers.md) – the data sources and their params
- [Setters](docs/03-import/03-setters.md) – writing values into localized fields, bricks, field collections, …
- [Loaders, cleaners and persisters](docs/03-import/04-loaders-cleaners-persisters.md) – finding, saving and cleaning up objects
- [Export definitions](docs/04-export-definitions.md) – fetcher, export providers and getters
- [Interpreters](docs/05-interpreters.md) – every bundled interpreter and import rules
- [Commands](docs/06-commands.md) – console commands and their options
- [Runs](docs/07-runs.md) – run history, logs, params and starting runs from code
- [Extending](docs/08-extending.md) – custom providers, interpreters, setters, runners and the other extension points

## Development

The repository doubles as a runnable Pimcore application on **Pimcore 2026 with Studio** (the
CORS bundle template: `Kernel.php`, `bin/console`, `config/`, `dev/`, `docker-compose.yaml`
including the shared `dev-compose` stack). The bundle itself is `src`;
`.gitattributes` keeps the harness files out of the distributed composer package.

```bash
docker compose up -d
docker compose exec -T php composer install
docker compose exec -T php vendor/bin/pimcore-install \
    --install-profile='App\InstallProfile\StudioInstallProfile' \
    --admin-username=admin --admin-password=admin --no-interaction
docker compose exec -T php bin/console pimcore:bundle:install DataDefinitionsBundle
docker compose exec -T php bin/console assets:install --symlink --relative public
```

Studio is then served at `https://cors-pimcore-data-definitions.dev.localhost/pimcore-studio/`.

The install profile (`dev/InstallProfile/StudioInstallProfile.php`) declares the bundles and
infrastructure the harness needs (Studio backend/UI, generic data index + OpenSearch, Mercure,
Doctrine messenger transport). Connection defaults point at the dev-compose services and live
in `.env`; the Pimcore bundles are registered in `config/bundles.php`, the bundle under
development in `Kernel.php`.

Pimcore 2026 refuses to boot without a registered instance: the instance identifier
(`cors-pimcore-data-definitions`) is committed in `.env`, and `PIMCORE_ENCRYPTION_SECRET` plus
`PIMCORE_PRODUCT_KEY` go into your uncommitted `.env.local`. Register the identifier at
[license.pimcore.com](https://license.pimcore.com) to obtain them; CI reads the same three
values from the repository secrets `PIMCORE_ENCRYPTION_SECRET`, `PIMCORE_INSTANCE_IDENTIFIER`
and `PIMCORE_PRODUCT_KEY` (`.github/workflows/static.yaml` writes them to `.env.local` through the
shared `php-test` workflow; the Behat workflows hand them to the reusable workflow of
`coreshop/workflow-collection`).

Static checks run the same way as in CI (`ecs.php`, `phpstan.neon` and `psalm.xml` import the
public `coreshop/test-setup` rule set, because the shared `cors/dev` package is not available to a
public repository):

```bash
vendor/bin/ecs check
vendor/bin/phpstan analyse
vendor/bin/psalm
```

The Behat suites (`features/`) run on CoreShop's testing kit against the same application in the `test`
environment, see [Running the Tests](./docs/running-the-tests.md):

```bash
vendor/bin/coreshop-testkit run features/domain
```

### Studio frontend build

```bash
npm ci
npm run build
```

The build is shipped as an archive in `src/Resources/build-dist/` and is
committed by the `Studio Frontend Build` workflow on pushes to a version branch.

## License

Copyright © CORS GmbH. Licensed under the CORS License, see [LICENSE.md](LICENSE.md).
