<?php

namespace Tests\Feature;

use Carbon\Carbon;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Ubicación del preventista (monitoreo)')]
class UbicacionSinJornadaTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private const UBICACION = ['latitud' => 19.0414, 'longitud' => -98.2063];

    protected function setUp(): void
    {
        parent::setUp();
        $this->travelTo(Carbon::parse('2026-11-23 12:00:00'));
    }

    #[TestDox('Sin jornada activa, la ubicación se ignora y no se guarda')]
    public function test_sin_jornada_se_ignora(): void
    {
        $preventista = $this->crearPreventista();

        $this->api('POST', '/api/ubicacion', $this->tokenDe($preventista), self::UBICACION)
            ->assertOk()
            ->assertJsonPath('registrada', false);

        $preventista->refresh();
        $this->assertNull($preventista->ultima_latitud);
        $this->assertNull($preventista->ultima_ubicacion_at);
    }

    #[TestDox('Con la jornada activa, la ubicación se guarda')]
    public function test_con_jornada_se_guarda(): void
    {
        $preventista = $this->crearPreventista();
        $this->crearJornada($preventista, '2026-11-23 08:00:00');

        $this->api('POST', '/api/ubicacion', $this->tokenDe($preventista), self::UBICACION)->assertOk();

        $preventista->refresh();
        $this->assertEquals(19.0414, (float) $preventista->ultima_latitud);
        $this->assertEquals(-98.2063, (float) $preventista->ultima_longitud);
        $this->assertNotNull($preventista->ultima_ubicacion_at);
    }

    #[TestDox('Con una jornada vencida (9 horas o más), la ubicación se ignora y la jornada se cierra')]
    public function test_jornada_vencida_se_ignora(): void
    {
        $preventista = $this->crearPreventista();
        // Del día anterior a las 18:00: venció hoy a las 03:00 (9 h)
        $jornada = $this->crearJornada($preventista, '2026-11-22 18:00:00');

        $this->api('POST', '/api/ubicacion', $this->tokenDe($preventista), self::UBICACION)
            ->assertOk()
            ->assertJsonPath('registrada', false);

        $this->assertNull($preventista->fresh()->ultima_latitud);
        $this->assertTrue($jornada->fresh()->cierre_automatico);
    }
}
