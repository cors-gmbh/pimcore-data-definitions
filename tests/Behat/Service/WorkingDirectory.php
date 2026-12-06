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

use Symfony\Component\Filesystem\Filesystem;

/**
 * Directory of the files a scenario imports from or exports to. One directory per process, so parallel lanes never
 * share a file; emptied before every scenario.
 */
final class WorkingDirectory
{
    private Filesystem $filesystem;

    public function __construct(
        private string $projectDirectory,
    ) {
        $this->filesystem = new Filesystem();
    }

    public function getPath(): string
    {
        return sprintf('%s/var/tmp/data-definitions-behat/%d', $this->projectDirectory, getmypid());
    }

    public function getFilePath(string $name): string
    {
        if (str_contains($name, '..') || str_starts_with($name, '/')) {
            throw new \InvalidArgumentException(sprintf('"%s" is no file name inside the working directory.', $name));
        }

        return $this->getPath() . '/' . $name;
    }

    public function write(string $name, string $content): string
    {
        $path = $this->getFilePath($name);
        $this->filesystem->dumpFile($path, $content);

        return $path;
    }

    public function read(string $name): string
    {
        $path = $this->getFilePath($name);

        if (!is_file($path)) {
            throw new \RuntimeException(sprintf('The file "%s" was not written.', $name));
        }

        return (string) file_get_contents($path);
    }

    public function has(string $name): bool
    {
        return is_file($this->getFilePath($name));
    }

    public function clear(): void
    {
        $this->filesystem->remove($this->getPath());
        $this->filesystem->mkdir($this->getPath());
    }
}
