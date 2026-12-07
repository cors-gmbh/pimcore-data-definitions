<?php

declare(strict_types=1);

/*
 * This source file is available under two different licenses:
 *  - Data Definitions Commercial License (DDCL)
 * Full copyright and license information is available in
 * LICENSE.md which is distributed with this source code.
 *
 * @copyright  Copyright (c) CORS GmbH (https://www.cors.gmbh)
 * @license    DDCL
 */

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Context\Hook;

use Behat\Behat\Context\Context;
use Behat\Hook\BeforeScenario;
use Doctrine\DBAL\Connection;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\WorkingDirectory;
use Instride\Bundle\DataDefinitionsBundle\Model\ExportDefinition;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinition;

/**
 * Every scenario starts without import and export definitions, without runs, logs of earlier imports and files.
 * Objects, assets and the Behat classes are purged by the kit's hooks.
 */
final class DataDefinitionsContext implements Context
{
    public function __construct(
        private Connection $connection,
        private WorkingDirectory $workingDirectory,
    ) {
    }

    #[BeforeScenario]
    public function purgeDefinitions(): void
    {
        foreach ((new ImportDefinition\Listing())->getObjects() as $definition) {
            if ($definition instanceof ImportDefinition) {
                $definition->delete();
            }
        }

        foreach ((new ExportDefinition\Listing())->getObjects() as $definition) {
            if ($definition instanceof ExportDefinition) {
                $definition->delete();
            }
        }
    }

    #[BeforeScenario]
    public function purgeTables(): void
    {
        $this->connection->executeStatement('SET FOREIGN_KEY_CHECKS = 0');

        foreach (['data_definitions_import_log', 'data_definitions_run_log', 'data_definitions_run'] as $table) {
            $this->connection->executeStatement(sprintf('TRUNCATE TABLE %s', $table));
        }

        $this->connection->executeStatement('SET FOREIGN_KEY_CHECKS = 1');
    }

    #[BeforeScenario]
    public function clearWorkingDirectory(): void
    {
        $this->workingDirectory->clear();
    }
}
