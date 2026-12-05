import 'dart:convert';

import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'database_service.dart';

/// Trayecto recorrido por el preventista durante el día, guardado solo en su
/// celular (no se envía a la API). Se dibuja en los mapas de ruta.
///
/// - Un trayecto por usuario y por fecha (celular compartido: cada quien ve
///   el suyo; al día siguiente empieza en blanco).
/// - Solo se agrega un punto si se movió al menos [distanciaMinimaMetros]
///   desde el anterior y si el GPS es suficientemente preciso, para no dibujar
///   saltos falsos cuando la señal es mala.
class TrayectoService {
  static const distanciaMinimaMetros = 10.0;
  static const precisionMaximaMetros = 50.0;
  static const maximoPuntos = 2000;

  static const _prefijo = 'trayecto_';
  static const _distancia = Distance();

  static String _clave(int usuarioId, DateTime dia) =>
      '$_prefijo${usuarioId}_${dia.year}-'
      '${dia.month.toString().padLeft(2, '0')}-'
      '${dia.day.toString().padLeft(2, '0')}';

  /// Puntos del trayecto de hoy del usuario con sesión
  static Future<List<LatLng>> delDia({DateTime? ahora}) async {
    final usuarioId = await DatabaseService.usuarioActualId();
    if (usuarioId == null) return [];
    final prefs = await SharedPreferences.getInstance();
    final texto = prefs.getString(_clave(usuarioId, ahora ?? DateTime.now()));
    if (texto == null) return [];
    try {
      return (jsonDecode(texto) as List<dynamic>).map((p) {
        final par = p as List<dynamic>;
        return LatLng((par[0] as num).toDouble(), (par[1] as num).toDouble());
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Agrega un punto al trayecto de hoy. Regresa true si se guardó.
  static Future<bool> agregar(
    double latitud,
    double longitud, {
    double? precision,
    DateTime? ahora,
  }) async {
    if (precision != null && precision > precisionMaximaMetros) return false;
    final usuarioId = await DatabaseService.usuarioActualId();
    if (usuarioId == null) return false;

    final dia = ahora ?? DateTime.now();
    final clave = _clave(usuarioId, dia);
    final puntos = await delDia(ahora: dia);
    final nuevo = LatLng(latitud, longitud);

    if (puntos.isNotEmpty &&
        _distancia.as(LengthUnit.Meter, puntos.last, nuevo) <
            distanciaMinimaMetros) {
      return false;
    }

    puntos.add(nuevo);
    if (puntos.length > maximoPuntos) {
      puntos.removeRange(0, puntos.length - maximoPuntos);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      clave,
      jsonEncode([
        for (final p in puntos)
          [
            double.parse(p.latitude.toStringAsFixed(6)),
            double.parse(p.longitude.toStringAsFixed(6)),
          ],
      ]),
    );

    // Los trayectos de días anteriores de este usuario ya no se usan
    for (final otra in prefs.getKeys().toList()) {
      if (otra.startsWith('$_prefijo${usuarioId}_') && otra != clave) {
        await prefs.remove(otra);
      }
    }
    return true;
  }

  /// Celular compartido: al entrar otro usuario se borran los trayectos
  /// guardados en el celular
  static Future<void> borrarTodos() async {
    final prefs = await SharedPreferences.getInstance();
    for (final clave in prefs.getKeys().toList()) {
      if (clave.startsWith(_prefijo)) await prefs.remove(clave);
    }
  }
}
