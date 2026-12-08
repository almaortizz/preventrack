<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Cancelación de pedidos')]
class CancelacionPedidoTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    #[TestDox('El administrador cancela un pedido pendiente y se guarda el motivo')]
    public function test_cancelar_pendiente(): void
    {
        $venta = $this->crearVenta($this->crearPreventista(), ['estado' => 'pendiente']);

        $this->api('POST', "/api/ventas/{$venta->id}/cancelar", $this->tokenDe($this->crearAdministrador()), [
            'motivo_cancelacion' => 'El cliente ya no lo quiere',
        ])->assertOk();

        $venta->refresh();
        $this->assertSame('cancelado', $venta->estado);
        $this->assertSame('El cliente ya no lo quiere', $venta->motivo_cancelacion);
    }

    #[TestDox('El administrador cancela un pedido en ruta')]
    public function test_cancelar_en_ruta(): void
    {
        $venta = $this->crearVenta($this->crearPreventista(), ['estado' => 'en_ruta']);

        $this->api('POST', "/api/ventas/{$venta->id}/cancelar", $this->tokenDe($this->crearAdministrador()))
            ->assertOk();

        $this->assertSame('cancelado', $venta->fresh()->estado);
    }

    #[TestDox('No se puede cancelar un pedido entregado ni uno ya cancelado')]
    public function test_no_cancelar_entregado_ni_cancelado(): void
    {
        $token = $this->tokenDe($this->crearAdministrador());
        $preventista = $this->crearPreventista();

        foreach (['entregado', 'cancelado'] as $estado) {
            $venta = $this->crearVenta($preventista, ['estado' => $estado]);

            $this->api('POST', "/api/ventas/{$venta->id}/cancelar", $token)
                ->assertStatus(422)
                ->assertJsonValidationErrors('estado');

            $this->assertSame($estado, $venta->fresh()->estado);
        }
    }

    #[TestDox('Un preventista no puede cancelar pedidos')]
    public function test_preventista_no_cancela(): void
    {
        $preventista = $this->crearPreventista();
        $venta = $this->crearVenta($preventista, ['estado' => 'pendiente']);

        $this->api('POST', "/api/ventas/{$venta->id}/cancelar", $this->tokenDe($preventista))
            ->assertForbidden();

        $this->assertSame('pendiente', $venta->fresh()->estado);
    }
}
