import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/services/auth_service.dart';
import 'package:preventrack/services/database_service.dart';
import 'package:preventrack/services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/entorno_de_prueba.dart';

void main() {
  // Preventista A (id 5) y preventista B (id 8) en el mismo celular
  const a = 5;
  const b = 8;

  setUp(() => prepararPrueba(valores: sesionDe(a)));

  Future<void> guardarPedidoEnCola(String folio, int vendedor) =>
      DatabaseService.guardarOperacionPendiente(
        tipo: 'crear_pedido',
        endpoint: 'ventas',
        metodo: 'POST',
        body: {
          'numero_orden': folio,
          'preventista_vendedor_id': vendedor,
          'cliente_nombre_local': 'Tienda de prueba',
          'total_local': 150,
          'fecha_fin_creacion': DateTime.now().toIso8601String(),
        },
      );

  Future<List<Map<String, Object?>>> todaLaCola() async =>
      (await DatabaseService.database).query('operaciones_pendientes');

  group('Cola de operaciones pendientes por usuario (celular compartido)', () {
    test('Cada operación queda asociada al usuario que la registró', () async {
      await guardarPedidoEnCola('P5-26-0001', a);

      final cola = await todaLaCola();
      expect(cola, hasLength(1));
      expect(cola.single['usuario_id'], a);
    });

    test('Otro usuario no ve, no cuenta ni tiene "Por enviar" las operaciones '
        'del anterior', () async {
      await guardarPedidoEnCola('P5-26-0001', a);

      await cambiarSesionA(b);

      expect(await DatabaseService.obtenerOperacionesPendientes(), isEmpty);
      expect(await DatabaseService.contarOperacionesPendientes(), 0);
      expect(await DatabaseService.obtenerPedidosEnCola(), isEmpty);
      // La operación de A sigue guardada en el celular
      expect(await todaLaCola(), hasLength(1));
    });

    test('Al sincronizar con la sesión de B no se envía nada de A', () async {
      await guardarPedidoEnCola('P5-26-0001', a);
      await cambiarSesionA(b);
      final api = ApiSimulada(
        respuestas: {
          'POST ventas': ({'id': 1}, 201),
        },
      );

      await api.usar(SyncService.subirPendientes);

      expect(api.enviadas('POST'), isEmpty);
      expect(await todaLaCola(), hasLength(1));
    });

    test('Cuando A vuelve a iniciar sesión, su operación se envía y sale de la '
        'cola', () async {
      await guardarPedidoEnCola('P5-26-0001', a);
      await cambiarSesionA(b);
      await cambiarSesionA(a);
      final api = ApiSimulada(
        respuestas: {
          'POST ventas': ({'id': 1}, 201),
        },
      );

      final resultado = await api.usar(SyncService.subirPendientes);

      expect(api.enviadas('POST'), ['POST ventas']);
      expect(resultado['subidas'], 1);
      expect(await todaLaCola(), isEmpty);
    });

    test('Las operaciones antiguas sin usuario (antes de la actualización) se '
        'tratan como del usuario con sesión', () async {
      final db = await DatabaseService.database;
      await db.insert('operaciones_pendientes', {
        'tipo': 'jornada',
        'endpoint': 'jornadas/registrar',
        'metodo': 'POST',
        'body': jsonEncode({'evento': 'iniciar'}),
        'fecha_creacion': DateTime.now().toIso8601String(),
        'usuario_id': null,
      });

      await cambiarSesionA(b);

      expect(await DatabaseService.contarOperacionesPendientes(), 1);
    });

    test(
      'Los pedidos rechazados por folio solo los ve y descarta su dueño',
      () async {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'pedidos_rechazados',
          jsonEncode([
            {
              'pedido': {
                'numero_orden': 'P8-26-0001',
                'preventista_vendedor_id': b,
              },
              'motivo': 'Folio repetido',
            },
            {
              'pedido': {
                'numero_orden': 'P5-26-0001',
                'preventista_vendedor_id': a,
              },
              'motivo': 'Folio repetido',
            },
          ]),
        );

        // A solo ve el suyo
        final deA = await SyncService.obtenerPedidosRechazados();
        expect(deA.map((c) => c['pedido']['numero_orden']), ['P5-26-0001']);

        // A descarta "su primero": se borra el de A, no el de B
        await SyncService.descartarPedidoRechazado(0);
        expect(await SyncService.obtenerPedidosRechazados(), isEmpty);

        await cambiarSesionA(b);
        final deB = await SyncService.obtenerPedidosRechazados();
        expect(deB.map((c) => c['pedido']['numero_orden']), ['P8-26-0001']);
      },
    );

    test('Al iniciar sesión otro usuario se borran la ruta, las entregas y la '
        'jornada guardadas del anterior, y se conserva la cola', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('ultimo_usuario_id', a);
      await prefs.setString('jornada_actual', jsonEncode({'hora_inicio': 'x'}));
      await DatabaseService.guardarRutaDelDia({'id': 1, 'paradas': []});
      await DatabaseService.guardarEntregas([
        {'id': 1},
      ]);
      await guardarPedidoEnCola('P5-26-0001', a);

      final api = ApiSimulada(
        respuestas: {
          'POST login': (
            {
              'token': 'token-de-b',
              'usuario': {'id': b, 'nombre': 'B', 'rol_id': 2},
            },
            200,
          ),
        },
      );
      final resultado = await api.usar(
        () => AuthService().login('preventista_b', 'clave'),
      );

      expect(resultado['success'], isTrue);
      expect(await DatabaseService.obtenerRutaDelDia(), isNull);
      expect(await DatabaseService.obtenerEntregas(), isEmpty);
      expect(prefs.getString('jornada_actual'), isNull);
      expect(prefs.getInt('ultimo_usuario_id'), b);
      expect(await todaLaCola(), hasLength(1));
    });

    test('Si vuelve a entrar el mismo usuario, no se borra nada', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('ultimo_usuario_id', a);
      await prefs.setString('jornada_actual', jsonEncode({'hora_inicio': 'x'}));
      await DatabaseService.guardarRutaDelDia({'id': 1, 'paradas': []});
      await DatabaseService.guardarEntregas([
        {'id': 1},
      ]);

      final api = ApiSimulada(
        respuestas: {
          'POST login': (
            {
              'token': 'token-de-a',
              'usuario': {'id': a, 'nombre': 'A', 'rol_id': 2},
            },
            200,
          ),
        },
      );
      await api.usar(() => AuthService().login('preventista_a', 'clave'));

      expect(await DatabaseService.obtenerRutaDelDia(), isNotNull);
      expect(await DatabaseService.obtenerEntregas(), hasLength(1));
      expect(prefs.getString('jornada_actual'), isNotNull);
    });
  });
}
