<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Bloqueo y desbloqueo general')]
class BloqueoGeneralTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    #[TestDox('"Bloquear a todos" bloquea solo a los preventistas activos y cierra sus sesiones')]
    public function test_bloquear_a_todos_solo_preventistas(): void
    {
        $admin = $this->crearAdministrador();
        $tokenAdmin = $this->tokenDe($admin);
        $otroAdmin = $this->crearAdministrador();
        $this->tokenDe($otroAdmin);

        $preventista1 = $this->crearPreventista();
        $preventista2 = $this->crearPreventista();
        $token1 = $this->tokenDe($preventista1);
        $this->tokenDe($preventista2);

        $this->api('POST', '/api/usuarios/bloquear-todos', $tokenAdmin)
            ->assertOk()
            ->assertJsonPath('afectados', 2);

        // Preventistas: bloqueados y sin sesiones
        foreach ([$preventista1, $preventista2] as $preventista) {
            $this->assertSame('inactivo', $preventista->fresh()->estado);
            $this->assertSame(0, $preventista->tokens()->count());
        }
        $this->api('GET', '/api/me', $token1)->assertUnauthorized();

        // Administradores: siguen activos y con su sesión
        foreach ([$admin, $otroAdmin] as $administrador) {
            $this->assertSame('activo', $administrador->fresh()->estado);
            $this->assertSame(1, $administrador->tokens()->count());
        }
        $this->api('GET', '/api/me', $tokenAdmin)->assertOk();
    }

    #[TestDox('"Desbloquear a todos" reactiva a los preventistas bloqueados')]
    public function test_desbloquear_a_todos(): void
    {
        $tokenAdmin = $this->tokenDe($this->crearAdministrador());
        $preventista1 = $this->crearPreventista(['estado' => 'inactivo']);
        $preventista2 = $this->crearPreventista(['estado' => 'inactivo']);

        $this->api('POST', '/api/usuarios/desbloquear-todos', $tokenAdmin)
            ->assertOk()
            ->assertJsonPath('afectados', 2);

        $this->assertSame('activo', $preventista1->fresh()->estado);
        $this->assertSame('activo', $preventista2->fresh()->estado);
    }

    #[TestDox('Un preventista no puede usar el bloqueo general')]
    public function test_preventista_no_puede_bloquear_a_todos(): void
    {
        $preventista = $this->crearPreventista();
        $otro = $this->crearPreventista();

        $this->api('POST', '/api/usuarios/bloquear-todos', $this->tokenDe($preventista))
            ->assertForbidden();

        $this->assertSame('activo', $otro->fresh()->estado);
    }
}
