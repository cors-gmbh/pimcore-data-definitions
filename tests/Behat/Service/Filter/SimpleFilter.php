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

namespace Instride\Bundle\DataDefinitionsBundle\Behat\Service\Filter;

use Instride\Bundle\DataDefinitionsBundle\Context\FilterContextInterface;
use Instride\Bundle\DataDefinitionsBundle\Filter\FilterInterface;

/**
 * Filter of the test app (type "simple"): drops every row whose column "doFilter" is "1".
 */
final class SimpleFilter implements FilterInterface
{
    public function filter(FilterContextInterface $context): bool
    {
        return ($context->getDataRow()['doFilter'] ?? null) !== '1';
    }
}
