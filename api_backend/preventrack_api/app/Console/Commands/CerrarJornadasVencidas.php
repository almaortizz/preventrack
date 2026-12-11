<?php

namespace App\Console\Commands;

use App\Models\Jornada;
use Illuminate\Console\Command;

// Cierra en el servidor, aunque nadie abra la app, las comidas que pasaron de
// su máximo (40 min) y las jornadas que pasaron de su límite (9 h), con la
// misma regla que la API y la app (Jornada::cerrarVencidasDe). Lo ejecuta el
// programador de Laravel cada 5 minutos (routes/console.php).
class CerrarJornadasVencidas extends Command
{
    protected $signature = 'preventrack:cerrar-jornadas';

    protected $description = 'Cierra las comidas y jornadas abiertas que ya pasaron de su límite';

    public function handle(): int
    {
        $usuarios = Jornada::whereNull('hora_fin')->distinct()->pluck('usuario_id');

        $cerradas = 0;
        foreach ($usuarios as $usuarioId) {
            $abiertas = Jornada::where('usuario_id', $usuarioId)->whereNull('hora_fin')->count();
            Jornada::cerrarVencidasDe($usuarioId);
            $cerradas += $abiertas - Jornada::where('usuario_id', $usuarioId)->whereNull('hora_fin')->count();
        }

        $this->info("Jornadas cerradas automáticamente: {$cerradas}");

        return self::SUCCESS;
    }
}
