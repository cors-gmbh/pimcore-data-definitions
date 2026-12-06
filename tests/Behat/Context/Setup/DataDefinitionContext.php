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
use Behat\Step\Given;
use CoreShop\Bundle\ResourceBundle\Form\Registry\FormTypeRegistryInterface;
use CoreShop\Bundle\ResourceBundle\Pimcore\ObjectManager;
use CoreShop\Bundle\TestBundle\Service\SharedStorageInterface;
use CoreShop\Component\Resource\Factory\FactoryInterface;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\Placeholders;
use Instride\Bundle\DataDefinitionsBundle\Model\DataDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ExportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ExportMapping;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportMapping;
use Pimcore\Model\DataObject\ClassDefinition;
use Symfony\Component\Form\FormFactoryInterface;
use Symfony\Component\Form\FormInterface;

/**
 * Import and export definitions, configured the way the Studio editor stores them: every configuration (provider,
 * interpreter, setter, getter, fetcher) is submitted through the form type the bundle registered for its type.
 */
final class DataDefinitionContext implements Context
{
    public function __construct(
        private SharedStorageInterface $sharedStorage,
        private Placeholders $placeholders,
        private FactoryInterface $importDefinitionFactory,
        private FactoryInterface $exportDefinitionFactory,
        private ObjectManager $manager,
        private FormFactoryInterface $formFactory,
        private FormTypeRegistryInterface $providerFormRegistry,
        private FormTypeRegistryInterface $exportProviderFormRegistry,
        private FormTypeRegistryInterface $interpreterFormRegistry,
        private FormTypeRegistryInterface $setterFormRegistry,
        private FormTypeRegistryInterface $getterFormRegistry,
        private FormTypeRegistryInterface $fetcherFormRegistry,
    ) {
    }

    #[Given('/^there is an import definition "([^"]+)" for (definition|behat-class "[^"]+"|class "[^"]+")$/')]
    public function thereIsAnImportDefinition(string $name, ClassDefinition $class): void
    {
        /** @var ImportDefinitionInterface $definition */
        $definition = $this->importDefinitionFactory->createNew();
        $definition->setName($name);
        $definition->setClass($class->getName());
        $definition->setStopOnException(true);
        $definition->setMapping([]);

        $this->persist($definition);
    }

    #[Given('/^there is an export definition "([^"]+)" for (definition|behat-class "[^"]+"|class "[^"]+")$/')]
    public function thereIsAnExportDefinition(string $name, ClassDefinition $class): void
    {
        /** @var ExportDefinitionInterface $definition */
        $definition = $this->exportDefinitionFactory->createNew();
        $definition->setName($name);
        $definition->setClass($class->getName());
        $definition->setStopOnException(true);
        $definition->setFetcher('objects');
        $definition->setMapping([]);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") uses the provider "([^"]+)"$/')]
    #[Given('/^(the import definition|import definition "[^"]+") uses the provider "([^"]+)" with the configuration:$/')]
    public function theImportDefinitionUsesTheProvider(ImportDefinitionInterface $definition, string $provider, ?TableNode $configuration = null): void
    {
        $definition->setProvider($provider);
        $definition->setConfiguration($this->process($this->providerFormRegistry, $provider, $this->keyValues($configuration)));

        $this->persist($definition);
    }

    #[Given('/^(the export definition|export definition "[^"]+") uses the provider "([^"]+)"$/')]
    #[Given('/^(the export definition|export definition "[^"]+") uses the provider "([^"]+)" with the configuration:$/')]
    public function theExportDefinitionUsesTheProvider(ExportDefinitionInterface $definition, string $provider, ?TableNode $configuration = null): void
    {
        $definition->setProvider($provider);
        $definition->setConfiguration($this->process($this->exportProviderFormRegistry, $provider, $this->keyValues($configuration)));

        $this->persist($definition);
    }

    /**
     * The configuration as one JSON object, for scenario outlines (a table cannot vary per example).
     */
    #[Given('/^(the import definition|import definition "[^"]+") uses the provider "([^"]+)" configured with (\{.*\})$/')]
    public function theImportDefinitionUsesTheProviderConfiguredWith(ImportDefinitionInterface $definition, string $provider, string $configuration): void
    {
        $definition->setProvider($provider);
        $definition->setConfiguration($this->process($this->providerFormRegistry, $provider, $this->json($configuration)));

        $this->persist($definition);
    }

    #[Given('/^(the export definition|export definition "[^"]+") uses the provider "([^"]+)" configured with (\{.*\})$/')]
    public function theExportDefinitionUsesTheProviderConfiguredWith(ExportDefinitionInterface $definition, string $provider, string $configuration): void
    {
        $definition->setProvider($provider);
        $definition->setConfiguration($this->process($this->exportProviderFormRegistry, $provider, $this->json($configuration)));

        $this->persist($definition);
    }

    #[Given('/^(the export definition|export definition "[^"]+") fetches with the configuration:$/')]
    public function theExportDefinitionFetchesWith(ExportDefinitionInterface $definition, TableNode $configuration): void
    {
        $definition->setFetcherConfig($this->process($this->fetcherFormRegistry, (string) $definition->getFetcher(), $this->keyValues($configuration)));

        $this->persist($definition);
    }

    #[Given('/^(the export definition|export definition "[^"]+") exports unpublished objects too$/')]
    public function theExportDefinitionExportsUnpublishedObjects(ExportDefinitionInterface $definition): void
    {
        $definition->setFetchUnpublished(true);

        $this->persist($definition);
    }

    #[Given('/^(the export definition|export definition "[^"]+") exports inherited values$/')]
    public function theExportDefinitionExportsInheritedValues(ExportDefinitionInterface $definition): void
    {
        $definition->setEnableInheritance(true);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") uses the (loader|cleaner|filter|persister|runner) "([^"]+)"$/')]
    #[Given('/^(the export definition|export definition "[^"]+") uses the (runner) "([^"]+)"$/')]
    public function theDefinitionUsesThe(DataDefinitionInterface $definition, string $kind, string $type): void
    {
        $definition->{'set' . ucfirst($kind)}($type);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") stores the objects in "([^"]+)"$/')]
    public function theImportDefinitionStoresTheObjectsIn(ImportDefinitionInterface $definition, string $path): void
    {
        $definition->setObjectPath($path);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") names the objects "([^"]+)"$/')]
    public function theImportDefinitionNamesTheObjects(ImportDefinitionInterface $definition, string $key): void
    {
        $definition->setKey((string) $this->placeholders->resolve($key));

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") (renames|relocates|skips new|skips existing|force loads) (?:existing )?objects$/')]
    public function theImportDefinitionTreatsObjects(ImportDefinitionInterface $definition, string $behaviour): void
    {
        match ($behaviour) {
            'renames' => $definition->setRenameExistingObjects(true),
            'relocates' => $definition->setRelocateExistingObjects(true),
            'skips new' => $definition->setSkipNewObjects(true),
            'skips existing' => $definition->setSkipExistingObjects(true),
            'force loads' => $definition->setForceLoadObject(true),
        };

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+") omits the mandatory check$/')]
    public function theImportDefinitionOmitsTheMandatoryCheck(ImportDefinitionInterface $definition): void
    {
        $definition->setOmitMandatoryCheck(true);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+"|the export definition|export definition "[^"]+") does not stop on exceptions$/')]
    public function theDefinitionDoesNotStopOnExceptions(DataDefinitionInterface $definition): void
    {
        $definition->setStopOnException(false);

        $this->persist($definition);
    }

    /**
     * Columns: fromColumn, toColumn, primary, interpreter, interpreterConfig (JSON), setter, setterConfig (JSON).
     */
    #[Given('/^(the import definition|import definition "[^"]+") maps:$/')]
    public function theImportDefinitionMaps(ImportDefinitionInterface $definition, TableNode $table): void
    {
        $mapping = [];

        foreach ($table->getHash() as $row) {
            $column = new ImportMapping();
            $column->setFromColumn($row['fromColumn']);
            $column->setToColumn($row['toColumn']);
            $column->setPrimaryIdentifier('true' === ($row['primary'] ?? 'false'));

            if ('' !== ($row['interpreter'] ?? '')) {
                $column->setInterpreter($row['interpreter']);
                $column->setInterpreterConfig($this->process($this->interpreterFormRegistry, $row['interpreter'], $this->json($row['interpreterConfig'] ?? '')));
            }

            if ('' !== ($row['setter'] ?? '')) {
                $column->setSetter($row['setter']);
                $column->setSetterConfig($this->process($this->setterFormRegistry, $row['setter'], $this->json($row['setterConfig'] ?? '')));
            }

            $mapping[] = $column;
        }

        $definition->setMapping($mapping);

        $this->persist($definition);
    }

    /**
     * Columns: fromColumn, toColumn, getter, getterConfig (JSON), interpreter, interpreterConfig (JSON).
     */
    #[Given('/^(the export definition|export definition "[^"]+") exports:$/')]
    public function theExportDefinitionExports(ExportDefinitionInterface $definition, TableNode $table): void
    {
        $mapping = [];

        foreach ($table->getHash() as $row) {
            $column = new ExportMapping();
            $column->setFromColumn($row['fromColumn']);
            $column->setToColumn($row['toColumn']);

            if ('' !== ($row['getter'] ?? '')) {
                $column->setGetter($row['getter']);
                $column->setGetterConfig($this->process($this->getterFormRegistry, $row['getter'], $this->json($row['getterConfig'] ?? '')));
            }

            if ('' !== ($row['interpreter'] ?? '')) {
                $column->setInterpreter($row['interpreter']);
                $column->setInterpreterConfig($this->process($this->interpreterFormRegistry, $row['interpreter'], $this->json($row['interpreterConfig'] ?? '')));
            }

            $mapping[] = $column;
        }

        $definition->setMapping($mapping);

        $this->persist($definition);
    }

    #[Given('/^(the import definition|import definition "[^"]+"|the export definition|export definition "[^"]+") interprets the column "([^"]+)" with "([^"]+)":$/')]
    public function theDefinitionInterpretsTheColumnWith(DataDefinitionInterface $definition, string $toColumn, string $interpreter, PyStringNode $configuration): void
    {
        $this->interpretColumn($definition, $toColumn, $interpreter, $this->json($configuration->getRaw()));
    }

    #[Given('/^(the import definition|import definition "[^"]+") interprets the column "([^"]+)" with (import definition "[^"]+")$/')]
    public function theImportDefinitionInterpretsTheColumnWithTheDefinition(ImportDefinitionInterface $definition, string $toColumn, ImportDefinitionInterface $subDefinition): void
    {
        $this->interpretColumn($definition, $toColumn, 'definition', ['definition' => $subDefinition->getId()]);
    }

    private function interpretColumn(DataDefinitionInterface $definition, string $toColumn, string $interpreter, array $configuration): void
    {
        foreach ($definition->getMapping() as $mapping) {
            if ($mapping->getToColumn() !== $toColumn) {
                continue;
            }

            $mapping->setInterpreter($interpreter);
            $mapping->setInterpreterConfig($this->process($this->interpreterFormRegistry, $interpreter, $configuration));
            $this->persist($definition);

            return;
        }

        throw new \InvalidArgumentException(sprintf('The definition "%s" maps no column "%s".', $definition->getName(), $toColumn));
    }

    private function keyValues(?TableNode $table): array
    {
        $values = [];

        foreach ($table?->getHash() ?? [] as $row) {
            $values[$row['key']] = $this->placeholders->resolve($row['value']);
        }

        return $values;
    }

    private function json(string $json): array
    {
        if ('' === trim($json)) {
            return [];
        }

        $data = json_decode($json, true, 512, \JSON_THROW_ON_ERROR);

        if (!is_array($data)) {
            throw new \InvalidArgumentException(sprintf('"%s" is no JSON object.', $json));
        }

        return $this->placeholders->resolve($data);
    }

    /**
     * Types without a configuration form keep the data as given.
     */
    private function process(FormTypeRegistryInterface $registry, string $type, array $data): array
    {
        if (!$registry->has($type, 'default')) {
            return $data;
        }

        $form = $this->formFactory->createNamed('', $registry->get($type, 'default'), null, ['csrf_protection' => false]);
        $form->submit($data);

        if (!$form->isValid()) {
            throw new \InvalidArgumentException(sprintf('The configuration of "%s" is invalid: %s', $type, $this->errors($form)));
        }

        return (array) $form->getData();
    }

    private function errors(FormInterface $form): string
    {
        $errors = [];

        foreach ($form->getErrors(true) as $error) {
            $errors[] = sprintf('%s: %s', $error->getOrigin()?->getName() ?? '', $error->getMessage());
        }

        return implode(', ', $errors);
    }

    private function persist(DataDefinitionInterface $definition): void
    {
        $this->manager->persist($definition);
        $this->manager->flush();

        $this->sharedStorage->set($definition instanceof ImportDefinitionInterface ? 'import-definition' : 'export-definition', $definition);
    }
}
