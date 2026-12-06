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
use Behat\Gherkin\Node\TableNode;
use Behat\Step\Given;
use Behat\Step\Then;
use Behat\Step\When;
use CoreShop\Bundle\TestBundle\Service\SharedStorageInterface;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\Placeholders;
use Instride\Bundle\DataDefinitionsBundle\Entity\Run;
use Instride\Bundle\DataDefinitionsBundle\Model\DataDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Run\RunManager;
use Instride\Bundle\DataDefinitionsBundle\Run\RunRepository;
use Instride\Bundle\DataDefinitionsBundle\Run\RunTrigger;
use Pimcore\Cache\RuntimeCache;
use Webmozart\Assert\Assert;

/**
 * Runs: imports and exports started through the run manager and its message (executed right away, the transports are
 * synchronous in the test app), with their counters, status and log.
 */
final class RunContext implements Context
{
    public function __construct(
        private SharedStorageInterface $sharedStorage,
        private RunManager $runManager,
        private RunRepository $runRepository,
        private Placeholders $placeholders,
    ) {
    }

    #[When('/^I start a run of (the import definition|import definition "[^"]+") with the file "([^"]+)"$/')]
    #[When('/^I start a run of (the export definition|export definition "[^"]+") into the file "([^"]+)"$/')]
    public function iStartARunWithTheFile(DataDefinitionInterface $definition, string $file): void
    {
        $this->start($definition, ['file' => $this->placeholders->resolve(sprintf('%%file(%s)%%', $file))]);
    }

    #[When('/^I start a run of (the import definition|import definition "[^"]+"|the export definition|export definition "[^"]+") with the params:$/')]
    public function iStartARunWithTheParams(DataDefinitionInterface $definition, TableNode $params): void
    {
        $values = [];

        foreach ($params->getHash() as $row) {
            $value = $this->placeholders->resolve($row['value']);
            $values[$row['key']] = match (true) {
                'file' === $row['key'] => $this->placeholders->resolve(sprintf('%%file(%s)%%', $value)),
                is_string($value) && in_array($value[0] ?? '', ['[', '{'], true) => json_decode($value, true, 512, \JSON_THROW_ON_ERROR),
                default => $value,
            };
        }

        $this->start($definition, $values);
    }

    #[Given('/^there is a queued run of (the import definition|import definition "[^"]+"|the export definition|export definition "[^"]+")$/')]
    public function thereIsAQueuedRun(DataDefinitionInterface $definition): void
    {
        $this->sharedStorage->set('run', $this->runManager->create($this->type($definition), $definition, [], RunTrigger::CLI));
    }

    #[When('/^I stop the run$/')]
    public function iStopTheRun(): void
    {
        $this->runManager->requestStop($this->run());
    }

    #[When('/^I run the run again$/')]
    public function iRunTheRunAgain(): void
    {
        $this->sharedStorage->set('run', $this->runManager->rerun($this->run(), RunTrigger::RERUN, null, false));
        RuntimeCache::clear();
    }

    #[When('/^I execute the queued run$/')]
    public function iExecuteTheQueuedRun(): void
    {
        $this->runManager->execute((int) $this->run()->getId());
        RuntimeCache::clear();
    }

    #[Then('/^the run should be "([^"]+)"$/')]
    public function theRunShouldBe(string $status): void
    {
        $run = $this->run();

        Assert::same($run->getStatus(), $status, sprintf('The run is "%%s" (%s), expected "%%s".', $run->getMessage()));
    }

    #[Then('/^the run should have the message "([^"]*)"$/')]
    public function theRunShouldHaveTheMessage(string $message): void
    {
        Assert::contains((string) $this->run()->getMessage(), $message);
    }

    #[Then('/^the run should have counted:$/')]
    public function theRunShouldHaveCounted(TableNode $counters): void
    {
        $run = $this->run();
        $actual = [
            'total' => $run->getTotal(),
            'processed' => $run->getProcessed(),
            'created' => $run->getCreatedCount(),
            'updated' => $run->getUpdatedCount(),
            'skipped' => $run->getSkippedCount(),
            'errors' => $run->getErrorCount(),
        ];

        foreach ($counters->getRowsHash() as $counter => $value) {
            Assert::keyExists($actual, $counter);
            Assert::same((string) $actual[$counter], (string) $value, sprintf('The run counted %%s %s, expected %%s.', $counter));
        }
    }

    #[Then('/^the run should have logged "([^"]+)" (?:at|as) "(debug|info|notice|warning|error|critical)"$/')]
    public function theRunShouldHaveLogged(string $message, string $level): void
    {
        $logs = $this->runRepository->findLogs((int) $this->run()->getId(), [$level], $message);

        Assert::greaterThan($logs['total'], 0, sprintf('The run logged no %s containing "%s".', $level, $message));
    }

    #[Then('/^there should be (\d+) runs? of (the import definition|import definition "[^"]+"|the export definition|export definition "[^"]+")$/')]
    public function thereShouldBeRunsOf(int $count, DataDefinitionInterface $definition): void
    {
        Assert::same($this->runRepository->findByFilter($this->type($definition), (int) $definition->getId())['total'], $count);
    }

    private function start(DataDefinitionInterface $definition, array $params): void
    {
        $run = $this->runManager->start($this->type($definition), $definition, $params, RunTrigger::CLI);
        $this->sharedStorage->set('run', $run);

        RuntimeCache::clear();
    }

    private function run(): Run
    {
        /** @var Run $run */
        $run = $this->sharedStorage->get('run');
        $reloaded = $this->runRepository->findByFilter(null, null, [], 1000)['items'];

        foreach ($reloaded as $candidate) {
            if ($candidate->getId() === $run->getId()) {
                return $candidate;
            }
        }

        throw new \RuntimeException(sprintf('The run %d does not exist anymore.', (int) $run->getId()));
    }

    private function type(DataDefinitionInterface $definition): string
    {
        return $definition instanceof ImportDefinitionInterface ? Run::TYPE_IMPORT : Run::TYPE_EXPORT;
    }
}
