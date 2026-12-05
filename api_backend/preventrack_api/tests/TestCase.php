<?php

namespace Tests;

use Illuminate\Foundation\Testing\TestCase as BaseTestCase;
use RuntimeException;

abstract class TestCase extends BaseTestCase
{
    /**
     * Candado de seguridad: las pruebas borran y recrean las tablas, así que
     * SOLO pueden correr sobre SQLite en memoria. Si por cualquier motivo la
     * conexión fuera otra (p. ej. la base MariaDB de desarrollo), se detiene
     * antes de tocar nada.
     */
    protected function beforeRefreshingDatabase()
    {
        $conexion = config('database.default');
        $base = config("database.connections.{$conexion}.database");

        if ($conexion !== 'sqlite' || $base !== ':memory:') {
            throw new RuntimeException(
                "Pruebas detenidas: la base de datos es '{$conexion}' ({$base}), no SQLite en memoria. "
                . 'No se tocó ninguna tabla. Revisa phpunit.xml.'
            );
        }
    }
}
