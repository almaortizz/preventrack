import 'package:flutter/material.dart';
import 'dart:async';
import '../config/app_theme.dart';
import '../services/jornada_service.dart';
import '../services/ubicacion_service.dart';
import '../widgets/aviso_rechazos.dart';

class JornadaScreen extends StatefulWidget {
  const JornadaScreen({super.key});

  @override
  State<JornadaScreen> createState() => _JornadaScreenState();
}

class _JornadaScreenState extends State<JornadaScreen> {
  Map<String, dynamic>? _jornada;
  bool _isLoading = true;
  bool _isProcessing = false;
  Timer? _timer;
  Duration _tiempoAcumulado = Duration.zero;

  @override
  void initState() {
    super.initState();
    _cargarJornada();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _cargarJornada() async {
    setState(() => _isLoading = true);

    // Solo la jornada de quien inició sesión; sin conexión, la guardada en
    // el celular más lo que esté en la cola
    final jornada = await JornadaService.obtenerActual();
    if (!mounted) return;
    await mostrarRechazosSincronizacion(context);
    if (!mounted) return;

    // Se cerró sola por el límite de horas o terminó la comida por su
    // máximo: se explica una vez
    final avisoCierre = await JornadaService.tomarAvisoCierre();
    final avisoComida = await JornadaService.tomarAvisoComida();
    if (!mounted) return;
    final aviso = avisoCierre ?? avisoComida;
    if (aviso != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(aviso),
          backgroundColor: AppColors.warning,
          duration: const Duration(seconds: 5),
        ),
      );
    }

    setState(() {
      _jornada = jornada;
      _isLoading = false;
    });
    _iniciarTimer();

    // El reporte de ubicación en vivo lo maneja un servicio global
    // (UbicacionService) que no depende de esta pantalla, así que
    // sigue funcionando aunque la persona navegue a otra sección
    // de la app. Aquí solo nos aseguramos de que esté encendido o
    // apagado según si hay una jornada activa.
    if (_estadoJornada == 'en_curso' || _estadoJornada == 'en_comida') {
      UbicacionService.instancia.iniciar();
    } else {
      UbicacionService.instancia.detener();
    }
  }

  // Cronómetro: solo el tiempo trabajado (se pausa durante la comida)
  void _iniciarTimer() {
    _timer?.cancel();
    if (_jornada == null || _jornada!['hora_inicio'] == null) return;

    _tiempoAcumulado = JornadaService.tiempoTrabajado(
      _jornada!,
      DateTime.now(),
    );
    _comidaRestante = JornadaService.comidaRestante(_jornada, DateTime.now());
    // Jornada finalizada (o pendiente de sincronizar): tiempo total fijo
    if (_jornada!['hora_fin'] != null) return;

    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_jornada == null) return;
      final ahora = DateTime.now();
      setState(() {
        _tiempoAcumulado = JornadaService.tiempoTrabajado(_jornada!, ahora);
        _comidaRestante = JornadaService.comidaRestante(_jornada, ahora);
      });
      // Se cumplieron los minutos de comida: se recarga para terminarla
      if (_comidaRestante == Duration.zero) {
        _timer?.cancel();
        _cargarJornada();
      }
    });
  }

  // Tiempo que le queda a la comida en curso (null si no está en comida)
  Duration? _comidaRestante;

  String get _tiempoFormateado {
    final horas = _tiempoAcumulado.inHours.toString().padLeft(2, '0');
    final minutos = (_tiempoAcumulado.inMinutes % 60).toString().padLeft(
      2,
      '0',
    );
    final segundos = (_tiempoAcumulado.inSeconds % 60).toString().padLeft(
      2,
      '0',
    );
    return '$horas:$minutos:$segundos';
  }

  String get _estadoJornada {
    if (_jornada == null) return 'no_iniciada';
    if (_jornada!['hora_fin'] != null) return 'finalizada';
    if (_jornada!['hora_inicio_comida'] != null &&
        _jornada!['hora_fin_comida'] == null)
      return 'en_comida';
    return 'en_curso';
  }

  // Registra un momento de la jornada; sin conexión queda en la cola
  Future<void> _registrar(String evento, String mensajeOk) async {
    setState(() => _isProcessing = true);
    final resultado = await JornadaService.registrar(evento);
    if (!mounted) return;

    if (resultado == ResultadoJornada.error) {
      setState(() => _isProcessing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(JornadaService.ultimoError ?? 'No se pudo registrar'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    await _cargarJornada();
    if (!mounted) return;
    setState(() => _isProcessing = false);
    final enCola = resultado == ResultadoJornada.enCola;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          enCola ? 'Sin conexión. Se enviará cuando haya conexión.' : mensajeOk,
        ),
        backgroundColor: enCola ? AppColors.warning : AppColors.success,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  Future<void> _iniciarJornada() => _registrar('iniciar', 'Jornada iniciada');

  Future<void> _iniciarComida() =>
      _registrar('iniciar_comida', 'Inicio de comida registrado');

  Future<void> _finalizarComida() =>
      _registrar('finalizar_comida', 'Fin de comida registrado');

  Future<void> _finalizarJornada() =>
      _registrar('finalizar', 'Jornada finalizada');

  void _confirmarAccion(
    String titulo,
    String mensaje,
    VoidCallback onConfirmar,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          titulo,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        content: Text(mensaje),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              onConfirmar();
            },
            child: const Text('Confirmar'),
          ),
        ],
      ),
    );
  }

  String _formatHora(String? fecha) {
    if (fecha == null) return '--:--';
    try {
      final dt = DateTime.parse(fecha);
      final hora = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      final amPm = dt.hour >= 12 ? 'PM' : 'AM';
      final hora12 = dt.hour > 12
          ? (dt.hour - 12)
          : (dt.hour == 0 ? 12 : dt.hour);
      return '${hora12.toString().padLeft(2, '0')}:$min $amPm';
    } catch (_) {
      return '--:--';
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = _estadoJornada;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Jornada laboral',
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
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Estado actual
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: estado == 'en_curso'
                                ? AppColors.success
                                : estado == 'en_comida'
                                ? AppColors.warning
                                : estado == 'no_iniciada'
                                ? Colors.grey
                                : AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          estado == 'en_curso'
                              ? 'Estado: En curso'
                              : estado == 'en_comida'
                              ? _comidaRestante != null
                                    ? 'Estado: En comida · quedan '
                                          '${(_comidaRestante!.inSeconds / 60).ceil()} min'
                                    : 'Estado: En comida'
                              : estado == 'no_iniciada'
                              ? 'Estado: No iniciada'
                              : _jornada?['cierre_automatico'] == true
                              ? 'Estado: Cerrada automáticamente '
                                    '(${JornadaService.horasCierreAutomatico} h)'
                              : 'Estado: Finalizada',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: estado == 'en_curso'
                                ? AppColors.success
                                : estado == 'en_comida'
                                ? AppColors.warning
                                : AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_jornada?['pendiente_sync'] == true ||
                      JornadaService.sinConexion) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          size: 16,
                          color: AppColors.textPrimary.withValues(alpha: 0.5),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _jornada?['pendiente_sync'] == true
                                ? 'Hay registros pendientes de sincronizar'
                                : 'Sin conexión — se muestra lo guardado en el celular',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Cronometro
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Column(
                      children: [
                        Text(
                          'TIEMPO TRABAJADO (SIN COMIDA)',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary.withValues(
                              alpha: 0.45,
                            ),
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          estado == 'no_iniciada'
                              ? '00:00:00'
                              : _tiempoFormateado,
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                            letterSpacing: 2,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Botones de accion
                  if (estado == 'no_iniciada')
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : _iniciarJornada,
                        icon: _isProcessing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Icon(Icons.play_arrow, size: 22),
                        label: Text(_isProcessing ? '' : 'Iniciar jornada'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                  if (estado == 'en_curso') ...[
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : _iniciarComida,
                        icon: const Icon(Icons.restaurant, size: 20),
                        label: const Text('Iniciar comida'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.secondary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton.icon(
                        onPressed: _isProcessing
                            ? null
                            : () => _confirmarAccion(
                                'Finalizar jornada',
                                '¿Estás seguro de finalizar tu jornada laboral?',
                                _finalizarJornada,
                              ),
                        icon: const Icon(Icons.logout, size: 18),
                        label: const Text('Finalizar jornada'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],

                  if (estado == 'en_comida')
                    SizedBox(
                      width: double.infinity,
                      height: 50,
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : _finalizarComida,
                        icon: const Icon(Icons.restaurant, size: 20),
                        label: const Text('Finalizar comida'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.warning,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                  const SizedBox(height: 20),

                  // Resumen de registros
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Resumen de registros',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary.withValues(alpha: 0.7),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  _buildRegistroItem(
                    Icons.login,
                    AppColors.primary,
                    'Inicio de jornada',
                    _jornada != null
                        ? _formatHora(_jornada!['hora_inicio'])
                        : '--:--',
                    activo:
                        _jornada != null && _jornada!['hora_inicio'] != null,
                  ),
                  _buildRegistroItem(
                    Icons.restaurant,
                    AppColors.warning,
                    'Descanso de comida',
                    _jornada != null && _jornada!['hora_inicio_comida'] != null
                        ? '${_formatHora(_jornada!['hora_inicio_comida'])} - ${_formatHora(_jornada!['hora_fin_comida'])}'
                        : '--:--',
                    activo:
                        _jornada != null &&
                        _jornada!['hora_inicio_comida'] != null,
                  ),
                  _buildRegistroItem(
                    Icons.logout,
                    AppColors.textPrimary,
                    'Fin de jornada',
                    _jornada != null
                        ? _formatHora(_jornada!['hora_fin'])
                        : '--:--',
                    activo: _jornada != null && _jornada!['hora_fin'] != null,
                  ),
                  const SizedBox(height: 16),

                  // Info inferior
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.secondary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.secondary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.info_outline,
                          color: AppColors.secondary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Tu hora de comida dura máximo '
                            '${JornadaService.minutosComida} minutos; si no la '
                            'finalizas, termina sola.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textPrimary.withValues(
                                alpha: 0.6,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildRegistroItem(
    IconData icono,
    Color color,
    String titulo,
    String hora, {
    bool activo = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activo ? color.withValues(alpha: 0.3) : AppColors.cardBorder,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: activo
                  ? color.withValues(alpha: 0.1)
                  : AppColors.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              icono,
              color: activo
                  ? color
                  : AppColors.textPrimary.withValues(alpha: 0.3),
              size: 18,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              titulo,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: activo
                    ? AppColors.textPrimary
                    : AppColors.textPrimary.withValues(alpha: 0.4),
              ),
            ),
          ),
          Text(
            hora,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: activo
                  ? AppColors.textPrimary
                  : AppColors.textPrimary.withValues(alpha: 0.3),
            ),
          ),
        ],
      ),
    );
  }
}
