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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Model;

use CoreShop\Component\Store\Model\StoreInterface;
use Pimcore\Model\DataObject\Concrete;

/**
 * Parent class of Behat classes with a price per store, the accessor pair the setter and getter "coreshop_store_price"
 * call (set<Field>($value, $store) / get<Field>($store)). The prices are kept as JSON in the textarea field
 * "storePrices" of the class.
 */
abstract class StorePriceProduct extends Concrete
{
    public function setStorePrice(mixed $price, StoreInterface $store): static
    {
        $prices = $this->getPrices();
        $prices[(string) $store->getId()] = $price;

        $this->set('storePrices', (string) json_encode($prices));

        return $this;
    }

    public function getStorePrice(StoreInterface $store): mixed
    {
        return $this->getPrices()[(string) $store->getId()] ?? null;
    }

    private function getPrices(): array
    {
        $prices = json_decode((string) $this->get('storePrices'), true);

        return is_array($prices) ? $prices : [];
    }
}
