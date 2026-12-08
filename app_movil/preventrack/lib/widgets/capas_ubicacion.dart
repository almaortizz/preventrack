import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import '../config/app_theme.dart';
import '../services/trayecto_service.dart';

// Ubicación del preventista en los mapas de ruta (visitas y entregas):
// punto con su círculo de precisión, trayecto recorrido del día y botón
// "Seguirme". Lo comparten las dos pantallas de mapa.

/// Sigue el GPS mientras el mapa está abierto, graba el trayecto mientras la
/// ruta está iniciada y mueve el mapa con el preventista si "Seguirme" está
/// activado.
class SeguimientoUbicacion extends ChangeNotifier {
  SeguimientoUbicacion(this._mapa);

  final MapController _mapa;
  StreamSubscription<Position>? _suscripcion;

  /// Última lectura del GPS (null si aún no hay)
  Position? ultima;

  /// Trayecto de hoy (puntos guardados en el celular)
  List<LatLng> trayecto = [];

  /// true: el mapa se mueve con el preventista
  bool siguiendo = false;

  /// true: la ruta está iniciada y se graba el trayecto
  bool grabando = false;

  LatLng? get posicion =>
      ultima == null ? null : LatLng(ultima!.latitude, ultima!.longitude);

  /// Empieza a seguir el GPS (al abrir el mapa)
  Future<void> iniciar() async {
    trayecto = await TrayectoService.delDia();
    notifyListeners();
    if (kIsWeb) return;

    try {
      if (!await Geolocator.isLocationServiceEnabled()) return;
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.denied ||
          permiso == LocationPermission.deniedForever) {
        return;
      }
      _suscripcion = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 10, // cada 10 metros
        ),
      ).listen(_alMoverse);
    } catch (_) {
      // Sin GPS el mapa funciona igual, solo sin el punto
    }
  }

  Future<void> _alMoverse(Position lectura) async {
    ultima = lectura;
    if (grabando) await _grabar(lectura);
    if (siguiendo) _centrar();
    notifyListeners();
  }

  Future<void> _grabar(Position lectura) async {
    final guardado = await TrayectoService.agregar(
      lectura.latitude,
      lectura.longitude,
      precision: lectura.accuracy,
    );
    if (guardado) {
      trayecto = [...trayecto, LatLng(lectura.latitude, lectura.longitude)];
    }
  }

  /// Al iniciar la ruta: graba desde la posición actual y sigue al preventista
  Future<void> empezarGrabacion(Position inicio) async {
    ultima = inicio;
    grabando = true;
    await _grabar(inicio);
    seguir();
  }

  /// Al finalizar la ruta: deja de grabar (el punto y el trayecto se quedan)
  void detenerGrabacion() {
    grabando = false;
    notifyListeners();
  }

  /// Botón "Seguirme": centra el mapa en el preventista y lo sigue
  void seguir() {
    siguiendo = true;
    _centrar();
    notifyListeners();
  }

  /// El preventista movió el mapa con el dedo: el mapa se queda donde lo dejó
  void dejarDeSeguir() {
    if (!siguiendo) return;
    siguiendo = false;
    notifyListeners();
  }

  void _centrar() {
    final punto = posicion;
    if (punto == null) return;
    try {
      _mapa.move(punto, _mapa.camera.zoom);
    } catch (_) {
      // El mapa aún no se dibuja: se centrará en la siguiente lectura
    }
  }

  @override
  void dispose() {
    _suscripcion?.cancel();
    super.dispose();
  }
}

/// Línea del trayecto recorrido (va debajo de las paradas)
Widget capaTrayecto(SeguimientoUbicacion seguimiento) {
  final puntos = [
    ...seguimiento.trayecto,
    if (seguimiento.grabando && seguimiento.posicion != null)
      seguimiento.posicion!,
  ];
  if (puntos.length < 2) return const SizedBox.shrink();
  return PolylineLayer(
    polylines: [
      Polyline(points: puntos, strokeWidth: 5, color: AppColors.secondary),
    ],
  );
}

/// Punto de ubicación con su círculo de precisión (va encima de todo)
List<Widget> capasPosicion(SeguimientoUbicacion seguimiento) {
  final punto = seguimiento.posicion;
  if (punto == null) return const [];
  final precision = (seguimiento.ultima?.accuracy ?? 0).clamp(5, 500);
  return [
    CircleLayer(
      circles: [
        CircleMarker(
          point: punto,
          radius: precision.toDouble(),
          useRadiusInMeter: true,
          color: AppColors.secondary.withValues(alpha: 0.15),
          borderColor: AppColors.secondary.withValues(alpha: 0.4),
          borderStrokeWidth: 1,
        ),
      ],
    ),
    MarkerLayer(
      markers: [
        Marker(
          point: punto,
          width: 22,
          height: 22,
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.secondary,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.white, width: 3),
            ),
          ),
        ),
      ],
    ),
  ];
}

/// Botón "Seguirme": relleno azul cuando está activado, con borde cuando no
class BotonSeguirme extends StatelessWidget {
  const BotonSeguirme({super.key, required this.seguimiento});

  final SeguimientoUbicacion seguimiento;

  @override
  Widget build(BuildContext context) {
    final activo = seguimiento.siguiendo;
    return Material(
      color: activo ? AppColors.primary : AppColors.white,
      shape: StadiumBorder(
        side: BorderSide(color: AppColors.primary, width: activo ? 0 : 1.5),
      ),
      elevation: 2,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: seguimiento.posicion == null ? null : seguimiento.seguir,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.my_location,
                size: 18,
                color: activo ? AppColors.white : AppColors.primary,
              ),
              const SizedBox(width: 6),
              Text(
                'Seguirme',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: activo ? AppColors.white : AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Parada de la ruta para calcular cuál sigue
typedef ParadaMapa = ({int numero, LatLng punto, bool pendiente});

/// Primera parada pendiente (en el orden de la ruta) y su distancia en línea
/// recta desde [actual] (null si no se conoce la ubicación).
({int numero, double? metros})? siguienteParada(
  List<ParadaMapa> paradas,
  LatLng? actual,
) {
  for (final parada in paradas) {
    if (!parada.pendiente) continue;
    final metros = actual == null
        ? null
        : const Distance().as(LengthUnit.Meter, actual, parada.punto);
    return (numero: parada.numero, metros: metros);
  }
  return null;
}

/// "Siguiente: parada 3 · 350 m en línea recta"
String textoSiguienteParada(({int numero, double? metros}) siguiente) {
  final metros = siguiente.metros;
  if (metros == null) return 'Siguiente: parada ${siguiente.numero}';
  final distancia = metros >= 1000
      ? '${(metros / 1000).toStringAsFixed(1)} km'
      : '${(metros / 10).round() * 10} m';
  return 'Siguiente: parada ${siguiente.numero} · $distancia en línea recta';
}

/// Recuadro con la siguiente parada (arriba del mapa)
class RecuadroSiguienteParada extends StatelessWidget {
  const RecuadroSiguienteParada({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      elevation: 2,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Text(
          texto,
          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
