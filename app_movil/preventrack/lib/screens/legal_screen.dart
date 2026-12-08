import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';

class LegalScreen extends StatefulWidget {
  const LegalScreen({super.key});

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen>
    with SingleTickerProviderStateMixin {
  bool _avisoAceptado = false;
  bool _terminosAceptados = false;
  bool _isLoading = false;
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _aceptarTerminos() async {
    setState(() => _isLoading = true);

    try {
      // Por ApiService: si la sesión ya no es válida (401), manda al login
      final result = await ApiService().post('usuarios/aceptar-terminos');

      if (result['statusCode'] == 200 && mounted) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        await auth.aceptarTerminosLocal();
        Navigator.pushReplacementNamed(context, '/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error al aceptar los términos. Intenta de nuevo.'),
          ),
        );
      }
    }

    setState(() => _isLoading = false);
  }

  // Mismo texto que el panel web (panel_web/src/components/Footer.jsx)
  String get _avisoPrivacidad {
    return 'Aviso de privacidad de Preventrack\n\n'
        'Responsable. Distribuidora Bella Luz, con domicilio en Calle 95 Oriente '
        '#1015-2, Colonia Granjas Ejidales San Isidro, Puebla, Pue., es responsable '
        'del tratamiento de los datos personales que se recaban mediante la '
        'aplicación móvil y el panel web Preventrack, conforme a la Ley Federal de '
        'Protección de Datos Personales en Posesión de los Particulares, publicada '
        'en el Diario Oficial de la Federación el 20 de marzo de 2025.\n\n'
        '1. Datos personales que se recaban\n'
        '• De los usuarios (preventistas y administradores): nombre y apellidos, '
        'edad, teléfono, dirección, nombre de usuario y contraseña (guardada '
        'cifrada), información de la jornada laboral y datos de ubicación.\n'
        '• De los clientes: nombre del negocio, propietario, razón social y RFC '
        '(si aplica), teléfono, zona, y dirección y ubicación de cada domicilio.\n\n'
        '2. Ubicación del preventista\n'
        'Mientras la jornada laboral está iniciada, la aplicación envía la '
        'ubicación del celular cada 90 segundos; en el servidor solo se conserva '
        'la última ubicación recibida. También se registra la ubicación al iniciar '
        'y terminar la jornada, al levantar pedidos y al registrar visitas y '
        'entregas. Fuera de la jornada, la aplicación no envía la ubicación y no '
        'funciona en segundo plano.\n\n'
        '3. Finalidades\n'
        'Los datos se utilizan para: gestionar clientes, rutas, pedidos y '
        'entregas; registrar la jornada laboral; mostrar al administrador la '
        'ubicación de los preventistas durante la jornada; calcular la distancia '
        'entre el lugar del registro y el domicilio del cliente; prevenir '
        'registros irregulares; calcular cuotas y comisiones, y enviar al cliente '
        'el ticket de su pedido por WhatsApp o impreso. Todas estas finalidades '
        'son necesarias para la operación del sistema. Los datos no se utilizan '
        'con fines publicitarios ni de mercadotecnia.\n\n'
        '4. Servicios de terceros\n'
        'Los datos se almacenan en un servidor de Oracle Cloud ubicado en México. '
        'Para mostrar mapas, buscar direcciones y trazar rutas, la aplicación '
        'envía coordenadas o direcciones a los servicios de OpenStreetMap, '
        'Nominatim y OSRM, sin datos que identifiquen a la persona. El envío de '
        'tickets por WhatsApp se realiza desde el celular del preventista. No se '
        'venden ni se transfieren datos personales a otras personas.\n\n'
        '5. Medidas de seguridad\n'
        'La comunicación entre la aplicación, el panel y el servidor se realiza '
        'mediante una conexión cifrada (HTTPS); las contraseñas se guardan '
        'cifradas, y cada usuario solo accede a las funciones y datos que '
        'corresponden a su rol.\n\n'
        '6. Derechos ARCO\n'
        'Usted puede acceder a sus datos, rectificarlos, cancelarlos u oponerse a '
        'su tratamiento, así como revocar su consentimiento, mediante una '
        'solicitud al correo angelo13467@gmail.com.\n\n'
        '7. Cambios al aviso\n'
        'Cualquier cambio a este aviso se dará a conocer en la aplicación y en el '
        'panel web.\n\n'
        'Fecha de última actualización: diciembre de 2026.';
  }

  String get _terminosCondiciones {
    return 'Términos y condiciones de uso\n\n'
        'Al utilizar Preventrack, usted acepta los siguientes términos y '
        'condiciones. En este documento, "la Empresa" se refiere a Distribuidora '
        'Bella Luz.\n\n'
        '1. Uso de la aplicación. Preventrack es un sistema de preventa y '
        'distribución comercial para uso exclusivo del personal autorizado por la '
        'Empresa.\n\n'
        '2. Cuenta de usuario. Cada usuario recibe credenciales únicas de acceso y '
        'es responsable de mantenerlas en confidencialidad. No está permitido '
        'compartir cuentas. La Empresa puede bloquear una cuenta en cualquier '
        'momento; al hacerlo, se cierran las sesiones activas.\n\n'
        '3. Obligaciones del usuario. Utilizar la aplicación únicamente para fines '
        'laborales autorizados, mantener actualizada su información, reportar '
        'cualquier uso no autorizado de su cuenta y no intentar acceder a '
        'funciones o datos que no correspondan a su rol.\n\n'
        '4. Ubicación. La aplicación registra la ubicación del celular cada 90 '
        'segundos mientras la jornada laboral está iniciada, así como al iniciar '
        'y terminar la jornada, al levantar pedidos y al registrar visitas y '
        'entregas. El registro de la ubicación es un requisito para operar el '
        'sistema. Los detalles se describen en el aviso de privacidad.\n\n'
        '5. Uso del sistema. Queda prohibido copiar, modificar o distribuir la '
        'aplicación o su contenido sin autorización de la Empresa.\n\n'
        '6. Limitación de responsabilidad. La Empresa no será responsable por '
        'interrupciones del servicio, pérdida de datos por fallas técnicas o uso '
        'indebido de la aplicación por parte del usuario.\n\n'
        '7. Jornada laboral. El registro de la jornada en la aplicación tiene '
        'validez como control de asistencia, y el usuario es responsable de '
        'registrar correctamente su inicio y fin. Si una jornada no se finaliza, '
        'el sistema la cierra automáticamente a las 9 horas de iniciada.\n\n'
        '8. Modificaciones. La Empresa puede modificar estos términos; los '
        'cambios entrarán en vigor al publicarse en la aplicación.\n\n'
        'Fecha de última actualización: diciembre de 2026.';
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final nombre = auth.usuario?['nombre'] ?? 'U';
    final inicial = nombre[0].toUpperCase();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Centro Legal'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.secondary,
              child: Text(
                inicial,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 16,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Subtitulo
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            color: AppColors.background,
            child: Text(
              'Revisa y acepta los lineamientos de uso y privacidad',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary.withValues(alpha: 0.6),
              ),
            ),
          ),

          // Tabs
          Container(
            color: AppColors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textPrimary.withValues(
                alpha: 0.5,
              ),
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.normal,
                fontSize: 14,
              ),
              indicatorColor: AppColors.primary,
              indicatorWeight: 3,
              tabs: const [
                Tab(text: 'Aviso de Privacidad'),
                Tab(text: 'Términos y Condiciones'),
              ],
            ),
          ),

          // Contenido de tabs
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildContenidoLegal(_avisoPrivacidad),
                _buildContenidoLegal(_terminosCondiciones),
              ],
            ),
          ),

          // Checkboxes y boton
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
                GestureDetector(
                  onTap: () => setState(() => _avisoAceptado = !_avisoAceptado),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _avisoAceptado,
                          onChanged: (v) =>
                              setState(() => _avisoAceptado = v ?? false),
                          activeColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          side: BorderSide(
                            color: AppColors.textPrimary.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'He leído y acepto el Aviso de Privacidad',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () =>
                      setState(() => _terminosAceptados = !_terminosAceptados),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: Checkbox(
                          value: _terminosAceptados,
                          onChanged: (v) =>
                              setState(() => _terminosAceptados = v ?? false),
                          activeColor: AppColors.primary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                          side: BorderSide(
                            color: AppColors.textPrimary.withValues(alpha: 0.3),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'He leído y acepto los Términos y Condiciones',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed:
                        (_avisoAceptado && _terminosAceptados && !_isLoading)
                        ? _aceptarTerminos
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: (_avisoAceptado && _terminosAceptados)
                          ? AppColors.primary
                          : AppColors.primary.withValues(alpha: 0.3),
                      disabledBackgroundColor: AppColors.primary.withValues(
                        alpha: 0.3,
                      ),
                      disabledForegroundColor: AppColors.white.withValues(
                        alpha: 0.7,
                      ),
                    ),
                    child: _isLoading
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(
                              color: AppColors.white,
                              strokeWidth: 2.5,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('CONTINUAR'),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward, size: 18),
                            ],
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

  Widget _buildContenidoLegal(String texto) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 14,
          height: 1.7,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}
