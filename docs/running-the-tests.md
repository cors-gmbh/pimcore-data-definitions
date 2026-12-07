# Running the Tests

The bundle is tested with Behat on top of CoreShop's testing kit (`coreshop/core-shop`'s TestBundle, see CoreShop's
"Testing Kit" docs). Two profiles exist:

| Profile     | Features             | Needs                              |
|-------------|----------------------|------------------------------------|
| `default`   | `features/domain`    | MySQL, OpenSearch                  |
| `ui_studio` | `features/ui/studio` | plus a web server and chromedriver |

The bundle has no storefront, so there is no `ui` profile.

| Suite                                     | Feature                                                  | What it covers                                                                                                     |
|-------------------------------------------|----------------------------------------------------------|--------------------------------------------------------------------------------------------------------------------|
| `domain_data_definitions_import`          | `features/domain/import/import.feature`                  | Creating and updating objects, primary keys, skip/rename/relocate, keys and folders, offset/limit, error handling |
| `domain_data_definitions_provider`        | `features/domain/provider/provider.feature`              | Every import provider: the columns it offers and the rows it reads (files, assets, storages, SQL)                 |
| `domain_data_definitions_interpreter`     | `features/domain/interpreter/*.feature`                  | Every interpreter with an example, plus the edge cases of the ones with logic of their own                        |
| `domain_data_definitions_setter`          | `features/domain/setter/setter.feature`                  | Every setter: localized fields, bricks, field-collections, classification stores, relations, CoreShop prices      |
| `domain_data_definitions_import_rule`     | `features/domain/import_rule/import_rule.feature`        | Conditions and actions of the `import_rule` interpreter                                                           |
| `domain_data_definitions_cleaner`         | `features/domain/cleaner/cleaner.feature`                | Every cleaner and what it does to the objects an import no longer delivers                                        |
| `domain_data_definitions_filter`          | `features/domain/filter/simple_filter.feature`           | Filters that skip rows                                                                                            |
| `domain_data_definitions_export`          | `features/domain/export/export.feature`                  | Every getter and export provider, the params of the objects fetcher, XSLT, error handling                         |
| `domain_data_definitions_run`             | `features/domain/run/run.feature`                        | Runs: status, counters, log, cancelling, running again                                                            |
| `ui_studio_data_definitions_navigation`   | `features/ui/studio/navigation/navigation.feature`       | The main navigation and the three widgets of the bundle                                                           |
| `ui_studio_data_definitions_api`          | `features/ui/studio/api/api.feature`                     | The Studio API of definitions and runs, for administrators, users with the permissions and users without          |

The widgets of the bundle carry no test ids, so the Studio features open them and check that they load without errors;
what the widgets send is covered through the Studio API.

Every interpreter, setter, getter, provider, cleaner and import rule type needs an example: the features list them in
`Examples` tables with the columns `kind` and `type`, and a scenario per feature fails when a type of the bundle has
none (`tests/Behat/Resources/config/testkit.yml`). A new type therefore fails the suite until it gets an example.

Bundle-specific steps live in `tests/Behat` (namespace `Instride\Bundle\DataDefinitionsBundle\Behat`), suites in
`tests/Behat/Resources/config/suites`. Everything else (contexts, profiles, lanes) comes from the kit. The test app
itself is configured in `config/packages/test/data_definitions.yaml` (`config/packages/test/config.yaml` is synced from
the CORS bundle template and stays as it is): the messenger transports of imports and runs are `sync://`, and the HTTP
client of the `asset_url` interpreters answers from `tests/Behat/Service/HttpClientMock.php`, so no scenario needs
network access.

## Prerequisites

- `composer install` (pulls `coreshop/core-shop` in as a dev dependency, which ships the kit and its contexts).
- MySQL on `127.0.0.1:33306` (root/root) and OpenSearch on `http://127.0.0.1:19200`: the kit's defaults, the same
  servers CoreShop's own Behat setup uses. The bundle gets its own database `data_definitions_behat` and index prefix
  `data_definitions_behat_` (see `.testkit.env`), so it does not collide with CoreShop or other bundles on the same
  servers.
- The Pimcore license variables in `.env.local` (see the README).
- Chrome plus a matching chromedriver for the `ui_studio` profile: `vendor/bin/bdi detect drivers` downloads it to
  `./drivers`.
- `xsltproc` for the XSLT scenario of the xml export provider.

## Install

From the bundle root (`K` is only a shorthand):

```bash
K=vendor/bin/coreshop-testkit
docker exec coreshop-studio-behat-db mysql -uroot -proot -e "CREATE DATABASE data_definitions_behat CHARSET=utf8mb4"
$K shell bin/console assets:install --symlink
rm -rf var/cache
cp .env.local var/.env.local.bak                  # pimcore-install appends to it, see below
$K shell vendor/bin/pimcore-install --no-interaction --skip-validation \
    --install-profile 'CoreShop\Bundle\TestBundle\InstallProfile\CoreShopTestInstallProfile'
cp var/.env.local.bak .env.local
$K shell bin/console pimcore:deployment:classes-rebuild --force --create-classes
$K shell bin/console generic-data-index:update:index -r
$K shell bin/console pimcore:bundle:install DataDefinitionsBundle --no-interaction
$K shell bin/console generic-data-index:update:index -r
vendor/bin/bdi detect drivers
```

`$K shell` runs a command with the kit's environment (`APP_ENV=test`, database DSN, index prefix, ...).
`pimcore-install` appends `DATABASE_URL` and friends of the test database to `.env.local`, which would point the dev
stack at it, hence the copy.

## Run

```bash
$K run features/domain               # domain profile, no web server needed
$K server start                      # web server for the Studio profile (lane 1: http://localhost:9080)
$K run features/ui/studio            # ui_studio profile
$K all 1 everything                  # every profile, one lane
$K server stop
```

The kit picks the profile from the path; do not pass `-p` to `run` (set `TESTKIT_PROFILE=<profile>` instead). Further
arguments go to Behat, e.g. `$K run features/domain/export --name="XSLT"`.

Scenarios tagged `@wip` describe what the bundle should do but currently does not (each has a comment starting with
"Suspected bug"); the profiles exclude them. Run them with

```bash
$K shell vendor/bin/behat --config behat.yml.dist -p default --tags='@wip' features/domain
```

CI runs the plain Behat invocation, which works locally as well:

```bash
$K shell vendor/bin/behat --strict --no-interaction -f progress --config behat.yml.dist -p default
```

## Local overrides

The committed settings use the kit's default ports (web server 9080, chromedriver 9515). If they are taken on your
machine, keep the overrides in two git-ignored files instead of changing committed ones:

`.testkit.local.env`:

```bash
. "$TESTKIT_PROJECT_DIR/.testkit.env"
TESTKIT_HTTP_PORT_BASE=9459                 # lane 1 = :9460
TESTKIT_CHROMEDRIVER_PORT=9960
TESTKIT_CHROMEDRIVER_PORT_BASE=9960
TESTKIT_BEHAT_CONFIG_BASE=behat.local.yml
```

`behat.local.yml`:

```yaml
imports:
    - behat.yml.dist

ui_studio:
    extensions:
        Behat\MinkExtension:
            base_url: 'http://localhost:9460'
            sessions:
                panther:
                    panther:
                        manager_options:
                            port: 9960
```

Then select them with an absolute path before calling the kit: `export TESTKIT_CONFIG=$PWD/.testkit.local.env`.

## CI

`.github/workflows/behat_domain.yml` and `.github/workflows/behat_ui_studio.yml` call `behat.yaml` of
`cors-gmbh/shared-workflows` with the `default` and the `ui_studio` profile: a mirror of the Behat workflow of
`coreshop/workflow-collection` that takes the Pimcore registration (`PIMCORE_ENCRYPTION_SECRET`,
`PIMCORE_PRODUCT_KEY`, ...) as the explicit secret `env_local`, since `secrets: inherit` does not reach a workflow of
another organization.
