import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import 'confirmacion_pedido_screen.dart';
import '../services/database_service.dart';
import '../services/folio_service.dart';
import '../services/ubicacion_service.dart';
import 'catalogo_productos_screen.dart';
import '../utils/datos_ticket.dart';

class ResumenPedidoScreen extends StatefulWidget {
  final Map<String, dynamic> cliente;
  final Map<int, Map<String, dynamic>> carrito;
  final DateTime horaInicio;
  final OrigenPedido origen;
  final int? domicilioId;
  final int? detalleRutaId;

  const ResumenPedidoScreen({
    super.key,
    required this.cliente,
    required this.carrito,
    required this.horaInicio,
    required this.origen,
    this.domicilioId,
    this.detalleRutaId,
  });

  @override
  State<ResumenPedidoScreen> createState() => _ResumenPedidoScreenState();
}

class _ResumenPedidoScreenState extends State<ResumenPedidoScreen> {
  final ApiService _api = ApiService();
  final TextEditingController _notasController = TextEditingController();
  late Map<int, Map<String, dynamic>> _carrito;
  bool _isLoading = false;
  double _descuento = 0;

  // Día de entrega: por defecto el siguiente día hábil (sin domingos)
  late DateTime _fechaEntrega = siguienteDiaHabil(DateTime.now());

  // Próximos 6 días hábiles para elegir la entrega
  List<DateTime> get _diasEntrega {
    final dias = <DateTime>[];
    var dia = DateTime.now();
    while (dias.length < 6) {
      dia = siguienteDiaHabil(dia);
      dias.add(dia);
    }
    return dias;
  }

  @override
  void initState() {
    super.initState();
    _carrito = Map.from(widget.carrito);
  }

  @override
  void dispose() {
    _notasController.dispose();
    super.dispose();
  }

  double get _subtotal {
    double total = 0;
    for (var item in _carrito.values) {
      final precio =
          double.tryParse(item['producto']['precio_venta'].toString()) ?? 0;
      total += precio * (item['cantidad'] as int);
    }
    return total;
  }

  double get _total {
    final t = _subtotal - _descuento;
    return t < 0 ? 0 : t;
  }

  int get _totalItems {
    int total = 0;
    for (var item in _carrito.values) {
      total += (item['cantidad'] as int);
    }
    return total;
  }

  void _actualizarCantidad(int id, int delta) {
    setState(() {
      if (_carrito.containsKey(id)) {
        final nuevaCant = (_carrito[id]!['cantidad'] as int) + delta;
        if (nuevaCant <= 0) {
          _carrito.remove(id);
        } else {
          _carrito[id]!['cantidad'] = nuevaCant;
        }
      }
    });
  }

  Future<void> _confirmarPedido() async {
    if (_carrito.isEmpty || _isLoading) return;

    // Domicilio exacto si viene (p. ej. la parada de la ruta);
    // si no, el primero del cliente
    int? domicilioId = widget.domicilioId;
    if (domicilioId == null) {
      final domicilios = widget.cliente['domicilios'] as List<dynamic>?;
      if (domicilios != null && domicilios.isNotEmpty) {
        domicilioId = domicilios[0]['id'];
      }
    }

    if (domicilioId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('El cliente no tiene domicilio registrado'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final usuarioId = auth.usuario?['id'];

    // Ubicación donde se levantó el pedido; si no hay GPS se envía sin ella
    final posicion = await UbicacionService.instancia.obtenerUbicacionActual();

    final productos = _carrito.values.map((item) {
      return {
        'producto_id': item['producto']['id'],
        'cantidad': item['cantidad'],
        'precio_unitario': item['producto']['precio_venta'],
      };
    }).toList();

    // Folio del celular (serie del preventista + año + consecutivo): el
    // ticket y el WhatsApp llevan el mismo número que verá la oficina, aunque
    // el pedido se haga sin conexión
    final folio = await FolioService.siguiente(usuarioId as int);
    final fechaFin = DateTime.now();

    final body = {
      'numero_orden': folio,
      'domicilio_id': domicilioId,
      'preventista_vendedor_id': usuarioId,
      'productos': productos,
      'notas': _notasController.text.isNotEmpty ? _notasController.text : null,
      'fecha_inicio_creacion': widget.horaInicio.toIso8601String(),
      'fecha_fin_creacion': fechaFin.toIso8601String(),
      'descuento': _descuento,
      'latitud_registro': posicion?.latitude,
      'longitud_registro': posicion?.longitude,
      'precision': posicion?.accuracy,
      'detalle_ruta_id': widget.detalleRutaId,
      'fecha_entrega_programada': fechaParaApi(_fechaEntrega),
      // Solo los usa la app (avisos si la API rechaza el pedido)
      'cliente_nombre_local': widget.cliente['nombre_negocio'],
      'total_local': _total,
    };

    try {
      final result = await _api.post('ventas', body: body);
      if (!mounted) return;

      // 200: la API reconoció un reintento del mismo pedido (mismo folio)
      if (result['statusCode'] == 201 || result['statusCode'] == 200) {
        final venta = result['data'];
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ConfirmacionPedidoScreen(
              venta: venta,
              cliente: widget.cliente,
              origen: widget.origen,
            ),
          ),
        );
        return;
      }

      final msg = result['data']['message'] ?? 'Error al crear el pedido';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      // Sin conexión: guardar pedido offline
      if (DatabaseService.isAvailable) {
        await DatabaseService.guardarOperacionPendiente(
          tipo: 'crear_pedido',
          endpoint: 'ventas',
          metodo: 'POST',
          body: body,
        );

        if (!mounted) return;
        // Confirmación con el pedido armado en el celular: se puede imprimir
        // y enviar por WhatsApp en el momento, con su folio
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => ConfirmacionPedidoScreen(
              venta: _ventaLocal(folio, domicilioId!, fechaFin),
              cliente: widget.cliente,
              origen: widget.origen,
              pendienteSync: true,
            ),
          ),
        );
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Error de conexión. Intenta de nuevo.')),
      );
    }

    if (mounted) setState(() => _isLoading = false);
  }

  // Pedido con la misma estructura que regresa la API (la usan el ticket
  // impreso, el WhatsApp y la confirmación). Sin id: aún no se sincroniza.
  Map<String, dynamic> _ventaLocal(
    String folio,
    int domicilioId,
    DateTime fecha,
  ) {
    return {
      'id': null,
      'numero_orden': folio,
      'estado': 'pendiente',
      'total': _total.toStringAsFixed(2),
      'descuento': _descuento.toStringAsFixed(2),
      'created_at': fecha.toUtc().toIso8601String(),
      'fecha_entrega_programada': fechaParaApi(_fechaEntrega),
      'domicilio': {'id': domicilioId, 'cliente': widget.cliente},
      'detalle': _carrito.values.map((item) {
        final precio =
            double.tryParse(item['producto']['precio_venta'].toString()) ?? 0;
        final cantidad = item['cantidad'] as int;
        return {
          'cantidad': cantidad,
          'precio_unitario': precio.toStringAsFixed(2),
          'subtotal': (precio * cantidad).toStringAsFixed(2),
          'producto': item['producto'],
        };
      }).toList(),
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Resumen del pedido',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            fontSize: 18,
          ),
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: AppColors.cardBorder.withValues(alpha: 0.5),
            height: 1,
          ),
        ),
      ),
      body: _carrito.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 56,
                    color: AppColors.textPrimary.withValues(alpha: 0.2),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'El carrito está vacío',
                    style: TextStyle(
                      color: AppColors.textPrimary.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Artículos (${_carrito.length})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Revisar cantidades',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary.withValues(
                              alpha: 0.45,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),

                        ..._carrito.entries.map(
                          (entry) => _buildItemCard(entry.key, entry.value),
                        ),

                        const SizedBox(height: 16),

                        // Día de entrega (aparece en el ticket)
                        const Text(
                          'ENTREGA PROGRAMADA',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _diasEntrega.map((dia) {
                            final elegido =
                                fechaParaApi(dia) ==
                                fechaParaApi(_fechaEntrega);
                            // "Mié 02/12"
                            final texto = textoFechaEntrega(fechaParaApi(dia))!;
                            final corto =
                                '${texto.substring(0, 3)} ${texto.split(' ').last.substring(0, 5)}';
                            return ChoiceChip(
                              label: Text(corto),
                              selected: elegido,
                              onSelected: (_) =>
                                  setState(() => _fechaEntrega = dia),
                              selectedColor: AppColors.primary,
                              labelStyle: TextStyle(
                                fontSize: 13,
                                color: elegido
                                    ? AppColors.white
                                    : AppColors.textPrimary,
                              ),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Se entregará el ${textoFechaEntrega(fechaParaApi(_fechaEntrega))}',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textPrimary.withValues(
                              alpha: 0.55,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Notas
                        const Text(
                          'NOTAS DEL PEDIDO (OPCIONAL)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _notasController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText:
                                'Ej: Entregar antes de las 10:00 AM o dejar en recepción...',
                            hintStyle: TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.35,
                              ),
                            ),
                            filled: true,
                            fillColor: AppColors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.cardBorder,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.cardBorder,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Descuento
                        const Text(
                          'DESCUENTO (OPCIONAL)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                            letterSpacing: 0.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          keyboardType: TextInputType.number,
                          onChanged: (value) {
                            setState(() {
                              _descuento = double.tryParse(value) ?? 0;
                            });
                          },
                          decoration: InputDecoration(
                            hintText: '0.00',
                            prefixText: '\$ ',
                            filled: true,
                            fillColor: AppColors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.cardBorder,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.cardBorder,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Totales
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: AppColors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Subtotal',
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textPrimary.withValues(
                                        alpha: 0.6,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '\$${_subtotal.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                              if (_descuento > 0) ...[
                                const SizedBox(height: 8),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'Descuento',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: AppColors.success.withValues(
                                          alpha: 0.8,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '-\$${_descuento.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: AppColors.success,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              const SizedBox(height: 10),
                              Container(
                                height: 1,
                                color: AppColors.cardBorder.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Total',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '\$${_total.toStringAsFixed(2)}',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    border: Border(
                      top: BorderSide(
                        color: AppColors.cardBorder.withValues(alpha: 0.5),
                      ),
                    ),
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton.icon(
                          onPressed: _isLoading ? null : _confirmarPedido,
                          icon: _isLoading
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: AppColors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : const Icon(
                                  Icons.check_circle_outline,
                                  size: 20,
                                ),
                          label: Text(_isLoading ? '' : 'Confirmar pedido'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        height: 46,
                        child: OutlinedButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back, size: 18),
                          label: const Text('Seguir comprando'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildItemCard(int id, Map<String, dynamic> item) {
    final producto = item['producto'];
    final nombre = producto['nombre'] ?? '';
    final codigo = producto['codigo'] ?? '';
    final precio = double.tryParse(producto['precio_venta'].toString()) ?? 0;
    final cantidad = item['cantidad'] as int;
    final subtotal = precio * cantidad;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.inventory_2_outlined,
              color: AppColors.textPrimary.withValues(alpha: 0.25),
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  'SKU: $codigo',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textPrimary.withValues(alpha: 0.45),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '\$${precio.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '\$${subtotal.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  _buildBotonCantidad(
                    Icons.remove,
                    () => _actualizarCantidad(id, -1),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '$cantidad',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _buildBotonCantidad(
                    Icons.add,
                    () => _actualizarCantidad(id, 1),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBotonCantidad(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16, color: AppColors.primary),
      ),
    );
  }
}
