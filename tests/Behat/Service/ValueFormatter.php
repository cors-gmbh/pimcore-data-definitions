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

use CoreShop\Component\Core\Model\ProductStoreValuesInterface;
use CoreShop\Component\Currency\Model\CurrencyInterface;
use CoreShop\Component\Currency\Model\Money;
use CoreShop\Component\Resource\Model\ResourceInterface;
use Pimcore\Model\DataObject\Data\ElementMetadata;
use Pimcore\Model\DataObject\Data\ExternalImage;
use Pimcore\Model\DataObject\Data\Hotspotimage;
use Pimcore\Model\DataObject\Data\Link;
use Pimcore\Model\DataObject\Data\ObjectMetadata;
use Pimcore\Model\DataObject\Data\QuantityValue;
use Pimcore\Model\Element\ElementInterface;

/**
 * Writes a stored value the way the features compare it: elements by their path, links and external images by their
 * URL, lists separated by ", ", nothing as "null".
 */
final class ValueFormatter
{
    public function format(mixed $value): string
    {
        return match (true) {
            null === $value => 'null',
            true === $value => 'true',
            false === $value => 'false',
            is_float($value) => rtrim(rtrim(sprintf('%.6F', $value), '0'), '.'),
            is_scalar($value) => (string) $value,
            is_array($value) => implode(', ', array_map(fn (mixed $item): string => $this->format($item), $value)),
            $value instanceof ElementInterface => (string) $value->getRealFullPath(),
            $value instanceof ObjectMetadata => sprintf('%s %s', $this->format($value->getObject()), json_encode($value->getData())),
            $value instanceof ElementMetadata => sprintf('%s %s', $this->format($value->getElement()), json_encode($value->getData())),
            $value instanceof ExternalImage => (string) $value->getUrl(),
            $value instanceof Hotspotimage => $this->format($value->getImage()),
            $value instanceof Link => sprintf('%s (%s)', $value->getHref(), $value->getText()),
            $value instanceof QuantityValue => trim(sprintf('%s %s', $this->format($value->getValue()), $value->getUnit()?->getAbbreviation())),
            $value instanceof \DateTimeInterface => '00:00:00' === $value->format('H:i:s') ? $value->format('Y-m-d') : $value->format('Y-m-d H:i:s'),
            $value instanceof ProductStoreValuesInterface => sprintf('%s: %d', $value->getStore()?->getName(), $value->getPrice()),
            $value instanceof Money => sprintf('%d %s', $value->getValue(), $value->getCurrency()->getIsoCode()),
            $value instanceof CurrencyInterface => (string) $value->getIsoCode(),
            $value instanceof ResourceInterface && method_exists($value, 'getName') => (string) $value->getName(),
            $value instanceof \Stringable => (string) $value,
            default => get_debug_type($value),
        };
    }
}
