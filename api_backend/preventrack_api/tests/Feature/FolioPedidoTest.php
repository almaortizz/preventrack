<?php

namespace Tests\Feature;

use App\Models\Usuario;
use App\Models\Venta;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Folio del pedido (serie y folio)')]
class FolioPedidoTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private Usuario $preventista;
    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-11-23 12:00:00'));
        $this->preventista = $this->crearPreventista();
        $this->token = $this->tokenDe($this->preventista);
    }

    // Pedido como lo envía la app: 2 piezas de un producto de $100
    private function pedido(string $folio, string $inicioCaptura = '2026-11-23 10:00:00'): array
    {
        return [
            'domicilio_id' => $this->crearDomicilio()->id,
            'preventista_vendedor_id' => $this->preventista->id,
            'productos' => [['producto_id' => $this->crearProducto(100)->id, 'cantidad' => 2]],
            'numero_orden' => $folio,
            'fecha_inicio_creacion' => $inicioCaptura,
            'fecha_fin_creacion' => '2026-11-23 10:02:00',
        ];
    }

    #[TestDox('Un folio con formato válido y la serie del preventista registra el pedido')]
    public function test_folio_valido(): void
    {
        $folio = "P{$this->preventista->id}-26-0001";

        $this->api('POST', '/api/ventas', $this->token, $this->pedido($folio))
            ->assertCreated()
            ->assertJsonPath('numero_orden', $folio)
            ->assertJsonPath('estado', 'pendiente');

        $this->assertSame(1, Venta::where('numero_orden', $folio)->count());
        $this->assertEquals(200, Venta::where('numero_orden', $folio)->value('total'));
    }

    #[TestDox('Un folio con formato inválido se rechaza')]
    public function test_folio_con_formato_invalido(): void
    {
        foreach (['ABC-123', "P{$this->preventista->id}-2026-0001", "P{$this->preventista->id}-26-01"] as $folio) {
            $this->api('POST', '/api/ventas', $this->token, $this->pedido($folio))
                ->assertStatus(422)
                ->assertJsonValidationErrors('numero_orden');
        }

        $this->assertSame(0, Venta::count());
    }

    #[TestDox('Un folio con la serie de otro preventista se rechaza')]
    public function test_folio_de_otro_preventista(): void
    {
        $otro = $this->crearPreventista();

        $this->api('POST', '/api/ventas', $this->token, $this->pedido("P{$otro->id}-26-0001"))
            ->assertStatus(422)
            ->assertJsonValidationErrors('numero_orden');

        $this->assertSame(0, Venta::count());
    }

    #[TestDox('El reintento del mismo pedido (mismo folio e inicio de captura) no lo duplica')]
    public function test_reintento_no_duplica(): void
    {
        $folio = "P{$this->preventista->id}-26-0002";
        $pedido = $this->pedido($folio);

        $primera = $this->api('POST', '/api/ventas', $this->token, $pedido)->assertCreated();
        $segunda = $this->api('POST', '/api/ventas', $this->token, $pedido)->assertOk();

        $this->assertSame($primera->json('id'), $segunda->json('id'));
        $this->assertSame(1, Venta::where('numero_orden', $folio)->count());
    }

    #[TestDox('Un folio repetido de un pedido distinto se rechaza')]
    public function test_folio_repetido_se_rechaza(): void
    {
        $folio = "P{$this->preventista->id}-26-0003";

        $this->api('POST', '/api/ventas', $this->token, $this->pedido($folio, '2026-11-23 10:00:00'))
            ->assertCreated();

        // Mismo folio, pero otro pedido (otra hora de inicio de captura)
        $this->api('POST', '/api/ventas', $this->token, $this->pedido($folio, '2026-11-23 11:00:00'))
            ->assertStatus(422)
            ->assertJsonValidationErrors('numero_orden');

        $this->assertSame(1, Venta::where('numero_orden', $folio)->count());
    }
}
