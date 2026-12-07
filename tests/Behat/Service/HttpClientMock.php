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

use Symfony\Component\HttpClient\Response\MockResponse;
use Symfony\Contracts\HttpClient\ResponseInterface;

/**
 * Responses of the test app's HTTP client (framework.http_client.mock_response_factory), so the interpreters that
 * download assets run without network: every URL serves the fixture image, a path containing "missing" answers 404, a
 * path containing "attachment" names its file in a Content-Disposition header and a path containing "other" serves
 * different bytes.
 */
final class HttpClientMock
{
    public function __construct(
        private string $fixturesDirectory,
    ) {
    }

    public function __invoke(string $method, string $url, array $options = []): ResponseInterface
    {
        $path = (string) parse_url($url, \PHP_URL_PATH);

        if (str_contains($path, 'missing')) {
            return new MockResponse('', ['http_code' => 404]);
        }

        $headers = ['Content-Type: image/jpeg'];

        if (str_contains($path, 'attachment')) {
            $headers[] = 'Content-Disposition: attachment; filename="named-by-header.jpg"';
        }

        $body = (string) file_get_contents($this->fixturesDirectory . '/asset1.jpg');

        if (str_contains($path, 'other')) {
            $body .= 'other';
        }

        return new MockResponse('HEAD' === $method ? '' : $body, ['http_code' => 200, 'response_headers' => $headers]);
    }
}
