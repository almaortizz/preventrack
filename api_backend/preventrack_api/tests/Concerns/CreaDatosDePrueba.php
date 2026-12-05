<?php

namespace Tests\Concerns;

use App\Models\Categoria;
use App\Models\Cliente;
use App\Models\Domicilio;
use App\Models\Jornada;
use App\Models\Producto;
use App\Models\Usuario;
use App\Models\Venta;
use Illuminate\Support\Facades\Hash;
use Illuminate\Testing\TestResponse;

/**
 * Ayudantes para crear datos ficticios en la base de prueba (SQLite en
 * memoria) y hacer peticiones a la API con el token de un usuario.
 */
trait CreaDatosDePrueba
{
    protected const CONTRASENA = 'Prueba#2026';

    private int $consecutivo = 0;

    private function siguiente(): int
    {
        return ++$this->consecutivo;
    }

    protected function crearAdministrador(array $datos = []): Usuario
    {
        return $this->crearUsuario(1, $datos);
    }

    protected function crearPreventista(array $datos = []): Usuario
    {
        return $this->crearUsuario(2, $datos);
    }

    private function crearUsuario(int $rolId, array $datos): Usuario
    {
        $n = $this->siguiente();

        return Usuario::create(array_merge([
            'nombre' => "Usuario {$n}",
            'apellidos' => 'De Prueba',
            'usuario' => "usuario{$n}",
            'password' => Hash::make(self::CONTRASENA),
            'rol_id' => $rolId,
            'estado' => 'activo',
        ], $datos));
    }

    protected function tokenDe(Usuario $usuario): string
    {
        return $usuario->createToken('pruebas')->plainTextToken;
    }

    // Domicilio de un cliente nuevo (por defecto, en el centro de Puebla)
    protected function crearDomicilio(float $latitud = 19.0414, float $longitud = -98.2063): Domicilio
    {
        $n = $this->siguiente();
        $cliente = Cliente::create([
            'folio' => "CLI-PRUEBA-{$n}",
            'nombre_negocio' => "Tienda {$n}",
            'estado' => 'activo',
        ]);

        return Domicilio::create([
            'cliente_id' => $cliente->id,
            'direccion' => "Calle {$n}",
            'latitud' => $latitud,
            'longitud' => $longitud,
            'es_principal' => true,
            'estado' => 'activo',
        ]);
    }

    protected function crearProducto(float $precio = 100): Producto
    {
        $n = $this->siguiente();
        $categoria = Categoria::create(['nombre' => "Categoría {$n}", 'estado' => 'activo']);

        return Producto::create([
            'codigo' => "PROD-{$n}",
            'nombre' => "Producto {$n}",
            'categoria_id' => $categoria->id,
            'precio_venta' => $precio,
            'costo' => $precio / 2,
            'stock' => 10,
            'estado' => 'activo',
        ]);
    }

    protected function crearVenta(Usuario $vendedor, array $datos = []): Venta
    {
        $n = $this->siguiente();

        return Venta::create(array_merge([
            'numero_orden' => "PED-PRUEBA-{$n}",
            'domicilio_id' => $this->crearDomicilio()->id,
            'preventista_vendedor_id' => $vendedor->id,
            'fecha_hora' => now(),
            'total' => 100,
            'estado' => 'pendiente',
        ], $datos));
    }

    protected function crearJornada(Usuario $usuario, string $horaInicio, array $datos = []): Jornada
    {
        return Jornada::create(array_merge([
            'usuario_id' => $usuario->id,
            'fecha' => substr($horaInicio, 0, 10),
            'hora_inicio' => $horaInicio,
        ], $datos));
    }

    /**
     * Petición JSON a la API, con el token del usuario (o sin sesión). Antes
     * de cada petición se olvida el usuario de la anterior, para que cada una
     * se autentique solo con su propio token, como en la app.
     */
    protected function api(string $metodo, string $url, ?string $token = null, array $datos = []): TestResponse
    {
        $this->app['auth']->forgetGuards();

        $encabezados = ['Accept' => 'application/json'];
        if ($token !== null) {
            $encabezados['Authorization'] = "Bearer {$token}";
        }

        return $this->json($metodo, $url, $datos, $encabezados);
    }
}
