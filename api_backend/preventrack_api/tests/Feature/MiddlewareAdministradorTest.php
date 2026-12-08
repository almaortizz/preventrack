<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Middleware de administrador (permisos por rol)')]
class MiddlewareAdministradorTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    #[TestDox('Sin sesión, la API responde 401 (no autenticado)')]
    public function test_sin_sesion_no_autenticado(): void
    {
        $this->api('GET', '/api/usuarios')->assertUnauthorized();
        $this->api('GET', '/api/ventas')->assertUnauthorized();
    }

    #[TestDox('Un preventista recibe 403 en las rutas de administración')]
    public function test_preventista_no_entra_a_rutas_de_administracion(): void
    {
        $token = $this->tokenDe($this->crearPreventista());
        $venta = $this->crearVenta($this->crearPreventista());

        $this->api('GET', '/api/usuarios', $token)->assertForbidden();
        $this->api('POST', '/api/productos', $token, ['nombre' => 'X'])->assertForbidden();
        $this->api('GET', '/api/dashboard-admin', $token)->assertForbidden();
        $this->api('GET', '/api/monitoreo', $token)->assertForbidden();
        $this->api('POST', "/api/ventas/{$venta->id}/cancelar", $token)->assertForbidden();
        $this->api('GET', '/api/reportes/ventas', $token)->assertForbidden();
    }

    #[TestDox('Un preventista sí puede usar las rutas de la aplicación')]
    public function test_preventista_usa_rutas_de_la_app(): void
    {
        $token = $this->tokenDe($this->crearPreventista());

        $this->api('GET', '/api/dashboard', $token)->assertOk();
        $this->api('GET', '/api/ventas', $token)->assertOk();
        $this->api('GET', '/api/productos', $token)->assertOk();
    }

    #[TestDox('El administrador sí puede usar las rutas de administración')]
    public function test_administrador_entra_a_rutas_de_administracion(): void
    {
        $token = $this->tokenDe($this->crearAdministrador());

        $this->api('GET', '/api/usuarios', $token)->assertOk();
        $this->api('GET', '/api/dashboard-admin', $token)->assertOk();
        $this->api('GET', '/api/monitoreo', $token)->assertOk();
    }
}
