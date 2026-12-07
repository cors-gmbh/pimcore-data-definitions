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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Context\Domain;

use Behat\Behat\Context\Context;
use Behat\Gherkin\Node\PyStringNode;
use Behat\Gherkin\Node\TableNode;
use Behat\Step\Then;
use Behat\Step\When;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\Placeholders;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\WorkingDirectory;
use Instride\Bundle\DataDefinitionsBundle\Exporter\ExporterInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ExportDefinitionInterface;
use OpenSpout\Reader\XLSX\Reader;
use Webmozart\Assert\Assert;

/**
 * Runs exports in the Behat process (the way the CLI command does) and reads the files they write.
 */
final class ExportContext implements Context
{
    private ?\Throwable $failure = null;

    public function __construct(
        private ExporterInterface $exporter,
        private WorkingDirectory $workingDirectory,
        private Placeholders $placeholders,
    ) {
    }

    #[When('/^I export (the export definition|export definition "[^"]+") into the file "([^"]+)"$/')]
    public function iExportIntoTheFile(ExportDefinitionInterface $definition, string $file): void
    {
        $this->exporter->doExport($definition, ['file' => $this->workingDirectory->getFilePath($file)]);
    }

    #[When('/^I export (the export definition|export definition "[^"]+") into the file "([^"]+)" with the params:$/')]
    public function iExportIntoTheFileWithTheParams(ExportDefinitionInterface $definition, string $file, TableNode $params): void
    {
        $values = ['file' => $this->workingDirectory->getFilePath($file)];

        foreach ($params->getHash() as $row) {
            $value = $this->placeholders->resolve($row['value']);
            $values[$row['key']] = is_string($value) && in_array($value[0] ?? '', ['[', '{'], true) ? json_decode($value, true, 512, \JSON_THROW_ON_ERROR) : $value;
        }

        $this->exporter->doExport($definition, $values);
    }

    #[When('/^I try to export (the export definition|export definition "[^"]+") into the file "([^"]+)"$/')]
    public function iTryToExportIntoTheFile(ExportDefinitionInterface $definition, string $file): void
    {
        try {
            $this->iExportIntoTheFile($definition, $file);
        } catch (\Throwable $exception) {
            $this->failure = $exception;
        }
    }

    #[Then('/^the export should have failed with "([^"]+)"$/')]
    public function theExportShouldHaveFailedWith(string $message): void
    {
        Assert::notNull($this->failure, 'The export did not fail.');

        $messages = [];

        for ($exception = $this->failure; null !== $exception; $exception = $exception->getPrevious()) {
            $messages[] = $exception->getMessage();
        }

        Assert::contains(implode(' / ', $messages), $message);
    }

    #[Then('/^the "([^"]+)" of the exported objects in "([^"]+)" should be "([^"]*)"$/')]
    public function theColumnOfTheExportedObjectsShouldBe(string $column, string $file, string $expected): void
    {
        $rows = $this->rows($file);
        $headers = array_shift($rows) ?? [];
        $index = array_search($column, $headers, true);

        Assert::notFalse($index, sprintf('The export "%s" has no column "%s".', $file, $column));
        Assert::same(
            implode(', ', array_map(static fn (array $row): string => $row[$index], $rows)),
            $expected,
        );
    }

    #[Then('/^the file "([^"]+)" should contain:$/')]
    public function theFileShouldContain(string $file, PyStringNode $expected): void
    {
        Assert::same(
            $this->lines($this->workingDirectory->read($file)),
            $this->lines((string) $this->placeholders->resolve($expected->getRaw())),
        );
    }

    #[Then('/^the file "([^"]+)" should contain the JSON:$/')]
    public function theFileShouldContainTheJson(string $file, PyStringNode $expected): void
    {
        Assert::same(
            json_decode($this->workingDirectory->read($file), true, 512, \JSON_THROW_ON_ERROR),
            json_decode((string) $this->placeholders->resolve($expected->getRaw()), true, 512, \JSON_THROW_ON_ERROR),
        );
    }

    #[Then('/^the file "([^"]+)" should contain the XML:$/')]
    public function theFileShouldContainTheXml(string $file, PyStringNode $expected): void
    {
        Assert::same(
            $this->canonicalXml($this->workingDirectory->read($file)),
            $this->canonicalXml((string) $this->placeholders->resolve($expected->getRaw())),
        );
    }

    #[Then('/^the spreadsheet "([^"]+)" should contain:$/')]
    public function theSpreadsheetShouldContain(string $file, TableNode $expected): void
    {
        $this->workingDirectory->read($file);

        $rows = $this->spreadsheetRows($this->workingDirectory->getFilePath($file));

        Assert::same($rows, $expected->getRows());
    }

    /**
     * Compares the rows of an export in any format (by the extension of the file: csv with a comma, json, xml or
     * xlsx); the first row of the table are the column names.
     */
    #[Then('/^the exported rows of "([^"]+)" should be:$/')]
    public function theExportedRowsShouldBe(string $file, TableNode $expected): void
    {
        $rows = $this->rows($file);

        Assert::same($rows, $this->placeholders->resolve($expected->getRows()));
    }

    #[Then('/^the file "([^"]+)" should not have been written$/')]
    public function theFileShouldNotHaveBeenWritten(string $file): void
    {
        Assert::false($this->workingDirectory->has($file), sprintf('The file "%s" was written.', $file));
    }

    private function rows(string $file): array
    {
        $content = $this->workingDirectory->read($file);
        $path = $this->workingDirectory->getFilePath($file);

        $rows = match (pathinfo($file, \PATHINFO_EXTENSION)) {
            'csv' => array_map(
                static fn (string $line): array => str_getcsv($line, ',', '"', '\\'),
                $this->lines($content),
            ),
            'json' => $this->table(json_decode($content, true, 512, \JSON_THROW_ON_ERROR)),
            'xml' => $this->table($this->xmlObjects($content)),
            'xlsx' => $this->spreadsheetRows($path),
            default => throw new \InvalidArgumentException(sprintf('No reader for the file "%s".', $file)),
        };

        return $rows;
    }

    private function spreadsheetRows(string $path): array
    {
        $reader = new Reader();
        $reader->open($path);
        $rows = [];

        foreach ($reader->getSheetIterator() as $sheet) {
            foreach ($sheet->getRowIterator() as $row) {
                $rows[] = array_map(static fn (mixed $value): string => (string) $value, $row->toArray());
            }

            break;
        }

        $reader->close();

        return $rows;
    }

    /**
     * @param list<array<string, mixed>> $objects
     */
    private function table(array $objects): array
    {
        if ([] === $objects) {
            return [];
        }

        $rows = [array_map('strval', array_keys($objects[0]))];

        foreach ($objects as $object) {
            $rows[] = array_map(
                static fn (mixed $value): string => is_array($value) ? json_encode($value, \JSON_THROW_ON_ERROR) : (null === $value ? '' : (string) $value),
                array_values($object),
            );
        }

        return $rows;
    }

    /**
     * @return list<array<string, string>>
     */
    private function xmlObjects(string $content): array
    {
        $document = new \SimpleXMLElement($content, \LIBXML_NOCDATA);
        $objects = [];

        foreach ($document->object as $object) {
            $values = [];

            foreach ($object->property as $property) {
                $values[(string) $property['name']] = (string) $property;
            }

            $objects[] = $values;
        }

        return $objects;
    }

    private function lines(string $content): array
    {
        return explode("\n", rtrim(str_replace("\r\n", "\n", $content), "\n"));
    }

    private function canonicalXml(string $xml): string
    {
        $document = new \DOMDocument();
        $document->preserveWhiteSpace = false;
        $document->loadXML(trim($xml), \LIBXML_NOCDATA);
        $document->formatOutput = true;

        return (string) $document->saveXML();
    }
}
