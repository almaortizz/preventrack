import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/services/database_service.dart';
import 'package:preventrack/services/jornada_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/entorno_de_prueba.dart';

void main() {
  setUp(() => prepararPrueba(valores: sesionDe(5)));

  /// Jornada abierta como la envía la API, iniciada hace [minutos] minutos
  Map<String, dynamic> jornadaIniciadaHace(
    int minutos, {
    int? comidaHace,
    int? finComidaHace,
  }) {
    final ahora = DateTime.now();
    String? hace(int? m) =>
        m == null ? null : horaApi(ahora.subtract(Duration(minutes: m)));
    return {
      'id': 1,
      'usuario_id': 5,
      'hora_inicio': hace(minutos),
      'hora_inicio_comida': hace(comidaHace),
      'hora_fin_comida': hace(finComidaHace),
      'hora_fin': null,
    };
  }

  const horas = 60; // minutos

  /// La API responde la jornada abierta (todavía no la ha cerrado)
  ApiSimulada apiConJornada(Map<String, dynamic>? jornada) => ApiSimulada(
    respuestas: {
      'GET jornadas/actual': ({'jornada': jornada}, 200),
    },
  );

  DateTime limiteDe(Map<String, dynamic> jornada) => DateTime.parse(
    jornada['hora_inicio'] as String,
  ).add(const Duration(hours: 9));

  DateTime finDeComida(Map<String, dynamic> jornada) => DateTime.parse(
    jornada['hora_inicio_comida'] as String,
  ).add(const Duration(minutes: 40));

  Future<List<Map<String, dynamic>>> eventosEnCola(String evento) async {
    final operaciones = await DatabaseService.obtenerOperacionesPendientes();
    return operaciones
        .map((op) => jsonDecode(op['body'] as String) as Map<String, dynamic>)
        .where((body) => body['evento'] == evento)
        .toList();
  }

  Future<void> guardarEnCelular(Map<String, dynamic> jornada) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('jornada_actual', jsonEncode(jornada));
  }

  group('Cierre automático de la jornada en el celular (9 horas)', () {
    test('Una jornada con 8 horas sigue abierta', () async {
      final actual = await apiConJornada(
        jornadaIniciadaHace(8 * horas),
      ).usar(JornadaService.obtenerActual);

      expect(actual?['hora_fin'], isNull);
      expect(await eventosEnCola('cierre_automatico'), isEmpty);
    });

    test('Con 9 horas o más se cierra: hora de fin a las 9 horas del inicio, '
        'marcada como cierre automático y sin coordenadas de fin', () async {
      final jornada = jornadaIniciadaHace(10 * horas);

      final actual = await apiConJornada(
        jornada,
      ).usar(JornadaService.obtenerActual);

      expect(DateTime.parse(actual!['hora_fin'] as String), limiteDe(jornada));
      expect(actual['cierre_automatico'], isTrue);
      expect(actual['latitud_fin'], isNull);
      expect(actual['longitud_fin'], isNull);
      expect(actual['pendiente_sync'], isTrue);
    });

    test('El cierre queda en la cola para la API, con la hora de inicio en UTC '
        '(y del usuario con sesión)', () async {
      final jornada = jornadaIniciadaHace(10 * horas);

      await apiConJornada(jornada).usar(JornadaService.obtenerActual);

      final eventos = await eventosEnCola('cierre_automatico');
      expect(eventos, hasLength(1));
      expect(
        eventos.single['hora_inicio_jornada'],
        DateTime.parse(
          jornada['hora_inicio'] as String,
        ).toUtc().toIso8601String(),
      );
      final operacion =
          (await DatabaseService.obtenerOperacionesPendientes()).single;
      expect(operacion['usuario_id'], 5);
    });

    test('Si la comida estaba abierta al cerrarse la jornada, termina a la '
        'misma hora que la jornada', () async {
      // La comida empezó 10 min antes del límite: sus 40 min pasan del cierre
      final jornada = jornadaIniciadaHace(10 * horas, comidaHace: 70);

      final actual = await apiConJornada(
        jornada,
      ).usar(JornadaService.obtenerActual);

      expect(actual!['hora_fin_comida'], actual['hora_fin']);
      expect(
        DateTime.parse(actual['hora_fin_comida'] as String),
        limiteDe(jornada),
      );
    });

    test('Si la comida ya había terminado, su hora de fin no cambia', () async {
      final jornada = jornadaIniciadaHace(
        10 * horas,
        comidaHace: 400,
        finComidaHace: 370,
      );

      final actual = await apiConJornada(
        jornada,
      ).usar(JornadaService.obtenerActual);

      expect(actual!['hora_fin_comida'], jornada['hora_fin_comida']);
      expect(actual['hora_fin'], isNot(jornada['hora_fin_comida']));
    });

    test('Sin conexión, cierra la jornada guardada en el celular', () async {
      final jornada = jornadaIniciadaHace(10 * horas);
      await guardarEnCelular(jornada);

      final actual = await ApiSimulada(
        sinConexion: true,
      ).usar(JornadaService.obtenerActual);

      expect(DateTime.parse(actual!['hora_fin'] as String), limiteDe(jornada));
      expect(actual['cierre_automatico'], isTrue);
      expect(await eventosEnCola('cierre_automatico'), hasLength(1));
    });

    test('El aviso del cierre automático se muestra una sola vez', () async {
      await apiConJornada(
        jornadaIniciadaHace(10 * horas),
      ).usar(JornadaService.obtenerActual);

      expect(
        await JornadaService.tomarAvisoCierre(),
        JornadaService.mensajeCierreAutomatico,
      );
      expect(await JornadaService.tomarAvisoCierre(), isNull);
    });

    test('La revisión de cada 90 segundos (sin consultar la API) la cierra una '
        'sola vez', () async {
      await guardarEnCelular(jornadaIniciadaHace(10 * horas));

      expect(await JornadaService.cerrarSiVencidaSinConexion(), isTrue);
      // Ya cerrada (el cierre está en la cola): no se vuelve a cerrar
      expect(await JornadaService.cerrarSiVencidaSinConexion(), isFalse);
      expect(await eventosEnCola('cierre_automatico'), hasLength(1));
    });
  });

  group('Fin de comida automático en el celular (40 minutos)', () {
    test('Una comida con 30 minutos sigue abierta y le quedan 10', () async {
      final jornada = jornadaIniciadaHace(4 * horas, comidaHace: 30);

      final actual = await apiConJornada(
        jornada,
      ).usar(JornadaService.obtenerActual);

      expect(actual!['hora_fin_comida'], isNull);
      final restante = JornadaService.comidaRestante(actual, DateTime.now())!;
      expect(restante.inMinutes, inInclusiveRange(9, 10));
      expect(await eventosEnCola('fin_comida_automatico'), isEmpty);
    });

    test('Al cumplir 40 minutos la comida termina sola, a los 40 minutos de '
        'su inicio, y la jornada sigue abierta', () async {
      final jornada = jornadaIniciadaHace(4 * horas, comidaHace: 60);

      final actual = await apiConJornada(
        jornada,
      ).usar(JornadaService.obtenerActual);

      expect(
        DateTime.parse(actual!['hora_fin_comida'] as String),
        finDeComida(jornada),
      );
      expect(actual['hora_fin'], isNull);
      expect(actual['pendiente_sync'], isTrue);
    });

    test('El fin de comida queda en la cola para la API, con la hora de inicio '
        'de la jornada en UTC', () async {
      final jornada = jornadaIniciadaHace(4 * horas, comidaHace: 60);

      await apiConJornada(jornada).usar(JornadaService.obtenerActual);

      final eventos = await eventosEnCola('fin_comida_automatico');
      expect(eventos, hasLength(1));
      expect(
        eventos.single['hora_inicio_jornada'],
        DateTime.parse(
          jornada['hora_inicio'] as String,
        ).toUtc().toIso8601String(),
      );
    });

    test('Sin conexión, termina la comida de la jornada guardada', () async {
      final jornada = jornadaIniciadaHace(4 * horas, comidaHace: 60);
      await guardarEnCelular(jornada);

      final actual = await ApiSimulada(
        sinConexion: true,
      ).usar(JornadaService.obtenerActual);

      expect(
        DateTime.parse(actual!['hora_fin_comida'] as String),
        finDeComida(jornada),
      );
    });

    test('El aviso del fin de comida se muestra una sola vez', () async {
      await apiConJornada(
        jornadaIniciadaHace(4 * horas, comidaHace: 60),
      ).usar(JornadaService.obtenerActual);

      expect(
        await JornadaService.tomarAvisoComida(),
        JornadaService.mensajeFinComida,
      );
      expect(await JornadaService.tomarAvisoComida(), isNull);
    });

    test('La revisión de cada 90 segundos termina la comida una sola vez (sin '
        'cerrar la jornada)', () async {
      await guardarEnCelular(jornadaIniciadaHace(4 * horas, comidaHace: 60));

      // false: la jornada sigue abierta (solo terminó la comida)
      expect(await JornadaService.cerrarSiVencidaSinConexion(), isFalse);
      expect(await JornadaService.cerrarSiVencidaSinConexion(), isFalse);
      expect(await eventosEnCola('fin_comida_automatico'), hasLength(1));
      expect(await eventosEnCola('cierre_automatico'), isEmpty);
    });
  });

  group('Tiempo trabajado del cronómetro (sin la comida)', () {
    final jornada = {
      'hora_inicio': '2026-12-04 08:00:00',
      'hora_inicio_comida': '2026-12-04 13:00:00',
      'hora_fin_comida': '2026-12-04 13:40:00',
      'hora_fin': null,
    };

    test(
      'Descuenta la comida: de 8:00 a 15:00 con 40 min de comida son 6:20',
      () {
        expect(
          JornadaService.tiempoTrabajado(jornada, DateTime(2026, 12, 4, 15)),
          const Duration(hours: 6, minutes: 20),
        );
      },
    );

    test('Durante la comida el cronómetro se detiene', () {
      final enComida = {...jornada, 'hora_fin_comida': null};

      expect(
        JornadaService.tiempoTrabajado(enComida, DateTime(2026, 12, 4, 13, 30)),
        const Duration(hours: 5),
      );
    });

    test('Una jornada terminada muestra su total sin la comida (8:00 a 17:00 '
        'son 8:20)', () {
      final terminada = {...jornada, 'hora_fin': '2026-12-04 17:00:00'};

      expect(
        JornadaService.tiempoTrabajado(terminada, DateTime(2026, 12, 4, 20)),
        const Duration(hours: 8, minutes: 20),
      );
    });
  });
}
