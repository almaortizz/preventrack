<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// Día en que se entregará el pedido: lo elige el preventista al levantarlo
// (la oficina puede cambiarlo desde el panel) y aparece en el ticket.
// No confundir con fecha_entrega, que es el día en que realmente se entregó.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ventas', function (Blueprint $table) {
            $table->date('fecha_entrega_programada')->nullable()->after('fecha_hora');
        });
    }

    public function down(): void
    {
        Schema::table('ventas', function (Blueprint $table) {
            $table->dropColumn('fecha_entrega_programada');
        });
    }
};
