<?php

namespace App\Console\Commands;

use App\Models\Categoria;
use App\Models\Cliente;
use App\Models\Cuota;
use App\Models\Domicilio;
use App\Models\Empresa;
use App\Models\Producto;
use App\Models\Ruta;
use App\Models\Usuario;
use App\Models\Venta;
use Carbon\Carbon;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use PhpOffice\PhpSpreadsheet\IOFactory;
use PhpOffice\PhpSpreadsheet\Spreadsheet;

/**
 * Carga la plantilla de Excel de Preventrack (datos de prueba o reales) en
 * una base vacía. Primero valida todo; si algo está mal, dice la hoja y la
 * fila y no guarda nada.
 *
 *   php artisan preventrack:importar-plantilla plantilla.xlsx --lunes=2026-12-07
 *
 * Para reemplazar los datos (p. ej. los de prueba por los reales):
 *   php artisan migrate:fresh --force   (borra TODO)
 *   php artisan preventrack:importar-plantilla plantilla_real.xlsx --lunes=AAAA-MM-DD
 */
class ImportarPlantilla extends Command
{
    protected $signature = 'preventrack:importar-plantilla
        {archivo : Ruta del archivo .xlsx de la plantilla}
        {--lunes= : Lunes de la semana de las cuotas y las rutas (AAAA-MM-DD)}';

    protected $description = 'Carga la plantilla de Excel (empresa, catálogo, clientes, usuarios, cuotas y rutas) en una base vacía';

    // En cada hoja, la fila 4 es el ejemplo; los datos empiezan en la 5
    private const PRIMERA_FILA = 5;

    private const DIAS = ['lunes' => 0, 'martes' => 1, 'miércoles' => 2, 'miercoles' => 2,
        'jueves' => 3, 'viernes' => 4, 'sábado' => 5, 'sabado' => 5];

    private array $errores = [];

    public function handle(): int
    {
        $archivo = $this->argument('archivo');
        if (!is_file($archivo)) {
            $this->error("No se encontró el archivo: {$archivo}");
            return self::FAILURE;
        }

        $lunes = $this->lunes();
        if (!$lunes) {
            return self::FAILURE;
        }

        // Solo en una base vacía, para no duplicar datos
        if (Cliente::exists() || Producto::exists() || Venta::exists() || Usuario::exists()) {
            $this->error('La base ya tiene datos. Para cargar la plantilla desde cero ejecuta primero: php artisan migrate:fresh --force (borra todo).');
            return self::FAILURE;
        }

        $libro = IOFactory::load($archivo);
        $datos = $this->leerYValidar($libro, $lunes);

        if ($this->errores) {
            $this->error('La plantilla tiene errores. No se guardó nada:');
            foreach ($this->errores as $error) {
                $this->line("  - {$error}");
            }
            return self::FAILURE;
        }

        $credenciales = DB::transaction(fn () => $this->guardar($datos, $lunes));

        $this->info('Plantilla cargada:');
        $this->table(['Dato', 'Cantidad'], [
            ['Categorías', count($datos['categorias'])],
            ['Productos', count($datos['productos'])],
            ['Clientes', count($datos['clientes'])],
            ['Domicilios adicionales', count($datos['domicilios'])],
            ['Usuarios', count($datos['usuarios'])],
            ['Cuotas', count($datos['cuotas'])],
            ['Rutas de visita', Ruta::count()],
        ]);

        $this->warn('Contraseñas temporales (se muestran SOLO esta vez; anótalas y entrégalas a cada usuario):');
        $this->table(['Nombre', 'Rol', 'Usuario', 'Contraseña temporal'], $credenciales);

        return self::SUCCESS;
    }

    private function lunes(): ?Carbon
    {
        $valor = $this->option('lunes');
        try {
            $fecha = $valor ? Carbon::createFromFormat('Y-m-d', $valor)->startOfDay() : null;
        } catch (\Throwable) {
            $fecha = null;
        }
        if (!$fecha || !$fecha->isMonday()) {
            $this->error('Indica con --lunes=AAAA-MM-DD el lunes de la semana (cuotas y rutas).');
            return null;
        }
        return $fecha;
    }

    // ─────────────────────────────────────────────────────────────
    //  Lectura y validación
    // ─────────────────────────────────────────────────────────────

    /** Filas con datos de una hoja (desde la fila 5), con su número de fila */
    private function filas(Spreadsheet $libro, string $hoja, int $columnas): array
    {
        $sheet = $libro->getSheetByName($hoja);
        if (!$sheet) {
            $this->errores[] = "Falta la hoja \"{$hoja}\".";
            return [];
        }
        $filas = [];
        for ($n = self::PRIMERA_FILA; $n <= $sheet->getHighestDataRow(); $n++) {
            $valores = [];
            for ($c = 1; $c <= $columnas; $c++) {
                $valor = $sheet->getCell([$c, $n])->getCalculatedValue();
                $valores[] = is_string($valor) ? trim($valor) : $valor;
            }
            if (collect($valores)->every(fn ($v) => $v === null || $v === '')) {
                continue;
            }
            $filas[$n] = $valores;
        }
        return $filas;
    }

    private function anotar(string $hoja, int $fila, string $mensaje): void
    {
        $this->errores[] = "Hoja {$hoja}, fila {$fila}: {$mensaje}";
    }

    private function leerYValidar(Spreadsheet $libro, Carbon $lunes): array
    {
        // Empresa (columna B, filas 4 a 6)
        $empresa = [];
        $hojaEmpresa = $libro->getSheetByName('Empresa');
        if ($hojaEmpresa) {
            $empresa = [
                'nombre' => trim((string) $hojaEmpresa->getCell('B4')->getValue()),
                'direccion' => trim((string) $hojaEmpresa->getCell('B5')->getValue()),
                'telefono' => trim((string) $hojaEmpresa->getCell('B6')->getValue()),
            ];
        }

        // Categorías (se ignoran las repetidas)
        $categorias = [];
        foreach ($this->filas($libro, 'Categorías', 2) as $n => [$nombre, $descripcion]) {
            if ($nombre === null || $nombre === '') {
                $this->anotar('Categorías', $n, 'falta el nombre.');
                continue;
            }
            $categorias[mb_strtolower($nombre)] ??= ['nombre' => $nombre, 'descripcion' => $descripcion ?: null];
        }

        // Productos
        $productos = [];
        foreach ($this->filas($libro, 'Productos', 6) as $n => [$clave, $nombre, $categoria, $existencias, $descripcion, $precio]) {
            if (!$clave) $this->anotar('Productos', $n, 'falta la clave del producto.');
            if (!$nombre) $this->anotar('Productos', $n, 'falta el nombre del producto.');
            if (!$categoria || !isset($categorias[mb_strtolower((string) $categoria)])) {
                $this->anotar('Productos', $n, "la categoría \"{$categoria}\" no está en la hoja Categorías.");
            }
            if (!is_numeric($existencias) || $existencias < 0) $this->anotar('Productos', $n, 'las existencias deben ser un número de 0 o más.');
            if (!is_numeric($precio) || $precio < 0) $this->anotar('Productos', $n, 'el precio de venta debe ser un número de 0 o más.');
            if ($clave && isset($productos[$clave])) $this->anotar('Productos', $n, "la clave {$clave} está repetida.");
            $productos[$clave] = compact('clave', 'nombre', 'categoria', 'existencias', 'descripcion', 'precio');
        }

        // Clientes (con su domicilio principal)
        $clientes = [];
        foreach ($this->filas($libro, 'Clientes', 9) as $n => [$clave, $negocio, $propietario, $razon, $rfc, $telefono, $zona, $direccion, $municipio]) {
            if (!$clave) $this->anotar('Clientes', $n, 'falta la clave del cliente.');
            if (!$negocio) $this->anotar('Clientes', $n, 'falta el nombre del negocio.');
            if (!$direccion) $this->anotar('Clientes', $n, 'falta la dirección principal.');
            $telefono = $telefono === null ? null : preg_replace('/\D/', '', (string) $telefono);
            if ($telefono && strlen($telefono) !== 10) $this->anotar('Clientes', $n, 'el teléfono debe tener 10 dígitos.');
            if ($clave && isset($clientes[$clave])) $this->anotar('Clientes', $n, "la clave {$clave} está repetida.");
            $clientes[$clave] = compact('negocio', 'propietario', 'razon', 'rfc', 'telefono', 'zona', 'direccion', 'municipio');
        }

        // Domicilios adicionales
        $domicilios = [];
        foreach ($this->filas($libro, 'Domicilios adicionales', 3) as $n => [$clave, $direccion, $municipio]) {
            if (!isset($clientes[$clave])) $this->anotar('Domicilios adicionales', $n, "el cliente \"{$clave}\" no está en la hoja Clientes.");
            if (!$direccion) $this->anotar('Domicilios adicionales', $n, 'falta la dirección.');
            $domicilios[] = compact('clave', 'direccion', 'municipio');
        }

        // Usuarios (se relacionan por su nombre completo)
        $usuarios = [];
        foreach ($this->filas($libro, 'Usuarios', 5) as $n => [$nombre, $apellidos, $rol, $telefono, $direccion]) {
            if (!$nombre || !$apellidos) $this->anotar('Usuarios', $n, 'faltan el nombre o los apellidos.');
            $rolId = match (mb_strtolower((string) $rol)) {
                'administrador' => 1,
                'preventista' => 2,
                default => null,
            };
            if (!$rolId) $this->anotar('Usuarios', $n, "el rol \"{$rol}\" debe ser Administrador o Preventista.");
            $telefono = $telefono === null ? null : preg_replace('/\D/', '', (string) $telefono);
            if ($telefono && strlen($telefono) !== 10) $this->anotar('Usuarios', $n, 'el teléfono debe tener 10 dígitos.');
            $completo = trim("{$nombre} {$apellidos}");
            if (isset($usuarios[$completo])) $this->anotar('Usuarios', $n, "\"{$completo}\" está repetido.");
            $usuarios[$completo] = compact('nombre', 'apellidos', 'rolId', 'telefono', 'direccion');
        }
        $esPreventista = fn ($nombre) => ($usuarios[$nombre]['rolId'] ?? null) === 2;

        // Cuotas
        $cuotas = [];
        foreach ($this->filas($libro, 'Cuotas', 3) as $n => [$preventista, $objetivo, $comision]) {
            if (!$esPreventista($preventista)) $this->anotar('Cuotas', $n, "\"{$preventista}\" no es un preventista de la hoja Usuarios.");
            if (!is_numeric($objetivo) || $objetivo <= 0) $this->anotar('Cuotas', $n, 'el monto objetivo debe ser mayor que 0.');
            if (!is_numeric($comision) || $comision < 0) $this->anotar('Cuotas', $n, 'la comisión debe ser un número de 0 o más.');
            $cuotas[] = compact('preventista', 'objetivo', 'comision');
        }

        // Rutas (se agrupan por preventista y día)
        $rutas = [];
        foreach ($this->filas($libro, 'Rutas', 4) as $n => [$preventista, $dia, $clave, $orden]) {
            if (!$esPreventista($preventista)) $this->anotar('Rutas', $n, "\"{$preventista}\" no es un preventista de la hoja Usuarios.");
            $desfase = self::DIAS[mb_strtolower((string) $dia)] ?? null;
            if ($desfase === null) $this->anotar('Rutas', $n, "el día \"{$dia}\" debe ser de lunes a sábado.");
            if (!isset($clientes[$clave])) $this->anotar('Rutas', $n, "el cliente \"{$clave}\" no está en la hoja Clientes.");
            if (!is_numeric($orden) || $orden < 1) $this->anotar('Rutas', $n, 'el orden de visita debe ser 1 o más.');
            if ($desfase !== null) {
                $rutas[$preventista][$desfase][] = ['clave' => $clave, 'orden' => (int) $orden];
            }
        }

        return compact('empresa', 'categorias', 'productos', 'clientes', 'domicilios', 'usuarios', 'cuotas', 'rutas');
    }

    // ─────────────────────────────────────────────────────────────
    //  Guardado (dentro de una transacción)
    // ─────────────────────────────────────────────────────────────

    private function guardar(array $datos, Carbon $lunes): array
    {
        if (array_filter($datos['empresa'])) {
            Empresa::query()->delete();
            Empresa::create($datos['empresa']);
        }

        $idCategoria = [];
        foreach ($datos['categorias'] as $clave => $cat) {
            $idCategoria[$clave] = Categoria::create($cat + ['estado' => 'activo'])->id;
        }

        foreach ($datos['productos'] as $p) {
            Producto::create([
                'codigo' => $p['clave'],
                'nombre' => $p['nombre'],
                'descripcion' => $p['descripcion'] ?: null,
                'categoria_id' => $idCategoria[mb_strtolower($p['categoria'])],
                'precio_venta' => $p['precio'],
                'costo' => 0,
                'stock' => (int) $p['existencias'],
                'estado' => 'activo',
            ]);
        }

        // Folio como lo asigna la API: CLI001, CLI002…; las coordenadas se
        // capturan después en el panel (mapa del cliente)
        $domicilioPrincipal = [];
        $consecutivo = 0;
        foreach ($datos['clientes'] as $clave => $c) {
            $cliente = Cliente::create([
                'folio' => 'CLI' . str_pad((string) ++$consecutivo, 3, '0', STR_PAD_LEFT),
                'nombre_negocio' => $c['negocio'],
                'propietario' => $c['propietario'] ?: null,
                'razon_social' => $c['razon'] ?: null,
                'rfc' => $c['rfc'] ?: null,
                'telefono' => $c['telefono'] ?: null,
                'zona' => $c['zona'] ?: null,
                'estado' => 'activo',
            ]);
            $domicilioPrincipal[$clave] = Domicilio::create([
                'cliente_id' => $cliente->id,
                'direccion' => $c['direccion'],
                'municipio' => $c['municipio'] ?: null,
                'es_principal' => true,
                'estado' => 'activo',
            ])->id;
        }

        foreach ($datos['domicilios'] as $d) {
            Domicilio::create([
                'cliente_id' => Domicilio::find($domicilioPrincipal[$d['clave']])->cliente_id,
                'direccion' => $d['direccion'],
                'municipio' => $d['municipio'] ?: null,
                'es_principal' => false,
                'estado' => 'activo',
            ]);
        }

        // Usuarios: admin.<primer apellido> y preventista1, preventista2…,
        // con contraseña temporal que cumple la regla de seguridad
        $idUsuario = [];
        $credenciales = [];
        $numeroPreventista = 0;
        foreach ($datos['usuarios'] as $completo => $u) {
            $base = $u['rolId'] === 1
                ? 'admin.' . Str::slug(Str::before($u['apellidos'] . ' ', ' '), '')
                : 'preventista' . ++$numeroPreventista;
            $usuario = $base;
            for ($i = 2; Usuario::where('usuario', $usuario)->exists(); $i++) {
                $usuario = $base . $i;
            }
            $contrasena = $this->contrasenaTemporal();

            $idUsuario[$completo] = Usuario::create([
                'nombre' => $u['nombre'],
                'apellidos' => $u['apellidos'],
                'telefono' => $u['telefono'] ?: null,
                'direccion' => $u['direccion'] ?: null,
                'usuario' => $usuario,
                'password' => Hash::make($contrasena),
                'rol_id' => $u['rolId'],
                'estado' => 'activo',
            ])->id;
            $credenciales[] = [$completo, $u['rolId'] === 1 ? 'Administrador' : 'Preventista', $usuario, $contrasena];
        }

        // Cuotas de la semana (lunes a sábado)
        foreach ($datos['cuotas'] as $c) {
            Cuota::create([
                'usuario_id' => $idUsuario[$c['preventista']],
                'fecha_inicio_semana' => $lunes->toDateString(),
                'fecha_fin_semana' => $lunes->copy()->addDays(5)->toDateString(),
                'monto_objetivo' => $c['objetivo'],
                'monto_comision' => $c['comision'],
            ]);
        }

        // Rutas de visita: una por preventista y por día, con la fecha real
        foreach ($datos['rutas'] as $preventista => $porDia) {
            foreach ($porDia as $desfase => $paradas) {
                usort($paradas, fn ($a, $b) => $a['orden'] <=> $b['orden']);
                $ruta = Ruta::create([
                    'usuario_id' => $idUsuario[$preventista],
                    'fecha' => $lunes->copy()->addDays($desfase)->toDateString(),
                    'estado' => 'planeada',
                ]);
                foreach ($paradas as $i => $parada) {
                    $ruta->detalle()->create([
                        'domicilio_id' => $domicilioPrincipal[$parada['clave']],
                        'orden_visita' => $i + 1,
                        'estado' => 'pendiente',
                    ]);
                }
            }
        }

        return $credenciales;
    }

    // Mayúscula, minúsculas, número y símbolo (regla del panel), 10 caracteres
    private function contrasenaTemporal(): string
    {
        $letras = 'abcdefghjkmnpqrstuvwxyz';
        $mayusculas = 'ABCDEFGHJKMNPQRSTUVWXYZ';
        $simbolos = '#$%&*';
        $contrasena = $mayusculas[random_int(0, 22)];
        for ($i = 0; $i < 5; $i++) {
            $contrasena .= $letras[random_int(0, 22)];
        }
        $contrasena .= random_int(100, 999) . $simbolos[random_int(0, 4)];
        return $contrasena;
    }
}
