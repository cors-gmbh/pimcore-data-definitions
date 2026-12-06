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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Service;

use CoreShop\Bundle\TestBundle\Service\ClassStorageInterface;
use CoreShop\Component\Resource\Repository\RepositoryInterface;
use Doctrine\DBAL\Connection;
use Instride\Bundle\DataDefinitionsBundle\Behat\Context\Setup\ClassFieldContext;
use Pimcore\Model\Asset;
use Pimcore\Model\DataObject;
use Pimcore\Model\DataObject\Classificationstore;

/**
 * Resolves the placeholders a feature writes into configurations, files and params, for values only known at runtime:
 * %class(Product)% (name of a Behat class, brick or field-collection), %object(/path)% and %asset(/path)% (ids),
 * %store(Name)% and %currency(ISO)% (ids of CoreShop resources), %file(name)% (path in the working directory) and
 * %database(host)% (connection parameters of the test database: host, port, dbname, user, password, driver),
 * %unit(kg)% (id of a quantity value unit) and %classification-group(Name)% / %classification-key(Name)% (ids in the
 * classification store of the scenario).
 */
final class Placeholders
{
    public function __construct(
        private ClassStorageInterface $classStorage,
        private WorkingDirectory $workingDirectory,
        private RepositoryInterface $storeRepository,
        private RepositoryInterface $currencyRepository,
        private Connection $connection,
    ) {
    }

    public function resolve(mixed $value): mixed
    {
        if (is_array($value)) {
            return array_map($this->resolve(...), $value);
        }

        if (!is_string($value)) {
            return $value;
        }

        if (1 === preg_match('/^%([\w-]+)\(([^)]*)\)%$/', $value, $matches)) {
            return $this->value($matches[1], $matches[2]);
        }

        return (string) preg_replace_callback(
            '/%([\w-]+)\(([^)]*)\)%/',
            fn (array $matches): string => (string) $this->value($matches[1], $matches[2]),
            $value,
        );
    }

    private function value(string $kind, string $argument): string|int
    {
        return match ($kind) {
            'class' => $this->classStorage->get($argument),
            'object' => $this->found(DataObject::getByPath($argument), 'object', $argument)->getId(),
            'asset' => $this->found(Asset::getByPath($argument), 'asset', $argument)->getId(),
            'store' => $this->found($this->storeRepository->findOneBy(['name' => $argument]), 'store', $argument)->getId(),
            'currency' => $this->found($this->currencyRepository->findOneBy(['isoCode' => $argument]), 'currency', $argument)->getId(),
            'file' => $this->workingDirectory->getFilePath($argument),
            'database' => (string) ($this->connection->getParams()[$argument] ?? throw new \InvalidArgumentException(sprintf('The test database has no parameter "%s".', $argument))),
            'unit' => 'behat_' . $argument,
            'classification-group' => $this->found(Classificationstore\GroupConfig::getByName($argument, $this->classificationStoreId()), 'classification store group', $argument)->getId(),
            'classification-key' => $this->found(Classificationstore\KeyConfig::getByName($argument, $this->classificationStoreId()), 'classification store key', $argument)->getId(),
            default => throw new \InvalidArgumentException(sprintf('Unknown placeholder "%%%s(%s)%%".', $kind, $argument)),
        };
    }

    private function classificationStoreId(): int
    {
        return (int) $this->found(Classificationstore\StoreConfig::getByName(ClassFieldContext::CLASSIFICATION_STORE), 'classification store', ClassFieldContext::CLASSIFICATION_STORE)->getId();
    }

    private function found(?object $element, string $kind, string $argument): object
    {
        if (null === $element) {
            throw new \InvalidArgumentException(sprintf('There is no %s "%s".', $kind, $argument));
        }

        return $element;
    }
}
