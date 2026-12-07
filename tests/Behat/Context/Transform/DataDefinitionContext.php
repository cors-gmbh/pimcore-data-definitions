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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Context\Transform;

use Behat\Behat\Context\Context;
use Behat\Transformation\Transform;
use CoreShop\Bundle\TestBundle\Service\SharedStorageInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ExportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Repository\DefinitionRepository;
use Webmozart\Assert\Assert;

final class DataDefinitionContext implements Context
{
    public function __construct(
        private SharedStorageInterface $sharedStorage,
        private DefinitionRepository $importDefinitionRepository,
        private DefinitionRepository $exportDefinitionRepository,
    ) {
    }

    #[Transform('/^the import definition$/')]
    public function theImportDefinition(): ImportDefinitionInterface
    {
        return $this->reload($this->sharedStorage->get('import-definition'));
    }

    #[Transform('/^import definition "([^"]+)"$/')]
    public function importDefinitionNamed(string $name): ImportDefinitionInterface
    {
        $definition = $this->importDefinitionRepository->findByName($name);
        Assert::isInstanceOf($definition, ImportDefinitionInterface::class, sprintf('There is no import definition "%s".', $name));

        return $definition;
    }

    #[Transform('/^the export definition$/')]
    public function theExportDefinition(): ExportDefinitionInterface
    {
        return $this->reload($this->sharedStorage->get('export-definition'));
    }

    #[Transform('/^export definition "([^"]+)"$/')]
    public function exportDefinitionNamed(string $name): ExportDefinitionInterface
    {
        $definition = $this->exportDefinitionRepository->findByName($name);
        Assert::isInstanceOf($definition, ExportDefinitionInterface::class, sprintf('There is no export definition "%s".', $name));

        return $definition;
    }

    private function reload(ImportDefinitionInterface|ExportDefinitionInterface $definition): ImportDefinitionInterface|ExportDefinitionInterface
    {
        $repository = $definition instanceof ImportDefinitionInterface ? $this->importDefinitionRepository : $this->exportDefinitionRepository;
        $reloaded = $repository->find($definition->getId());
        Assert::notNull($reloaded, sprintf('The definition "%s" does not exist anymore.', $definition->getName()));

        return $reloaded;
    }
}
