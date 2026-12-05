<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Venta extends Model
{
    protected $fillable = [
        'numero_orden', 'domicilio_id', 'preventista_vendedor_id',
        'preventista_entrega_id', 'fecha_hora', 'fecha_entrega_programada', 'total', 'estado',
        'latitud_registro', 'longitud_registro', 'fecha_entrega',
        'hora_entrega', 'motivo_cancelacion', 'impreso',
        'fecha_impresion', 'sincronizado', 'notas',
        'fecha_inicio_creacion', 'fecha_fin_creacion', 'descuento',
    ];

    protected $casts = [
    'fecha_hora' => 'datetime',
    // Solo el día (AAAA-MM-DD), sin hora ni zona horaria
    'fecha_entrega_programada' => 'date:Y-m-d',
    'fecha_entrega' => 'date',
    'fecha_impresion' => 'datetime',
    'impreso' => 'boolean',
    'sincronizado' => 'boolean',
    'fecha_inicio_creacion' => 'datetime',
    'fecha_fin_creacion' => 'datetime',
    ];

    public function domicilio()
    {
        return $this->belongsTo(Domicilio::class, 'domicilio_id');
    }

    // Ubicación al entregar / reportar no entregado (con distancia al domicilio)
    public function registrosGps()
    {
        return $this->hasMany(RegistroGps::class, 'venta_id')->orderBy('created_at');
    }

    public function vendedor()
    {
        return $this->belongsTo(Usuario::class, 'preventista_vendedor_id');
    }

    public function repartidor()
    {
        return $this->belongsTo(Usuario::class, 'preventista_entrega_id');
    }

    public function detalle()
    {
        return $this->hasMany(DetalleVenta::class, 'venta_id');
    }

    public function visita()
    {
        return $this->hasOne(Visita::class, 'venta_id');
    }
}
