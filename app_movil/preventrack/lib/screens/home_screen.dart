import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/app_theme.dart';
import '../providers/auth_provider.dart';
import '../services/jornada_service.dart';
import '../services/sync_service.dart';
import '../services/ubicacion_service.dart';
import '../widgets/barra_navegacion_flotante.dart';
import '../widgets/confirmar_cerrar_sesion.dart';
import 'dashboard_screen.dart';
import 'dashboard_admin_screen.dart';
import 'clientes_screen.dart';
import 'pedidos_screen.dart';
import 'entregas_screen.dart';
import 'jornada_screen.dart';
import 'monitoreo_screen.dart';
import 'perfil_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  // Mientras la app está abierta (en cualquier pantalla), cada 90 s se
  // intenta subir lo que quedó en la cola sin conexión. Con la app cerrada
  // no se sube nada (la app no trabaja en segundo plano).
  static const _intervaloSincronizacion = Duration(seconds: 90);
  Timer? _timerSincronizacion;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _reanudarUbicacionSiHayJornadaActiva();
    _timerSincronizacion = Timer.periodic(
      _intervaloSincronizacion,
      (_) => SyncService.subirSiHayPendientes(),
    );
  }

  @override
  void dispose() {
    _timerSincronizacion?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Al volver a la app (desde segundo plano) se revisa la jornada: si
  // cumplió el límite de horas se cierra y se detiene el envío de ubicación
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _reanudarUbicacionSiHayJornadaActiva();
      // Al volver a la app se intenta subir lo pendiente
      SyncService.subirSiHayPendientes();
    }
  }

  // Si la persona cierra y vuelve a abrir la app mientras ya tenía una
  // jornada en curso, esto reactiva el reporte de ubicación en vivo
  // sin que tenga que volver a entrar a la pantalla de Jornada Laboral.
  Future<void> _reanudarUbicacionSiHayJornadaActiva() async {
    try {
      // Solo la jornada de quien inició sesión (incluye la iniciada sin
      // conexión)
      if (await JornadaService.tieneJornadaActiva()) {
        UbicacionService.instancia.iniciar();
      }
    } catch (_) {
      // Si falla, no pasa nada grave: se reintentará la próxima vez
      // que se abra la pantalla de Jornada Laboral.
    }
  }

  bool _esAdmin(AuthProvider auth) {
    return auth.usuario?['rol_id'] == 1;
  }

  List<Widget> _getScreens(bool admin) {
    if (admin) {
      return [
        DashboardAdminScreen(
          onVerPedidos: () => setState(() => _selectedIndex = 2),
        ),
        ClientesScreen(),
        PedidosScreen(),
        EntregasScreen(),
      ];
    }
    return [
      DashboardScreen(onVerPedidos: () => setState(() => _selectedIndex = 2)),
      ClientesScreen(),
      PedidosScreen(),
      EntregasScreen(),
    ];
  }

  final List<String> _titles = const [
    'Preventrack',
    'Clientes',
    'Pedidos',
    'Entregas',
  ];

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final nombre = auth.usuario?['nombre'] ?? 'U';
    final inicial = nombre[0].toUpperCase();
    final admin = _esAdmin(auth);
    final screens = _getScreens(admin);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          _titles[_selectedIndex],
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: AppColors.primary,
            fontSize: 20,
          ),
        ),
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.primary,
        elevation: 0,
        surfaceTintColor: AppColors.white,
        centerTitle: true,
        automaticallyImplyLeading: false,
        leading: Builder(
          builder: (context) => IconButton(
            icon: const Icon(Icons.menu, color: AppColors.primary),
            onPressed: () {
              Scaffold.of(context).openDrawer();
            },
          ),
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
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: AppColors.cardBorder.withValues(alpha: 0.5),
            height: 1,
          ),
        ),
      ),
      drawer: Drawer(
        backgroundColor: AppColors.white,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header del drawer
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.cardBorder.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor: AppColors.secondary,
                      child: Text(
                        inicial,
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 22,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      nombre,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          auth.usuario?['usuario'] ?? '',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary.withValues(alpha: 0.5),
                          ),
                        ),
                        if (admin) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'ADMIN',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // Opciones
              ListTile(
                leading: const Icon(
                  Icons.person_outline,
                  color: AppColors.primary,
                ),
                title: const Text('Mi perfil'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const PerfilScreen()),
                  );
                },
              ),
              // Monitoreo del equipo solo para el administrador
              if (admin)
                ListTile(
                  leading: const Icon(
                    Icons.map_outlined,
                    color: AppColors.primary,
                  ),
                  title: const Text('Monitoreo'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MonitoreoScreen(),
                      ),
                    );
                  },
                ),
              // Jornada laboral solo para colaboradores
              if (!admin)
                ListTile(
                  leading: const Icon(
                    Icons.access_time,
                    color: AppColors.primary,
                  ),
                  title: const Text('Jornada laboral'),
                  onTap: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const JornadaScreen()),
                    );
                  },
                ),
              ListTile(
                leading: const Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Centro legal'),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pushNamed(context, '/legal');
                },
              ),
              const Spacer(),
              // Cerrar sesión
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: AppColors.cardBorder.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                child: ListTile(
                  leading: const Icon(Icons.logout, color: AppColors.error),
                  title: const Text(
                    'Cerrar sesión',
                    style: TextStyle(color: AppColors.error),
                  ),
                  onTap: () async {
                    Navigator.pop(context);
                    // Con operaciones sin subir: intenta subirlas y avisa
                    if (!await confirmarCerrarSesion(context)) return;
                    if (!context.mounted) return;
                    UbicacionService.instancia.detener();
                    final authProvider = Provider.of<AuthProvider>(
                      context,
                      listen: false,
                    );
                    await authProvider.logout();
                    if (context.mounted) {
                      Navigator.pushReplacementNamed(context, '/login');
                    }
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      body: screens[_selectedIndex],
      bottomNavigationBar: BarraNavegacionFlotante(
        indice: _selectedIndex,
        onCambio: (index) => setState(() => _selectedIndex = index),
        secciones: const [
          SeccionNavegacion(
            Icons.dashboard_outlined,
            Icons.dashboard,
            'Inicio',
          ),
          SeccionNavegacion(Icons.people_outline, Icons.people, 'Clientes'),
          SeccionNavegacion(
            Icons.shopping_cart_outlined,
            Icons.shopping_cart,
            'Pedidos',
          ),
          SeccionNavegacion(
            Icons.local_shipping_outlined,
            Icons.local_shipping,
            'Entregas',
          ),
        ],
      ),
    );
  }
}
