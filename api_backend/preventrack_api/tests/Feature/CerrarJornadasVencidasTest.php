<?php

namespace Tests\Feature;

use Carbon\Carbon;
use Illuminate\Console\Scheduling\Schedule;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Cierre automático en el servidor sin que nadie abra la app (comando programado)')]
class CerrarJornadasVencidasTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    protected function setUp(): void
    {
        parent::setUp();
        // "Ahora" son las 20:00 del 23 de noviembre (hora de México)
        $this->travelTo(Carbon::parse('2026-11-23 20:00:00'));
    }

    #[TestDox('Cierra la jornada que pasó de 9 horas, con fin a las 9 horas del inicio')]
    public function test_cierra_jornada_vencida(): void
    {
        $jornada = $this->crearJornada($this->crearPreventista(), '2026-11-23 10:00:00');

        $this->artisan('preventrack:cerrar-jornadas')
            ->expectsOutput('Jornadas cerradas automáticamente: 1')
            ->assertSuccessful();

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:00:00', $jornada->hora_fin);
        $this->assertTrue($jornada->cierre_automatico);
    }

    #[TestDox('No toca la jornada que todavía no cumple 9 horas')]
    public function test_no_cierra_jornada_vigente(): void
    {
        $jornada = $this->crearJornada($this->crearPreventista(), '2026-11-23 12:00:00');

        $this->artisan('preventrack:cerrar-jornadas')
            ->expectsOutput('Jornadas cerradas automáticamente: 0')
            ->assertSuccessful();

        $this->assertNull($jornada->fresh()->hora_fin);
    }

    #[TestDox('Termina la comida que pasó de 40 minutos y la jornada sigue abierta')]
    public function test_termina_comida_vencida(): void
    {
        $jornada = $this->crearJornada($this->crearPreventista(), '2026-11-23 13:00:00', [
            'hora_inicio_comida' => '2026-11-23 19:00:00',
        ]);

        $this->artisan('preventrack:cerrar-jornadas')->assertSuccessful();

        $jornada->refresh();
        $this->assertSame('2026-11-23 19:40:00', $jornada->hora_fin_comida);
        $this->assertNull($jornada->hora_fin);
    }

    #[TestDox('Cierra las jornadas vencidas de varios preventistas en una sola ejecución')]
    public function test_cierra_varias(): void
    {
        $a = $this->crearJornada($this->crearPreventista(), '2026-11-22 14:49:00');
        $b = $this->crearJornada($this->crearPreventista(), '2026-11-22 14:52:00');
        $c = $this->crearJornada($this->crearPreventista(), '2026-11-23 15:00:00');

        $this->artisan('preventrack:cerrar-jornadas')
            ->expectsOutput('Jornadas cerradas automáticamente: 2')
            ->assertSuccessful();

        $this->assertSame('2026-11-22 23:49:00', $a->fresh()->hora_fin);
        $this->assertSame('2026-11-22 23:52:00', $b->fresh()->hora_fin);
        $this->assertNull($c->fresh()->hora_fin);
    }

    #[TestDox('El comando está programado cada 5 minutos')]
    public function test_esta_programado(): void
    {
        $evento = collect(app(Schedule::class)->events())
            ->first(fn ($e) => str_contains($e->command ?? '', 'preventrack:cerrar-jornadas'));

        $this->assertNotNull($evento);
        $this->assertSame('*/5 * * * *', $evento->expression);
    }
}
