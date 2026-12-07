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
use Behat\Hook\BeforeScenario;
use Behat\Step\Given;
use CoreShop\Bundle\TestBundle\Service\ClassStorageInterface;
use CoreShop\Component\Pimcore\DataObject\BrickDefinitionUpdate;
use CoreShop\Component\Pimcore\DataObject\ClassUpdate;
use CoreShop\Component\Pimcore\DataObject\ClassUpdateInterface;
use CoreShop\Component\Pimcore\DataObject\FieldCollectionDefinitionUpdate;
use Pimcore\Model\DataObject\ClassDefinition;
use Pimcore\Model\DataObject\Classificationstore;
use Pimcore\Model\DataObject\Fieldcollection;
use Pimcore\Model\DataObject\Objectbrick;
use Pimcore\Model\DataObject\QuantityValue\Unit;

/**
 * Field types of Behat classes the kit's ClassContext does not offer, and what they need: quantity value units and a
 * classification store.
 */
final class ClassFieldContext implements Context
{
    public const CLASSIFICATION_STORE = 'BehatDataDefinitions';

    private const FIELDS = [
        'textarea' => ['fieldtype' => 'textarea', 'phpdocType' => 'string'],
        'date' => ['fieldtype' => 'date', 'columnType' => 'bigint(20)', 'queryColumnType' => 'bigint(20)', 'useCurrentDate' => false, 'defaultValue' => null],
        'external image' => ['fieldtype' => 'externalImage', 'previewWidth' => null, 'inputWidth' => null, 'previewHeight' => null],
        'image' => ['fieldtype' => 'image', 'uploadPath' => '', 'relationType' => false],
        'link' => ['fieldtype' => 'link', 'allowedTypes' => [], 'allowedTargets' => [], 'disabledFields' => []],
        'object relations' => ['fieldtype' => 'manyToManyObjectRelation', 'relationType' => true, 'classes' => [], 'lazyLoading' => true, 'visibleFields' => null],
        'asset relations' => ['fieldtype' => 'manyToManyRelation', 'relationType' => true, 'objectsAllowed' => false, 'assetsAllowed' => true, 'documentsAllowed' => false, 'assetTypes' => [], 'documentTypes' => [], 'classes' => [], 'lazyLoading' => true],
        'asset relation' => ['fieldtype' => 'manyToOneRelation', 'relationType' => true, 'objectsAllowed' => false, 'assetsAllowed' => true, 'documentsAllowed' => false, 'assetTypes' => [], 'documentTypes' => [], 'classes' => [], 'lazyLoading' => true],
        'quantity value' => ['fieldtype' => 'quantityValue', 'unitWidth' => null, 'defaultValue' => null, 'defaultUnit' => null, 'validUnits' => [], 'decimalPrecision' => null, 'autoConvert' => false],
        'money currency' => ['fieldtype' => 'coreShopMoneyCurrency', 'minValue' => null, 'maxValue' => null],
        'currency select' => ['fieldtype' => 'coreShopCurrency', 'options' => null, 'defaultValue' => null, 'optionsProviderClass' => null, 'optionsProviderData' => null],
        'store multiselect' => ['fieldtype' => 'coreShopStoreMultiselect', 'options' => null, 'maxItems' => null, 'renderType' => 'list', 'optionsProviderClass' => null, 'optionsProviderData' => null],
    ];

    public function __construct(
        private ClassStorageInterface $classStorage,
    ) {
    }

    #[BeforeScenario]
    public function purgeUnitsAndClassificationStore(): void
    {
        foreach ((new Unit\Listing())->load() as $unit) {
            if (str_starts_with((string) $unit->getId(), 'behat_')) {
                $unit->delete();
            }
        }

        Classificationstore\StoreConfig::getByName(self::CLASSIFICATION_STORE)?->delete();
    }

    #[Given('/^the (definition) has a (textarea|date|external image|image|link|object relations|asset relations|asset relation|quantity value|money currency|currency select|store multiselect) field "([^"]+)"$/')]
    public function theDefinitionHasAField(ClassDefinition|Objectbrick\Definition|Fieldcollection\Definition $definition, string $type, string $name): void
    {
        $this->addField($definition, self::FIELDS[$type], $name);
    }

    #[Given('/^the (definition) has a mandatory input field "([^"]+)"$/')]
    public function theDefinitionHasAMandatoryInputField(ClassDefinition $definition, string $name): void
    {
        $this->addField($definition, ['fieldtype' => 'input', 'columnLength' => 190, 'phpdocType' => 'string', 'regex' => '', 'mandatory' => true], $name);
    }

    /**
     * Advanced relation to objects of a class, with a text column "note" for metadata.
     */
    #[Given('/^the (definition) has an advanced object relations field "([^"]+)" to the behat-class "([^"]+)"$/')]
    public function theDefinitionHasAnAdvancedObjectRelationsField(ClassDefinition $definition, string $name, string $allowedClass): void
    {
        // the name only: a transform to the class definition would load the PHP class before its last fields exist
        $allowed = $this->classStorage->get($allowedClass);

        $this->addField($definition, [
            'fieldtype' => 'advancedManyToManyObjectRelation',
            'relationType' => true,
            'allowedClassId' => $allowed,
            'visibleFields' => 'key',
            'columns' => [['type' => 'text', 'position' => 1, 'key' => 'note', 'label' => 'note', 'width' => null, 'value' => null]],
            'columnKeys' => ['note'],
            'classes' => [['classes' => $allowed]],
            'enableBatchEdit' => false,
            'allowMultipleAssignments' => false,
            'lazyLoading' => true,
        ], $name);
    }

    #[Given('/^the (definition) allows variants$/')]
    public function theDefinitionAllowsVariants(ClassDefinition $definition): void
    {
        $update = new ClassUpdate($definition->getName());
        $update->setProperty('allowVariants', true);
        $update->save();
    }

    #[Given('/^there is a quantity value unit "([^"]+)"$/')]
    public function thereIsAQuantityValueUnit(string $abbreviation): void
    {
        $unit = new Unit();
        $unit->setId('behat_' . $abbreviation);
        $unit->setAbbreviation($abbreviation);
        $unit->setLongname($abbreviation);
        $unit->save();
    }

    #[Given('/^there is a classification store group "([^"]+)" with the input keys "([^"]+)"$/')]
    public function thereIsAClassificationStoreGroup(string $group, string $keys): void
    {
        $store = $this->store();

        $groupConfig = new Classificationstore\GroupConfig();
        $groupConfig->setStoreId((int) $store->getId());
        $groupConfig->setName($group);
        $groupConfig->save();

        foreach (array_map('trim', explode(',', $keys)) as $sorter => $key) {
            $definition = new ClassDefinition\Data\Input();
            $definition->setName($key);
            $definition->setTitle($key);

            $keyConfig = new Classificationstore\KeyConfig();
            $keyConfig->setStoreId((int) $store->getId());
            $keyConfig->setName($key);
            $keyConfig->setTitle($key);
            $keyConfig->setType('input');
            $keyConfig->setEnabled(true);
            $keyConfig->setDefinition((string) json_encode($definition));
            $keyConfig->save();

            $relation = new Classificationstore\KeyGroupRelation();
            $relation->setGroupId((int) $groupConfig->getId());
            $relation->setKeyId((int) $keyConfig->getId());
            $relation->setSorter($sorter);
            $relation->save();
        }
    }

    #[Given('/^the (definition) has a classification store field "([^"]+)"$/')]
    public function theDefinitionHasAClassificationStoreField(ClassDefinition $definition, string $name): void
    {
        $this->addField($definition, [
            'fieldtype' => 'classificationstore',
            'storeId' => $this->store()->getId(),
            'children' => [],
            'localized' => false,
            'allowedGroupIds' => [],
            'activeGroupDefinitions' => [],
            'hideEmptyData' => false,
            'disallowAddRemove' => false,
            'maxItems' => 0,
            'labelWidth' => 0,
            'layout' => null,
            'region' => null,
            'height' => null,
            'width' => null,
        ], $name);
    }

    private function store(): Classificationstore\StoreConfig
    {
        $store = Classificationstore\StoreConfig::getByName(self::CLASSIFICATION_STORE);

        if (null === $store) {
            $store = new Classificationstore\StoreConfig();
            $store->setName(self::CLASSIFICATION_STORE);
            $store->save();
        }

        return $store;
    }

    private function addField(ClassDefinition|Objectbrick\Definition|Fieldcollection\Definition $definition, array $field, string $name): void
    {
        $field += [
            'name' => $name,
            'title' => $name,
            'tooltip' => '',
            'mandatory' => false,
            'noteditable' => false,
            'index' => false,
            'locked' => false,
            'style' => '',
            'permissions' => null,
            'datatype' => 'data',
            'relationType' => false,
            'invisible' => false,
            'visibleGridView' => false,
            'visibleSearch' => false,
            'width' => null,
            'height' => null,
        ];

        $updater = match (true) {
            $definition instanceof ClassDefinition => new ClassUpdate((string) $definition->getName()),
            $definition instanceof Objectbrick\Definition => new BrickDefinitionUpdate((string) $definition->getKey()),
            default => new FieldCollectionDefinitionUpdate((string) $definition->getKey()),
        };

        \assert($updater instanceof ClassUpdateInterface);
        $updater->insertField($field);
        $updater->save();
    }
}
