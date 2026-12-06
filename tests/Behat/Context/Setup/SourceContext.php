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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Context\Setup;

use Behat\Behat\Context\Context;
use Behat\Gherkin\Node\PyStringNode;
use Behat\Gherkin\Node\TableNode;
use Behat\Hook\AfterScenario;
use Behat\Step\Given;
use Doctrine\DBAL\Connection;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\Placeholders;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\WorkingDirectory;
use OpenSpout\Common\Entity\Row;
use OpenSpout\Writer\XLSX\Writer;
use Pimcore\Model\Asset;

/**
 * Sources an import reads from: files in the working directory, spreadsheets, database tables and assets.
 */
final class SourceContext implements Context
{
    /** @var string[] */
    private array $tables = [];

    public function __construct(
        private WorkingDirectory $workingDirectory,
        private Placeholders $placeholders,
        private Connection $connection,
        private string $fixturesDirectory,
    ) {
    }

    #[Given('/^there is a file "([^"]+)" with the content:$/')]
    public function thereIsAFileWithTheContent(string $name, PyStringNode $content): void
    {
        $this->workingDirectory->write($name, (string) $this->placeholders->resolve($content->getRaw()));
    }

    #[Given('/^there is a spreadsheet "([^"]+)" with the rows:$/')]
    public function thereIsASpreadsheetWithTheRows(string $name, TableNode $rows): void
    {
        $path = $this->workingDirectory->write($name, '');

        $writer = new Writer();
        $writer->openToFile($path);

        foreach ($rows->getRows() as $row) {
            $writer->addRow(Row::fromValues(array_map(fn (string $value): mixed => $this->placeholders->resolve($value), $row)));
        }

        $writer->close();
    }

    /**
     * A table of the test database with a TEXT column per column of the given rows, dropped after the scenario.
     */
    #[Given('/^there is a database table "(behat_[a-z_]+)" with the rows:$/')]
    public function thereIsADatabaseTableWithTheRows(string $table, TableNode $rows): void
    {
        $columns = $rows->getRow(0);

        $this->connection->executeStatement(sprintf('DROP TABLE IF EXISTS `%s`', $table));
        $this->connection->executeStatement(sprintf(
            'CREATE TABLE `%s` (%s) DEFAULT CHARSET=utf8mb4',
            $table,
            implode(', ', array_map(static fn (string $column): string => sprintf('`%s` TEXT NULL', $column), $columns)),
        ));
        $this->tables[] = $table;

        foreach ($rows->getHash() as $row) {
            $this->connection->insert($table, array_combine(
                array_map(static fn (string $column): string => sprintf('`%s`', $column), array_keys($row)),
                array_values($row),
            ));
        }
    }

    #[Given('/^there is an asset "([^"]+)" with the content:$/')]
    public function thereIsAnAssetWithTheContent(string $path, PyStringNode $content): void
    {
        $this->createAsset($path, ['data' => (string) $this->placeholders->resolve($content->getRaw())]);
    }

    #[Given('/^there is an image asset "([^"]+)"$/')]
    public function thereIsAnImageAsset(string $path): void
    {
        $this->createAsset($path, ['sourcePath' => $this->fixturesDirectory . '/asset1.jpg']);
    }

    #[AfterScenario]
    public function dropTables(): void
    {
        foreach ($this->tables as $table) {
            $this->connection->executeStatement(sprintf('DROP TABLE IF EXISTS `%s`', $table));
        }

        $this->tables = [];
    }

    private function createAsset(string $path, array $data): void
    {
        $parent = Asset\Service::createFolderByPath(dirname($path));

        Asset::create((int) $parent->getId(), ['filename' => basename($path)] + $data);
    }
}
