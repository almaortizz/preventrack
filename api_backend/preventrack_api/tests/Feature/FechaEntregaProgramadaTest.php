<?php

namespace Tests\Feature;

use App\Models\Usuario;
use App\Models\Venta;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Fecha de entrega programada del pedido')]
class FechaEntregaProgramadaTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private Usuario $preventista;
    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        // Lunes 30 de noviembre de 2026, 12:00
        $this->travelTo(Carbon::parse('2026-11-30 12:00:00'));
        $this->preventista = $this->crearPreventista();
        $this->token = $this->tokenDe($this->preventista);
    }

    private function pedido(?string $fechaEntrega): array
    {
        return [
            'domicilio_id' => $this->crearDomicilio()->id,
            'preventista_vendedor_id' => $this->preventista->id,
            'productos' => [['producto_id' => $this->crearProducto(100)->id, 'cantidad' => 1]],
            'fecha_fin_creacion' => '2026-11-30 11:00:00',
            'fecha_entrega_programada' => $fechaEntrega,
        ];
    }

    #[TestDox('El pedido guarda el día de entrega que elige el preventista')]
    public function test_guarda_la_fecha_de_entrega(): void
    {
        $this->api('POST', '/api/ventas', $this->token, $this->pedido('2026-12-01'))
            ->assertCreated()
            ->assertJsonPath('fecha_entrega_programada', '2026-12-01');

        $this->assertSame('2026-12-01', Venta::sole()->fecha_entrega_programada->toDateString());
    }

    #[TestDox('La fecha de entrega es opcional')]
    public function test_fecha_opcional(): void
    {
        $this->api('POST', '/api/ventas', $this->token, $this->pedido(null))->assertCreated();

        $this->assertNull(Venta::sole()->fecha_entrega_programada);
    }

    #[TestDox('No se acepta una fecha de entrega anterior al día del pedido')]
    public function test_rechaza_fecha_anterior(): void
    {
        $this->api('POST', '/api/ventas', $this->token, $this->pedido('2026-11-29'))
            ->assertStatus(422)
            ->assertJsonValidationErrors('fecha_entrega_programada');

        $this->assertSame(0, Venta::count());
    }

    #[TestDox('Un pedido hecho sin conexión acepta la fecha aunque se sincronice días después')]
    public function test_pedido_sin_conexion_sincronizado_despues(): void
    {
        // Se levantó el jueves 26 para entregar el viernes 27; se sube hoy (lunes 30)
        $pedido = $this->pedido('2026-11-27');
        $pedido['fecha_fin_creacion'] = '2026-11-26 10:00:00';

        $this->api('POST', '/api/ventas', $this->token, $pedido)->assertCreated();
    }

    #[TestDox('La oficina cambia el día de entrega de un pedido pendiente')]
    public function test_admin_cambia_la_fecha(): void
    {
        $venta = $this->crearVenta($this->preventista, ['fecha_entrega_programada' => '2026-12-01']);

        $this->api('POST', "/api/ventas/{$venta->id}/fecha-entrega", $this->tokenDe($this->crearAdministrador()), [
            'fecha_entrega_programada' => '2026-12-03',
        ])->assertOk()->assertJsonPath('fecha_entrega_programada', '2026-12-03');

        $this->assertSame('2026-12-03', $venta->fresh()->fecha_entrega_programada->toDateString());
    }

    #[TestDox('No se puede cambiar el día de entrega de un pedido entregado o cancelado')]
    public function test_no_cambia_entregado_ni_cancelado(): void
    {
        $token = $this->tokenDe($this->crearAdministrador());

        foreach (['entregado', 'cancelado'] as $estado) {
            $venta = $this->crearVenta($this->preventista, [
                'estado' => $estado,
                'fecha_entrega_programada' => '2026-12-01',
            ]);

            $this->api('POST', "/api/ventas/{$venta->id}/fecha-entrega", $token, [
                'fecha_entrega_programada' => '2026-12-03',
            ])->assertStatus(422)->assertJsonValidationErrors('estado');

            $this->assertSame('2026-12-01', $venta->fresh()->fecha_entrega_programada->toDateString());
        }
    }

    #[TestDox('Un preventista no puede cambiar el día de entrega desde la oficina')]
    public function test_preventista_no_cambia_la_fecha(): void
    {
        $venta = $this->crearVenta($this->preventista);

        $this->api('POST', "/api/ventas/{$venta->id}/fecha-entrega", $this->token, [
            'fecha_entrega_programada' => '2026-12-03',
        ])->assertForbidden();
    }
}
