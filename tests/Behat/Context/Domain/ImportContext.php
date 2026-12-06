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
use Behat\Step\Then;
use Behat\Step\When;
use CoreShop\Bundle\TestBundle\Service\SharedStorageInterface;
use CoreShop\Component\Registry\ServiceRegistryInterface;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\Placeholders;
use Instride\Bundle\DataDefinitionsBundle\Behat\Service\ValueFormatter;
use Instride\Bundle\DataDefinitionsBundle\Importer\ImporterInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportDefinitionInterface;
use Instride\Bundle\DataDefinitionsBundle\Model\ImportMapping\FromColumn;
use Instride\Bundle\DataDefinitionsBundle\Provider\ImportProviderInterface;
use Pimcore\Cache\RuntimeCache;
use Pimcore\Model\DataObject;
use Pimcore\Model\DataObject\ClassDefinition;
use Pimcore\Model\DataObject\Classificationstore;
use Pimcore\Model\DataObject\Concrete;
use Pimcore\Model\DataObject\Fieldcollection;
use Pimcore\Model\DataObject\Objectbrick;
use Webmozart\Assert\Assert;

/**
 * Runs imports in the Behat process (the way the CLI command does) and checks the objects they leave behind.
 */
final class ImportContext implements Context
{
    public function __construct(
        private SharedStorageInterface $sharedStorage,
        private ImporterInterface $importer,
        private Placeholders $placeholders,
        private ValueFormatter $formatter,
        private ServiceRegistryInterface $providerRegistry,
    ) {
    }

    #[When('/^I import the file "([^"]+)" with (the import definition|import definition "[^"]+")$/')]
    public function iImportTheFileWith(string $file, ImportDefinitionInterface $definition): void
    {
        $this->import($definition, ['file' => $this->placeholders->resolve(sprintf('%%file(%s)%%', $file))]);
    }

    #[When('/^I run (the import definition|import definition "[^"]+") with the params:$/')]
    public function iRunTheImportDefinitionWithTheParams(ImportDefinitionInterface $definition, TableNode $params): void
    {
        $this->import($definition, $this->params($params));
    }

    #[When('/^I try to import the file "([^"]+)" with (the import definition|import definition "[^"]+")$/')]
    public function iTryToImportTheFileWith(string $file, ImportDefinitionInterface $definition): void
    {
        $outcome = ['exception' => null];

        try {
            $this->iImportTheFileWith($file, $definition);
        } catch (\Throwable $exception) {
            $outcome['exception'] = $exception;
        }

        $this->sharedStorage->set('import-outcome', $outcome);
    }

    #[When('/^I try to run (the import definition|import definition "[^"]+") with the params:$/')]
    public function iTryToRunTheImportDefinitionWithTheParams(ImportDefinitionInterface $definition, TableNode $params): void
    {
        $outcome = ['exception' => null];

        try {
            $this->iRunTheImportDefinitionWithTheParams($definition, $params);
        } catch (\Throwable $exception) {
            $outcome['exception'] = $exception;
        }

        $this->sharedStorage->set('import-outcome', $outcome);
    }

    /**
     * The columns the mapping editor offers for the configuration of the provider.
     */
    #[Then('/^(the import definition|import definition "[^"]+") should offer the columns "([^"]*)"$/')]
    public function theImportDefinitionShouldOfferTheColumns(ImportDefinitionInterface $definition, string $columns): void
    {
        $provider = $this->providerRegistry->get((string) $definition->getProvider());
        Assert::isInstanceOf($provider, ImportProviderInterface::class);

        Assert::same(
            implode(', ', array_map(
                static fn (FromColumn $column): string => (string) $column->getIdentifier(),
                $provider->getColumns($definition->getConfiguration() ?? []),
            )),
            $columns,
        );
    }

    #[Then('/^the import should have failed with "(.+)"$/')]
    public function theImportShouldHaveFailedWith(string $message): void
    {
        $exception = $this->sharedStorage->get('import-outcome')['exception'];

        Assert::isInstanceOf($exception, \Throwable::class, 'The import did not fail.');
        Assert::contains($exception->getMessage(), $message);
    }

    #[Then('/^the import should not have failed$/')]
    public function theImportShouldNotHaveFailed(): void
    {
        $exception = $this->sharedStorage->get('import-outcome')['exception'];

        Assert::null($exception, sprintf('The import failed: %s', $exception?->getMessage()));
    }

    #[Then('/^there should be (\d+) objects? of (definition|behat-class "[^"]+"|class "[^"]+")$/')]
    public function thereShouldBeObjectsOf(int $count, ClassDefinition $class): void
    {
        Assert::count($this->objects($class), $count);
    }

    #[Then('/^there should be (\d+) (published|unpublished) objects? of (definition|behat-class "[^"]+"|class "[^"]+")$/')]
    public function thereShouldBePublishedObjectsOf(int $count, string $state, ClassDefinition $class): void
    {
        $published = array_filter($this->objects($class), static fn (Concrete $object): bool => $object->isPublished() === ('published' === $state));

        Assert::count($published, $count);
    }

    #[Then('/^the objects of (definition|behat-class "[^"]+"|class "[^"]+") should be:$/')]
    public function theObjectsShouldBe(ClassDefinition $class, TableNode $expected): void
    {
        $fields = $expected->getRow(0);
        $actual = [$fields];

        foreach ($this->objects($class) as $object) {
            $actual[] = array_map(fn (string $field): string => $this->field($object, $field), $fields);
        }

        Assert::same($this->table($actual), $this->table($this->placeholders->resolve($expected->getRows())));
    }

    #[Then('/^the "([^"]+)" of the (objects|published objects|unpublished objects) of (definition|behat-class "[^"]+"|class "[^"]+") should (be|start with) "([^"]*)"$/')]
    public function theFieldOfTheObjectsShouldBe(string $field, string $which, ClassDefinition $class, string $comparison, string $expected): void
    {
        $objects = array_filter($this->objects($class), static fn (Concrete $object): bool => match ($which) {
            'published objects' => $object->isPublished(),
            'unpublished objects' => !$object->isPublished(),
            default => true,
        });

        $actual = implode(', ', array_map(fn (Concrete $object): string => $this->field($object, $field), $objects));

        'be' === $comparison ? Assert::same($actual, $expected) : Assert::startsWith($actual, $expected);
    }

    #[Then('/^the object of (definition|behat-class "[^"]+"|class "[^"]+") with the "([^"]+)" "([^"]*)" should have:$/')]
    public function theObjectWithShouldHave(ClassDefinition $class, string $field, string $value, TableNode $expected): void
    {
        $object = $this->objectWith($class, $field, $value);

        foreach ($expected->getRowsHash() as $path => $expectedValue) {
            $actual = $this->field($object, (string) $path);
            $expectedValue = (string) $this->placeholders->resolve((string) $expectedValue);

            if ($actual !== $expectedValue) {
                throw new \RuntimeException(sprintf('The field "%s" of the object with the %s "%s" is "%s", expected "%s".', $path, $field, $value, $actual, $expectedValue));
            }
        }
    }

    #[Then('/^the object of (definition|behat-class "[^"]+"|class "[^"]+") with the "([^"]+)" "([^"]*)" should be (published|unpublished)$/')]
    public function theObjectWithShouldBePublished(ClassDefinition $class, string $field, string $value, string $state): void
    {
        Assert::same($this->objectWith($class, $field, $value)->isPublished(), 'published' === $state);
    }

    #[Then('/^the object of (definition|behat-class "[^"]+"|class "[^"]+") with the "([^"]+)" "([^"]*)" should be at "([^"]+)"$/')]
    public function theObjectWithShouldBeAt(ClassDefinition $class, string $field, string $value, string $path): void
    {
        Assert::same($this->objectWith($class, $field, $value)->getRealFullPath(), $this->placeholders->resolve($path));
    }

    #[Then('/^the object of (definition|behat-class "[^"]+"|class "[^"]+") with the "([^"]+)" "([^"]*)" should be (?:a|an) (object|variant|folder)$/')]
    public function theObjectWithShouldBeOfType(ClassDefinition $class, string $field, string $value, string $type): void
    {
        Assert::same($this->objectWith($class, $field, $value)->getType(), $type);
    }

    private function import(ImportDefinitionInterface $definition, array $params): void
    {
        $this->importer->doImport($definition, $params);

        RuntimeCache::clear();
    }

    /**
     * "file" is a file of the working directory unless a "storage" is given, values that start with "[" or "{" are
     * JSON (the way the Studio sends params of the type json).
     */
    private function params(TableNode $params): array
    {
        $values = [];

        foreach ($params->getHash() as $row) {
            $value = $this->placeholders->resolve($row['value']);
            $values[$row['key']] = is_string($value) && in_array($value[0] ?? '', ['[', '{'], true) ? json_decode($value, true, 512, \JSON_THROW_ON_ERROR) : $value;
        }

        if (isset($values['file']) && !isset($values['storage'])) {
            $values['file'] = $this->placeholders->resolve(sprintf('%%file(%s)%%', $values['file']));
        }

        return $values;
    }

    /**
     * @return Concrete[]
     */
    private function objects(ClassDefinition $class): array
    {
        RuntimeCache::clear();

        /** @var DataObject\Listing\Concrete $listing */
        $listing = (sprintf('Pimcore\\Model\\DataObject\\%s', ucfirst((string) $class->getName())))::getList();
        $listing->setUnpublished(true);
        $listing->setObjectTypes([Concrete::OBJECT_TYPE_OBJECT, Concrete::OBJECT_TYPE_VARIANT, Concrete::OBJECT_TYPE_FOLDER]);
        $listing->setOrderKey('id');
        $listing->setOrder('asc');

        return array_map(
            static function (Concrete $object): Concrete {
                // reloaded, the listing may hand out objects of the runtime cache of an earlier step
                $reloaded = Concrete::getById((int) $object->getId(), ['force' => true]);
                Assert::isInstanceOf($reloaded, Concrete::class);

                return $reloaded;
            },
            $listing->getObjects(),
        );
    }

    private function objectWith(ClassDefinition $class, string $field, string $value): Concrete
    {
        $found = array_values(array_filter(
            $this->objects($class),
            fn (Concrete $object): bool => $this->field($object, $field) === $value,
        ));

        if (1 !== count($found)) {
            throw new \RuntimeException(sprintf('Expected exactly one object with the %s "%s", found %d.', $field, $value, count($found)));
        }

        return $found[0];
    }

    /**
     * Field paths: "name", "name@de" (localized), "key", "path", "published", "dimensions.Size.width" (brick field
     * "dimensions", brick %class(Size)% resolved via the class storage), "items.0.text" (field-collection item),
     * "specs.Technical.weight" (classification store field "specs", group and key by name).
     */
    private function field(Concrete $object, string $path): string
    {
        $parts = explode('.', $path);
        $first = array_shift($parts);
        [$name, $language] = array_pad(explode('@', $first, 2), 2, null);

        $value = match ($name) {
            'key' => $object->getKey(),
            'path' => $object->getRealFullPath(),
            'parent' => $object->getParent()?->getRealFullPath(),
            'published' => $object->isPublished(),
            'type' => $object->getType(),
            default => null === $language ? $object->get($name) : $object->get($name, $language),
        };

        while (null !== ($part = array_shift($parts))) {
            if ($value instanceof Classificationstore) {
                $value = $this->classificationStoreValue($value, $part, (string) array_shift($parts));

                continue;
            }

            $value = match (true) {
                $value instanceof Objectbrick => $value->get($this->placeholders->resolve(sprintf('%%class(%s)%%', $part))),
                $value instanceof Fieldcollection => $value->get((int) $part),
                is_array($value) => $value[$part] ?? null,
                is_object($value) && method_exists($value, 'get' . ucfirst($part)) => $value->{'get' . ucfirst($part)}(),
                default => null,
            };
        }

        return $this->formatter->format($value);
    }

    private function classificationStoreValue(Classificationstore $store, string $group, string $key): mixed
    {
        return $store->getLocalizedKeyValue(
            (int) $this->placeholders->resolve(sprintf('%%classification-group(%s)%%', $group)),
            (int) $this->placeholders->resolve(sprintf('%%classification-key(%s)%%', $key)),
        );
    }

    private function table(array $rows): string
    {
        return implode("\n", array_map(static fn (array $row): string => '| ' . implode(' | ', $row) . ' |', $rows));
    }
}
