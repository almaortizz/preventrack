<?php

namespace Tests\Feature;

use App\Models\Comision;
use App\Models\Cuota;
use App\Models\Usuario;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Cuotas semanales y comisión automática')]
class CuotaComisionTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private Usuario $preventista;
    private Cuota $cuota;
    private string $tokenAdmin;

    protected function setUp(): void
    {
        parent::setUp();
        // Miércoles; la semana de la cuota va del lunes 16 al sábado 21 de noviembre
        $this->travelTo(Carbon::parse('2026-11-18 12:00:00'));

        $this->preventista = $this->crearPreventista();
        $this->tokenAdmin = $this->tokenDe($this->crearAdministrador());
        $this->cuota = Cuota::create([
            'usuario_id' => $this->preventista->id,
            'fecha_inicio_semana' => '2026-11-16',
            'fecha_fin_semana' => '2026-11-21',
            'monto_objetivo' => 300,
            'monto_comision' => 50,
        ]);
    }

    // Pedido levantado en la semana de la cuota y listo para entregarse
    private function entregarPedido(float $total, string $fechaPedido = '2026-11-17 10:00:00'): void
    {
        $venta = $this->crearVenta($this->preventista, [
            'estado' => 'en_ruta',
            'total' => $total,
            'fecha_hora' => $fechaPedido,
        ]);

        $this->api('POST', "/api/ventas/{$venta->id}/marcar-entregado", $this->tokenAdmin)->assertOk();
    }

    #[TestDox('Mientras no se alcanza el objetivo, no se genera la comisión')]
    public function test_sin_alcanzar_no_hay_comision(): void
    {
        $this->entregarPedido(200);

        $this->cuota->refresh();
        $this->assertEquals(200, $this->cuota->monto_alcanzado);
        $this->assertFalse((bool) $this->cuota->cumplida);
        $this->assertSame(0, Comision::count());
    }

    #[TestDox('La entrega que completa la cuota genera la comisión automáticamente')]
    public function test_comision_automatica_al_completar(): void
    {
        $this->entregarPedido(200);
        $this->entregarPedido(150);

        $this->cuota->refresh();
        $this->assertEquals(350, $this->cuota->monto_alcanzado);
        $this->assertTrue((bool) $this->cuota->cumplida);

        $comision = Comision::sole();
        $this->assertSame($this->preventista->id, (int) $comision->usuario_id);
        $this->assertEquals(50, $comision->monto);
        $this->assertSame('pendiente', $comision->estado);
    }

    #[TestDox('Más entregas después de cumplir la cuota no duplican la comisión')]
    public function test_no_duplica_la_comision(): void
    {
        $this->entregarPedido(300);
        $this->entregarPedido(100);
        $this->entregarPedido(100);

        $this->assertSame(1, Comision::count());
    }

    #[TestDox('Los pedidos de otra semana no cuentan para la cuota')]
    public function test_pedidos_de_otra_semana_no_cuentan(): void
    {
        // Pedido del domingo 15 (semana anterior), entregado esta semana
        $this->entregarPedido(500, '2026-11-15 10:00:00');

        $this->cuota->refresh();
        $this->assertEquals(0, $this->cuota->monto_alcanzado);
        $this->assertSame(0, Comision::count());
    }

    #[TestDox('El administrador marca la comisión como pagada y no puede marcarla dos veces')]
    public function test_marcar_comision_pagada(): void
    {
        $this->entregarPedido(300);
        $comision = Comision::sole();

        $this->api('POST', "/api/comisiones/{$comision->id}/marcar-pagada", $this->tokenAdmin)->assertOk();
        $this->assertSame('pagada', $comision->fresh()->estado);

        $this->api('POST', "/api/comisiones/{$comision->id}/marcar-pagada", $this->tokenAdmin)
            ->assertStatus(422)
            ->assertJsonValidationErrors('comision');
    }

    #[TestDox('Un preventista no puede marcar una comisión como pagada')]
    public function test_preventista_no_marca_pagada(): void
    {
        $this->entregarPedido(300);
        $comision = Comision::sole();

        $this->api('POST', "/api/comisiones/{$comision->id}/marcar-pagada", $this->tokenDe($this->preventista))
            ->assertForbidden();

        $this->assertSame('pendiente', $comision->fresh()->estado);
    }
}
