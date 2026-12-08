<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Inicio de sesión')]
class AutenticacionTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    #[TestDox('Un usuario activo con contraseña correcta inicia sesión y recibe un token')]
    public function test_inicio_de_sesion_correcto(): void
    {
        $preventista = $this->crearPreventista();

        $respuesta = $this->api('POST', '/api/login', null, [
            'usuario' => $preventista->usuario,
            'password' => self::CONTRASENA,
        ]);

        $respuesta->assertOk()
            ->assertJsonStructure(['token', 'usuario' => ['id', 'rol_id']])
            ->assertJsonPath('usuario.id', $preventista->id);
    }

    #[TestDox('Con una contraseña incorrecta se rechaza el inicio de sesión')]
    public function test_contrasena_incorrecta(): void
    {
        $preventista = $this->crearPreventista();

        $this->api('POST', '/api/login', null, [
            'usuario' => $preventista->usuario,
            'password' => 'otra-contraseña',
        ])->assertStatus(422)->assertJsonValidationErrors('usuario');

        $this->assertSame(0, $preventista->tokens()->count());
    }

    #[TestDox('Un usuario bloqueado no puede iniciar sesión')]
    public function test_usuario_bloqueado_no_inicia_sesion(): void
    {
        $preventista = $this->crearPreventista(['estado' => 'inactivo']);

        $this->api('POST', '/api/login', null, [
            'usuario' => $preventista->usuario,
            'password' => self::CONTRASENA,
        ])->assertStatus(422)
            ->assertJsonPath('errors.usuario.0', 'Este usuario está inactivo.');

        $this->assertSame(0, $preventista->tokens()->count());
    }

    #[TestDox('Al bloquear a un usuario se cierran sus sesiones y su token deja de servir')]
    public function test_bloquear_cierra_la_sesion(): void
    {
        $admin = $this->crearAdministrador();
        $preventista = $this->crearPreventista();
        $tokenPreventista = $this->tokenDe($preventista);

        $this->api('GET', '/api/me', $tokenPreventista)->assertOk();

        $this->api('POST', "/api/usuarios/{$preventista->id}/bloquear", $this->tokenDe($admin))
            ->assertOk();

        $this->api('GET', '/api/me', $tokenPreventista)->assertUnauthorized();
        $this->assertSame('inactivo', $preventista->fresh()->estado);
        $this->assertSame(0, $preventista->tokens()->count());
    }
}
