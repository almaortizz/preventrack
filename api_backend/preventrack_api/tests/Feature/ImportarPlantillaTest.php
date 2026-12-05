<?php

namespace Tests\Feature;

use App\Models\Cliente;
use App\Models\Cuota;
use App\Models\Domicilio;
use App\Models\Empresa;
use App\Models\Producto;
use App\Models\Ruta;
use App\Models\Usuario;
use Illuminate\Foundation\Testing\RefreshDatabase;
use PhpOffice\PhpSpreadsheet\Spreadsheet;
use PhpOffice\PhpSpreadsheet\Writer\Xlsx;
use PHPUnit\Framework\Attributes\TestDox;
use Tests\Concerns\CreaDatosDePrueba;
use Tests\TestCase;

#[TestDox('Carga de la plantilla de Excel (datos de prueba o reales)')]
class ImportarPlantillaTest extends TestCase
{
    use RefreshDatabase, CreaDatosDePrueba;

    private string $archivo;

    protected function setUp(): void
    {
        parent::setUp();
        $this->archivo = tempnam(sys_get_temp_dir(), 'plantilla') . '.xlsx';
    }

    protected function tearDown(): void
    {
        @unlink($this->archivo);
        parent::tearDown();
    }

    /** Plantilla pequeña con la misma forma que la real (fila 4 = ejemplo) */
    private function hojas(): array
    {
        return [
            'Empresa' => ['B4' => 'Distribuidora de Prueba', 'B5' => 'Tecali de Herrera, Puebla', 'B6' => '2220000000'],
            'Categorías' => [
                ['Ejemplo', 'no se carga'],
                ['Abarrotes', 'Productos básicos'],
                ['Limpieza', null],
            ],
            'Productos' => [
                ['EJ-1', 'Ejemplo', 'Abarrotes', 1, null, 1],
                ['PRB-001', 'Arroz 1 kg', 'Abarrotes', 50, 'Bolsa', 32.5],
                ['PRB-002', 'Jabón', 'limpieza', 20, null, 18],
            ],
            'Clientes' => [
                ['EJ', 'Ejemplo', null, null, null, null, null, 'x', null],
                ['C001', 'Tienda Uno', 'Ana', null, null, '222 111 2233', 'Centro', 'Calle 1', 'Tecali'],
                ['C002', 'Tienda Dos', null, null, null, null, 'Centro', 'Calle 2', 'Tecali'],
            ],
            'Domicilios adicionales' => [
                ['EJ', 'x', null],
                ['C002', 'Bodega, Calle 3', 'Tecali'],
            ],
            'Usuarios' => [
                ['Ejemplo', 'Ejemplo', 'Preventista', null, null],
                ['Admin', 'Prueba', 'Administrador', null, null],
                ['Preventista', 'Uno Prueba', 'Preventista', null, null],
                ['Preventista', 'Dos Prueba', 'Preventista', null, null],
            ],
            'Cuotas' => [
                ['Ejemplo', 1, 1],
                ['Preventista Uno Prueba', 3000, 150],
                ['Preventista Dos Prueba', 3000, 150],
            ],
            'Rutas' => [
                ['Ejemplo', 'Lunes', 'EJ', 1],
                ['Preventista Uno Prueba', 'Lunes', 'C002', 2],
                ['Preventista Uno Prueba', 'Lunes', 'C001', 1],
                ['Preventista Uno Prueba', 'Martes', 'C001', 1],
                ['Preventista Dos Prueba', 'Miércoles', 'C002', 1],
            ],
        ];
    }

    private function escribir(array $hojas): void
    {
        $libro = new Spreadsheet();
        $libro->removeSheetByIndex(0);
        foreach ($hojas as $nombre => $contenido) {
            $hoja = $libro->createSheet();
            $hoja->setTitle($nombre);
            if ($nombre === 'Empresa') {
                foreach ($contenido as $celda => $valor) {
                    $hoja->setCellValue($celda, $valor);
                }
                continue;
            }
            $hoja->fromArray($contenido, null, 'A4', true);
        }
        (new Xlsx($libro))->save($this->archivo);
    }

    private function importar(string $lunes = '2026-12-07')
    {
        return $this->artisan('preventrack:importar-plantilla', [
            'archivo' => $this->archivo,
            '--lunes' => $lunes,
        ]);
    }

    #[TestDox('Carga todo y omite la fila 4 de ejemplo')]
    public function test_carga_todo_y_omite_el_ejemplo(): void
    {
        $this->escribir($this->hojas());

        $this->importar()->assertSuccessful();

        $this->assertSame('Distribuidora de Prueba', Empresa::first()->nombre);
        $this->assertSame(2, Producto::count());
        $this->assertSame(['PRB-001', 'PRB-002'], Producto::orderBy('codigo')->pluck('codigo')->all());
        $this->assertSame(['CLI001', 'CLI002'], Cliente::orderBy('folio')->pluck('folio')->all());
        $this->assertSame('2221112233', Cliente::where('folio', 'CLI001')->value('telefono'));
        // Dos principales y uno adicional, sin coordenadas (se capturan en el panel)
        $this->assertSame(3, Domicilio::count());
        $this->assertSame(0, Domicilio::whereNotNull('latitud')->count());
        $this->assertSame(3, Usuario::count());
    }

    #[TestDox('Crea los usuarios admin.prueba, preventista1 y preventista2 con contraseña temporal segura')]
    public function test_crea_usuarios_con_contrasena_temporal(): void
    {
        $this->escribir($this->hojas());

        $this->importar()->assertSuccessful();

        $this->assertSame(['admin.prueba', 'preventista1', 'preventista2'],
            Usuario::orderBy('id')->pluck('usuario')->all());
        $this->assertSame(1, Usuario::where('usuario', 'admin.prueba')->value('rol_id'));

        // La contraseña no se guarda en texto y cumple la regla del panel
        $hash = Usuario::where('usuario', 'preventista1')->value('password');
        $this->assertNotSame('', $hash);
        $this->assertTrue(str_starts_with($hash, '$2y$'));
    }

    #[TestDox('Las cuotas son de lunes a sábado de la semana indicada')]
    public function test_cuotas_de_la_semana(): void
    {
        $this->escribir($this->hojas());

        $this->importar()->assertSuccessful();

        $cuota = Cuota::first();
        $this->assertSame(2, Cuota::count());
        $this->assertSame('2026-12-07', substr($cuota->fecha_inicio_semana, 0, 10));
        $this->assertSame('2026-12-12', substr($cuota->fecha_fin_semana, 0, 10));
        $this->assertEquals(3000, $cuota->monto_objetivo);
    }

    #[TestDox('Crea una ruta por preventista y día, con la fecha real y el orden de visita')]
    public function test_rutas_por_dia(): void
    {
        $this->escribir($this->hojas());

        $this->importar()->assertSuccessful();

        $uno = Usuario::where('usuario', 'preventista1')->value('id');
        $this->assertSame(3, Ruta::count());

        $lunes = Ruta::where('usuario_id', $uno)->whereDate('fecha', '2026-12-07')->firstOrFail();
        $paradas = $lunes->detalle()->orderBy('orden_visita')->with('domicilio.cliente')->get();
        $this->assertSame(['Tienda Uno', 'Tienda Dos'],
            $paradas->map(fn ($p) => $p->domicilio->cliente->nombre_negocio)->all());
        $this->assertSame('planeada', $lunes->estado);

        $this->assertTrue(Ruta::where('usuario_id', $uno)->whereDate('fecha', '2026-12-08')->exists());
        $this->assertTrue(Ruta::whereDate('fecha', '2026-12-09')->exists());
    }

    #[TestDox('Con un error en la plantilla no guarda nada y dice la hoja y la fila')]
    public function test_con_errores_no_guarda_nada(): void
    {
        $hojas = $this->hojas();
        $hojas['Productos'][2][2] = 'Bebidas';          // categoría que no existe
        $hojas['Rutas'][1][2] = 'C999';                 // cliente que no existe
        $this->escribir($hojas);

        $this->importar()
            ->expectsOutputToContain('Hoja Productos, fila 6')
            ->expectsOutputToContain('Hoja Rutas, fila 5')
            ->assertFailed();

        $this->assertSame(0, Producto::count());
        $this->assertSame(0, Usuario::count());
    }

    #[TestDox('No carga si la base ya tiene datos (para no duplicar)')]
    public function test_no_carga_si_ya_hay_datos(): void
    {
        $this->crearPreventista();
        $this->escribir($this->hojas());

        $this->importar()
            ->expectsOutputToContain('La base ya tiene datos')
            ->assertFailed();

        $this->assertSame(0, Producto::count());
    }

    #[TestDox('Exige que la fecha indicada sea un lunes')]
    public function test_exige_un_lunes(): void
    {
        $this->escribir($this->hojas());

        $this->importar('2026-12-08')->assertFailed();

        $this->assertSame(0, Usuario::count());
    }
}
