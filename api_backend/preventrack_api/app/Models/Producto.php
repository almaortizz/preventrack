<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Producto extends Model
{
    protected $fillable = [
        'codigo', 'nombre', 'descripcion', 'categoria_id',
        'precio_venta', 'precio_2', 'precio_3', 'costo', 'imagen', 'stock', 'estado',
    ];

    // Precio según el tipo elegido (1, 2 o 3). Si el producto no tiene
    // definido ese precio, se usa el Precio 1 (precio_venta).
    public function precioSegunTipo(?int $tipo): float
    {
        $precio = match ($tipo) {
            2 => $this->precio_2,
            3 => $this->precio_3,
            default => $this->precio_venta,
        };

        return (float) ($precio ?? $this->precio_venta);
    }

    public function categoria()
    {
        return $this->belongsTo(Categoria::class, 'categoria_id');
    }

    public function detalleVentas()
    {
        return $this->hasMany(DetalleVenta::class, 'producto_id');
    }
}
