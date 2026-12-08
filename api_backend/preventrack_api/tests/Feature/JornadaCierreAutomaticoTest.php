<?php

namespace Tests\Feature;

use App\Models\Jornada;
use App\Models\Usuario;
use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Cierre automático de la jornada (9 horas) y de la comida (40 minutos)')]
class JornadaCierreAutomaticoTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private Usuario $preventista;
    private string $token;

    protected function setUp(): void
    {
        parent::setUp();
        // "Ahora" son las 20:00 del 23 de noviembre (hora de México)
        $this->travelTo(Carbon::parse('2026-11-23 20:00:00'));
        $this->preventista = $this->crearPreventista();
        $this->token = $this->tokenDe($this->preventista);
    }

    private function consultarJornada()
    {
        return $this->api('GET', '/api/jornadas/actual', $this->token)->assertOk();
    }

    // ── Jornada (9 horas desde el inicio, comida incluida) ──

    #[TestDox('Una jornada con 8 horas sigue abierta')]
    public function test_jornada_de_8_horas_sigue_abierta(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 12:00:00');

        $this->consultarJornada()->assertJsonPath('jornada.id', $jornada->id);

        $this->assertNull($jornada->fresh()->hora_fin);
    }

    #[TestDox('Al cumplir 9 horas se cierra sola, con la hora de fin a las 9 horas del inicio')]
    public function test_jornada_de_9_horas_se_cierra(): void
    {
        // Inició a las 10:00: venció a las 19:00 (ahora son las 20:00)
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 10:00:00', [
            'latitud_inicio' => 19.04,
            'longitud_inicio' => -98.20,
        ]);

        $this->consultarJornada()->assertJsonPath('jornada', null);

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:00:00', $jornada->hora_fin);
        $this->assertTrue($jornada->cierre_automatico);
        $this->assertNull($jornada->latitud_fin);
        $this->assertNull($jornada->longitud_fin);
    }

    #[TestDox('Si la comida estaba abierta al cerrarse la jornada, termina a la misma hora que la jornada')]
    public function test_comida_abierta_termina_con_la_jornada(): void
    {
        // La comida empezó a las 18:40: sus 40 min (19:20) pasan del cierre (19:00)
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 10:00:00', [
            'hora_inicio_comida' => '2026-11-23 18:40:00',
        ]);

        $this->consultarJornada();

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:00:00', $jornada->hora_fin);
        $this->assertSame($jornada->hora_fin, $jornada->hora_fin_comida);
    }

    #[TestDox('Si la comida ya había terminado, su hora de fin no cambia')]
    public function test_comida_terminada_no_cambia(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 10:00:00', [
            'hora_inicio_comida' => '2026-11-23 14:00:00',
            'hora_fin_comida' => '2026-11-23 14:30:00',
        ]);

        $this->consultarJornada();

        $this->assertSame('2026-11-23 14:30:00', $jornada->fresh()->hora_fin_comida);
    }

    #[TestDox('El cierre automático enviado desde la app no duplica ni da error si la API ya había cerrado la jornada')]
    public function test_evento_de_la_app_con_jornada_ya_cerrada(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 10:00:00');

        // La API la cierra primero (al consultar la jornada actual)
        $this->consultarJornada();

        // Después llega el evento que la app guardó sin conexión. La app manda
        // la hora de inicio en UTC: 16:00 UTC = 10:00 en México
        $evento = [
            'evento' => 'cierre_automatico',
            'hora_inicio_jornada' => '2026-11-23T16:00:00.000Z',
        ];
        $this->api('POST', '/api/jornadas/registrar', $this->token, $evento)
            ->assertOk()
            ->assertJsonPath('message', 'La jornada ya estaba cerrada.');

        // Si la cola lo reenvía, tampoco pasa nada
        $this->api('POST', '/api/jornadas/registrar', $this->token, $evento)->assertOk();

        $this->assertSame(1, Jornada::count());
        $jornada->refresh();
        $this->assertSame('2026-11-23 19:00:00', $jornada->hora_fin);
        $this->assertTrue($jornada->cierre_automatico);
    }

    #[TestDox('Después del cierre automático, el preventista puede iniciar una nueva jornada')]
    public function test_puede_iniciar_nueva_jornada(): void
    {
        $this->crearJornada($this->preventista, '2026-11-23 10:00:00');

        $this->api('POST', '/api/jornadas/registrar', $this->token, ['evento' => 'iniciar'])
            ->assertCreated();

        $this->assertSame(2, Jornada::count());
        $this->assertSame(1, Jornada::whereNull('hora_fin')->count());
    }

    // ── Comida (40 minutos como máximo) ──

    #[TestDox('Una comida con 30 minutos sigue abierta')]
    public function test_comida_de_30_minutos_sigue_abierta(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 12:00:00', [
            'hora_inicio_comida' => '2026-11-23 19:30:00',
        ]);

        $this->consultarJornada();

        $this->assertNull($jornada->fresh()->hora_fin_comida);
    }

    #[TestDox('Al cumplir 40 minutos la comida termina sola, con la hora de fin a los 40 minutos de su inicio, y la jornada sigue abierta')]
    public function test_comida_de_40_minutos_se_cierra(): void
    {
        // La comida empezó a las 19:00: terminó a las 19:40 (ahora son las 20:00)
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 12:00:00', [
            'hora_inicio_comida' => '2026-11-23 19:00:00',
        ]);

        $this->consultarJornada()->assertJsonPath('jornada.id', $jornada->id);

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:40:00', $jornada->hora_fin_comida);
        $this->assertNull($jornada->hora_fin);
    }

    #[TestDox('Si el preventista termina la comida antes de los 40 minutos, se respeta su hora')]
    public function test_comida_terminada_antes_se_respeta(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 12:00:00', [
            'hora_inicio_comida' => '2026-11-23 19:00:00',
        ]);
        $this->travelTo(Carbon::parse('2026-11-23 19:25:00'));

        $this->api('POST', '/api/jornadas/registrar', $this->token, ['evento' => 'finalizar_comida'])
            ->assertOk();

        $this->assertSame('2026-11-23 19:25:00', $jornada->fresh()->hora_fin_comida);
    }

    #[TestDox('El fin de comida automático enviado desde la app no duplica ni da error si la API ya la había cerrado')]
    public function test_evento_fin_de_comida_de_la_app(): void
    {
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 12:00:00', [
            'hora_inicio_comida' => '2026-11-23 19:00:00',
        ]);

        // 18:00 UTC = 12:00 en México (inicio de la jornada)
        $evento = [
            'evento' => 'fin_comida_automatico',
            'hora_inicio_jornada' => '2026-11-23T18:00:00.000Z',
        ];
        $this->api('POST', '/api/jornadas/registrar', $this->token, $evento)
            ->assertOk()
            ->assertJsonPath('message', 'La comida ya estaba cerrada.');
        $this->api('POST', '/api/jornadas/registrar', $this->token, $evento)->assertOk();

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:40:00', $jornada->hora_fin_comida);
        $this->assertNull($jornada->hora_fin);
    }

    #[TestDox('El reporte de jornadas descuenta la comida de las horas laboradas')]
    public function test_reporte_descuenta_la_comida(): void
    {
        // 8:00 a 17:00 (9 h) con 40 min de comida = 8.33 h laboradas
        $jornada = $this->crearJornada($this->preventista, '2026-11-23 08:00:00', [
            'hora_inicio_comida' => '2026-11-23 13:00:00',
            'hora_fin_comida' => '2026-11-23 13:40:00',
            'hora_fin' => '2026-11-23 17:00:00',
        ]);

        $fila = (new \App\Exports\JornadasExport())->map($jornada->load('usuario'));

        $this->assertEquals(8.33, $fila[6]); // columna "Horas Laboradas"
    }
}
