<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

// "Precio 1" es el campo precio_venta de siempre (así las ventas y reportes
// existentes siguen funcionando). Se agregan Precio 2 y Precio 3, opcionales.
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('productos', function (Blueprint $table) {
            $table->decimal('precio_2', 10, 2)->nullable()->after('precio_venta');
            $table->decimal('precio_3', 10, 2)->nullable()->after('precio_2');
        });
    }

    public function down(): void
    {
        Schema::table('productos', function (Blueprint $table) {
            $table->dropColumn(['precio_2', 'precio_3']);
        });
    }
};
