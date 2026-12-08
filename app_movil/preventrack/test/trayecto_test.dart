import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:preventrack/services/auth_service.dart';
import 'package:preventrack/services/trayecto_service.dart';
import 'package:preventrack/widgets/capas_ubicacion.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/entorno_de_prueba.dart';

void main() {
  // Centro de Puebla; 0.001° de latitud ≈ 111 m
  const lat = 19.0414;
  const lng = -98.2063;
  final hoy = DateTime(2026, 12, 4, 10);

  setUp(() => prepararPrueba(valores: sesionDe(5)));

  group('Trayecto recorrido del día (guardado en el celular)', () {
    test('Guarda los puntos del recorrido en orden', () async {
      await TrayectoService.agregar(lat, lng, precision: 8, ahora: hoy);
      await TrayectoService.agregar(lat + 0.001, lng, precision: 8, ahora: hoy);
      await TrayectoService.agregar(lat + 0.002, lng, precision: 8, ahora: hoy);

      final puntos = await TrayectoService.delDia(ahora: hoy);
      expect(puntos, hasLength(3));
      expect(puntos.first, const LatLng(lat, lng));
      expect(puntos.last.latitude, closeTo(lat + 0.002, 0.000001));
    });

    test('No guarda un punto a menos de 10 m del anterior', () async {
      await TrayectoService.agregar(lat, lng, precision: 8, ahora: hoy);
      // 0.00005° ≈ 5.5 m
      final guardado = await TrayectoService.agregar(
        lat + 0.00005,
        lng,
        precision: 8,
        ahora: hoy,
      );

      expect(guardado, isFalse);
      expect(await TrayectoService.delDia(ahora: hoy), hasLength(1));
    });

    test(
      'No guarda un punto con mala precisión del GPS (más de 50 m)',
      () async {
        final guardado = await TrayectoService.agregar(
          lat,
          lng,
          precision: 120,
          ahora: hoy,
        );

        expect(guardado, isFalse);
        expect(await TrayectoService.delDia(ahora: hoy), isEmpty);
      },
    );

    test('Cada día empieza en blanco y se borra el del día anterior', () async {
      final ayer = hoy.subtract(const Duration(days: 1));
      await TrayectoService.agregar(lat, lng, precision: 8, ahora: ayer);

      expect(await TrayectoService.delDia(ahora: hoy), isEmpty);

      await TrayectoService.agregar(lat, lng, precision: 8, ahora: hoy);
      expect(await TrayectoService.delDia(ahora: ayer), isEmpty);
    });

    test(
      'En un celular compartido, cada usuario ve solo su trayecto',
      () async {
        await TrayectoService.agregar(lat, lng, precision: 8, ahora: hoy);

        await cambiarSesionA(8);
        expect(await TrayectoService.delDia(ahora: hoy), isEmpty);

        await cambiarSesionA(5);
        expect(await TrayectoService.delDia(ahora: hoy), hasLength(1));
      },
    );

    test(
      'Al iniciar sesión otro usuario se borran los trayectos guardados',
      () async {
        await TrayectoService.agregar(lat, lng, precision: 8);
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('ultimo_usuario_id', 5);

        final api = ApiSimulada(
          respuestas: {
            'POST login': (
              {
                'token': 'token-de-b',
                'usuario': {'id': 8, 'nombre': 'B', 'rol_id': 2},
              },
              200,
            ),
          },
        );
        await api.usar(() => AuthService().login('preventista_b', 'clave'));

        expect(
          prefs.getKeys().where((k) => k.startsWith('trayecto_')),
          isEmpty,
        );
      },
    );
  });

  group('Siguiente parada del mapa', () {
    final paradas = <ParadaMapa>[
      (numero: 1, punto: const LatLng(lat, lng), pendiente: false),
      (numero: 2, punto: const LatLng(lat + 0.001, lng), pendiente: false),
      (numero: 3, punto: const LatLng(lat + 0.003, lng), pendiente: true),
      (numero: 4, punto: const LatLng(lat + 0.005, lng), pendiente: true),
    ];

    test('Es la primera parada pendiente en el orden de la ruta', () {
      final siguiente = siguienteParada(paradas, const LatLng(lat, lng));

      expect(siguiente!.numero, 3);
      // 0.003° de latitud en Puebla ≈ 332 m (la librería de mapas calcula
      // sobre la forma real de la Tierra, no sobre una esfera)
      expect(siguiente.metros, closeTo(332, 1));
    });

    test('El texto muestra la parada y la distancia en línea recta', () {
      expect(
        textoSiguienteParada((numero: 3, metros: 333.6)),
        'Siguiente: parada 3 · 330 m en línea recta',
      );
      expect(
        textoSiguienteParada((numero: 4, metros: 1520)),
        'Siguiente: parada 4 · 1.5 km en línea recta',
      );
    });

    test('Sin ubicación, muestra la parada sin distancia', () {
      final siguiente = siguienteParada(paradas, null);

      expect(siguiente!.metros, isNull);
      expect(textoSiguienteParada(siguiente), 'Siguiente: parada 3');
    });

    test('Si ya no quedan paradas pendientes, no hay siguiente', () {
      final atendidas = [
        for (final p in paradas)
          (numero: p.numero, punto: p.punto, pendiente: false),
      ];

      expect(siguienteParada(atendidas, const LatLng(lat, lng)), isNull);
    });
  });
}
