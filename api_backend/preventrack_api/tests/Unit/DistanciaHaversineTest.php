<?php

namespace Tests\Unit;

use App\Models\RegistroGps;
use PHPUnit\Framework\Attributes\TestDox;
use PHPUnit\Framework\TestCase;

#[TestDox('Cálculo de distancia al domicilio (fórmula de Haversine)')]
class DistanciaHaversineTest extends TestCase
{
    // Domicilio con coordenadas (solo se usan latitud y longitud)
    private function domicilio(?float $latitud, ?float $longitud): object
    {
        return (object) ['latitud' => $latitud, 'longitud' => $longitud];
    }

    #[TestDox('Un grado de latitud sobre el mismo meridiano mide 111 194.93 m (R = 6 371 km)')]
    public function test_un_grado_de_latitud(): void
    {
        // Distancia conocida: R · π / 180 = 6 371 000 · 0.0174533 = 111 194.93 m
        $this->assertSame(111194.93, RegistroGps::distanciaMetros(19.0, -98.0, $this->domicilio(20.0, -98.0)));
    }

    #[TestDox('Una milésima de grado de latitud mide aproximadamente 111.19 m')]
    public function test_una_milesima_de_grado(): void
    {
        $distancia = RegistroGps::distanciaMetros(19.0414, -98.2063, $this->domicilio(19.0424, -98.2063));

        $this->assertEqualsWithDelta(111.19, $distancia, 0.01);
    }

    #[TestDox('En el mismo punto la distancia es 0 m')]
    public function test_mismo_punto(): void
    {
        $this->assertEquals(0.0, RegistroGps::distanciaMetros(19.0414, -98.2063, $this->domicilio(19.0414, -98.2063)));
    }

    #[TestDox('Sin coordenadas del preventista o del domicilio no se calcula (null)')]
    public function test_sin_coordenadas(): void
    {
        $this->assertNull(RegistroGps::distanciaMetros(null, null, $this->domicilio(19.0414, -98.2063)));
        $this->assertNull(RegistroGps::distanciaMetros(19.0414, -98.2063, $this->domicilio(null, null)));
        $this->assertNull(RegistroGps::distanciaMetros(19.0414, -98.2063, null));
    }
}
