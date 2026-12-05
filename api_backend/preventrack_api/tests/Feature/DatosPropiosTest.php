<?php

namespace Tests\Feature;

use App\Models\Comision;
use App\Models\Cuota;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Cada preventista solo ve sus propios datos')]
class DatosPropiosTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-11-23 12:00:00'));
    }

    #[TestDox('La lista de pedidos solo muestra los que levantó o los que le toca entregar')]
    public function test_lista_de_pedidos_propia(): void
    {
        $preventistaA = $this->crearPreventista();
        $preventistaB = $this->crearPreventista();

        $propio1 = $this->crearVenta($preventistaA);
        $propio2 = $this->crearVenta($preventistaA);
        $paraEntregar = $this->crearVenta($preventistaB, ['preventista_entrega_id' => $preventistaA->id]);
        $ajeno = $this->crearVenta($preventistaB);

        $ids = collect($this->api('GET', '/api/ventas', $this->tokenDe($preventistaA))->assertOk()->json('data'))
            ->pluck('id')->sort()->values()->all();

        $this->assertSame(
            collect([$propio1->id, $propio2->id, $paraEntregar->id])->sort()->values()->all(),
            $ids
        );
        $this->assertNotContains($ajeno->id, $ids);
    }

    #[TestDox('Un preventista no puede ver el detalle del pedido de otro')]
    public function test_detalle_de_pedido_ajeno(): void
    {
        $preventistaA = $this->crearPreventista();
        $preventistaB = $this->crearPreventista();
        $token = $this->tokenDe($preventistaA);

        $this->api('GET', '/api/ventas/' . $this->crearVenta($preventistaA)->id, $token)->assertOk();
        $this->api('GET', '/api/ventas/' . $this->crearVenta($preventistaB)->id, $token)->assertForbidden();
    }

    #[TestDox('Un preventista solo ve sus propias jornadas')]
    public function test_jornadas_propias(): void
    {
        $preventistaA = $this->crearPreventista();
        $preventistaB = $this->crearPreventista();
        $propia = $this->crearJornada($preventistaA, '2026-11-23 08:00:00');
        $ajena = $this->crearJornada($preventistaB, '2026-11-23 08:00:00');
        $token = $this->tokenDe($preventistaA);

        $ids = collect($this->api('GET', '/api/jornadas', $token)->assertOk()->json('data'))->pluck('id')->all();
        $this->assertSame([$propia->id], $ids);

        $this->api('GET', "/api/jornadas/{$ajena->id}", $token)->assertForbidden();
    }

    #[TestDox('Un preventista solo ve sus propias comisiones')]
    public function test_comisiones_propias(): void
    {
        $preventistaA = $this->crearPreventista();
        $preventistaB = $this->crearPreventista();

        foreach ([$preventistaA, $preventistaB] as $preventista) {
            $cuota = Cuota::create([
                'usuario_id' => $preventista->id,
                'fecha_inicio_semana' => '2026-11-23',
                'fecha_fin_semana' => '2026-11-28',
                'monto_objetivo' => 100,
                'monto_comision' => 10,
            ]);
            Comision::create([
                'usuario_id' => $preventista->id,
                'cuota_id' => $cuota->id,
                'monto' => 10,
                'fecha_generada' => '2026-11-23',
            ]);
        }

        $usuarios = collect($this->api('GET', '/api/comisiones', $this->tokenDe($preventistaA))->assertOk()->json('data'))
            ->pluck('usuario_id')->unique()->values()->all();

        $this->assertSame([$preventistaA->id], array_map('intval', $usuarios));
    }

    #[TestDox('El inicio del preventista solo cuenta sus pedidos; el del administrador cuenta los de todos')]
    public function test_inicio_propio_y_del_administrador(): void
    {
        $preventistaA = $this->crearPreventista();
        $preventistaB = $this->crearPreventista();
        $this->crearVenta($preventistaA, ['estado' => 'pendiente']);
        $this->crearVenta($preventistaB, ['estado' => 'pendiente']);
        $this->crearVenta($preventistaB, ['estado' => 'pendiente']);

        $this->api('GET', '/api/dashboard', $this->tokenDe($preventistaA))
            ->assertOk()
            ->assertJsonPath('contadores.pendientes', 1);

        $this->api('GET', '/api/dashboard', $this->tokenDe($this->crearAdministrador()))
            ->assertOk()
            ->assertJsonPath('contadores.pendientes', 3);
    }

    #[TestDox('El administrador ve los pedidos de todos los preventistas')]
    public function test_administrador_ve_todos(): void
    {
        $this->crearVenta($this->crearPreventista());
        $this->crearVenta($this->crearPreventista());

        $this->api('GET', '/api/ventas', $this->tokenDe($this->crearAdministrador()))
            ->assertOk()
            ->assertJsonPath('total', 2);
    }
}
