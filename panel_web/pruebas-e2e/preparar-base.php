<?php
// Prepara la BASE DE PRUEBA de las pruebas con Selenium (no la de desarrollo):
// un archivo SQLite propio (api_backend/preventrack_api/database/pruebas_e2e.sqlite)
// que se borra y se vuelve a crear con las migraciones y datos ficticios.
//
// Uso (lo llama ejecutar.mjs):  php preparar-base.php <marca>
// <marca> es un texto aleatorio que se guarda en el administrador de prueba,
// para que después se compruebe que la API de prueba usa ESTA base.

$api = realpath(__DIR__ . '/../../api_backend/preventrack_api');
$baseDePrueba = $api . DIRECTORY_SEPARATOR . 'database' . DIRECTORY_SEPARATOR . 'pruebas_e2e.sqlite';
$marca = $argv[1] ?? 'sin-marca';

// Configuración ANTES de arrancar Laravel: base SQLite de prueba y sin usar la
// configuración en caché de esta PC (que apunta a la base de desarrollo)
$entorno = [
    'APP_ENV' => 'testing',
    'DB_CONNECTION' => 'sqlite',
    'DB_DATABASE' => $baseDePrueba,
    'DB_URL' => '',
    'APP_CONFIG_CACHE' => $api . '/bootstrap/cache/config.pruebas-e2e.php',
    'APP_ROUTES_CACHE' => $api . '/bootstrap/cache/routes.pruebas-e2e.php',
    'CACHE_STORE' => 'array',
    'SESSION_DRIVER' => 'array',
    'QUEUE_CONNECTION' => 'sync',
];
foreach ($entorno as $clave => $valor) {
    putenv("{$clave}={$valor}");
    $_ENV[$clave] = $valor;
    $_SERVER[$clave] = $valor;
}

if (!file_exists($baseDePrueba)) {
    touch($baseDePrueba);
}

require $api . '/vendor/autoload.php';
$app = require $api . '/bootstrap/app.php';
$app->make(Illuminate\Contracts\Console\Kernel::class)->bootstrap();

// Candado: solo se continúa si la conexión es el archivo SQLite de prueba
$conexion = config('database.default');
$archivo = config("database.connections.{$conexion}.database");
if ($conexion !== 'sqlite' || realpath((string) $archivo) !== realpath($baseDePrueba)) {
    fwrite(STDERR, "DETENIDO: la base no es la de prueba ({$conexion}: {$archivo}). No se tocó nada.\n");
    exit(1);
}

// Borrar y recrear todas las tablas en la base de prueba
Illuminate\Support\Facades\Artisan::call('migrate:fresh', ['--force' => true]);

use App\Models\Categoria;
use App\Models\Cliente;
use App\Models\Domicilio;
use App\Models\Producto;
use App\Models\Usuario;
use App\Models\Venta;
use Illuminate\Support\Facades\Hash;

$contrasena = Hash::make('Prueba#2026');

// Usuarios ficticios
$admin = Usuario::create([
    'nombre' => 'Admin E2E',
    'apellidos' => $marca, // marca de esta ejecución (la revisa ejecutar.mjs)
    'usuario' => 'admin_e2e',
    'password' => $contrasena,
    'rol_id' => 1,
    'estado' => 'activo',
    'terminos_aceptados' => true,
]);
$preventista = Usuario::create([
    'nombre' => 'Preventista',
    'apellidos' => 'E2E',
    'usuario' => 'prev_e2e',
    'password' => $contrasena,
    'rol_id' => 2,
    'estado' => 'activo',
    'terminos_aceptados' => true,
]);

// Catálogo ficticio
$categoria = Categoria::create(['nombre' => 'Ferretería E2E', 'estado' => 'activo']);
$producto = Producto::create([
    'codigo' => 'E2E-001',
    'nombre' => 'Martillo E2E',
    'categoria_id' => $categoria->id,
    'precio_venta' => 120,
    'costo' => 80,
    'stock' => 10,
    'estado' => 'activo',
]);

// Cliente ficticio con su domicilio (centro de Puebla)
$cliente = Cliente::create([
    'folio' => 'CLI-E2E-0001',
    'nombre_negocio' => 'Tienda Prueba E2E',
    'propietario' => 'Dueño Ficticio',
    'telefono' => '2220000000',
    'zona' => 'Centro',
    'estado' => 'activo',
]);
$domicilio = Domicilio::create([
    'cliente_id' => $cliente->id,
    'direccion' => 'Calle Ficticia 123',
    'latitud' => 19.0414,
    'longitud' => -98.2063,
    'es_principal' => true,
    'estado' => 'activo',
]);

// Pedido pendiente ficticio (para la prueba de cancelación)
$venta = Venta::create([
    'numero_orden' => 'PED-E2E-0001',
    'domicilio_id' => $domicilio->id,
    'preventista_vendedor_id' => $preventista->id,
    'fecha_hora' => now(),
    'fecha_entrega_programada' => now()->addDay()->toDateString(),
    'total' => 240,
    'estado' => 'pendiente',
]);
$venta->detalle()->create([
    'producto_id' => $producto->id,
    'cantidad' => 2,
    'precio_unitario' => 120,
    'subtotal' => 240,
]);

echo "Base de prueba lista: {$baseDePrueba}\n";
