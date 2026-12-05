import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/providers/auth_provider.dart';
import 'package:preventrack/services/database_service.dart';
import 'package:preventrack/services/jornada_service.dart';
import 'package:preventrack/widgets/aviso_jornada.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/entorno_de_prueba.dart';

void main() {
  const avisoSinJornada = 'Debes iniciar tu jornada laboral primero';

  /// Monta una pantalla con la sesión del usuario y ejecuta la verificación
  /// que hace la app antes de una acción de campo (pedido, cliente, visita o
  /// entrega). Regresa si la app deja continuar.
  Future<bool> verificarAntesDeAccion(
    WidgetTester tester,
    ApiSimulada api,
  ) async {
    final auth = AuthProvider();
    await tester.runAsync(() => api.usar(auth.checkSession));

    late BuildContext contexto;
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (c) {
                contexto = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      ),
    );

    final puede = await tester.runAsync(
      () => api.usar(() => requiereJornadaActiva(contexto)),
    );
    await tester.pump(); // muestra el aviso, si lo hay
    return puede!;
  }

  /// Termina la prueba dejando que el aviso (3 s) se cierre
  Future<void> cerrarAvisos(WidgetTester tester) =>
      tester.pump(const Duration(seconds: 4));

  Map<String, dynamic> jornadaIniciadaHace(int horas) => {
    'id': 1,
    'usuario_id': 5,
    'hora_inicio': horaApi(DateTime.now().subtract(Duration(hours: horas))),
    'hora_inicio_comida': null,
    'hora_fin_comida': null,
    'hora_fin': null,
  };

  ApiSimulada apiConJornada(Map<String, dynamic>? jornada) => ApiSimulada(
    respuestas: {
      'GET jornadas/actual': ({'jornada': jornada}, 200),
    },
  );

  Future<void> preparar(WidgetTester tester, {int rol = 2}) => tester
      .runAsync(() => prepararPrueba(valores: sesionDe(5, rol: rol)))
      .then((_) {});

  group('Verificación de jornada activa antes de las acciones de campo', () {
    testWidgets('Con la jornada abierta, deja continuar', (tester) async {
      await preparar(tester);

      final puede = await verificarAntesDeAccion(
        tester,
        apiConJornada(jornadaIniciadaHace(2)),
      );

      expect(puede, isTrue);
      expect(find.text(avisoSinJornada), findsNothing);
      await cerrarAvisos(tester);
    });

    testWidgets(
      'Sin jornada, no deja continuar y avisa "Debes iniciar tu jornada '
      'laboral primero"',
      (tester) async {
        await preparar(tester);

        final puede = await verificarAntesDeAccion(tester, apiConJornada(null));

        expect(puede, isFalse);
        expect(find.text(avisoSinJornada), findsOneWidget);
        await cerrarAvisos(tester);
      },
    );

    testWidgets(
      'Con la jornada vencida (9 horas), no deja continuar y explica el '
      'cierre automático',
      (tester) async {
        await preparar(tester);

        final puede = await verificarAntesDeAccion(
          tester,
          apiConJornada(jornadaIniciadaHace(10)),
        );

        expect(puede, isFalse);
        expect(
          find.text(
            '${JornadaService.mensajeCierreAutomatico} Inicia una nueva jornada.',
          ),
          findsOneWidget,
        );
        await cerrarAvisos(tester);
      },
    );

    testWidgets('Al administrador no se le pide jornada', (tester) async {
      await preparar(tester, rol: 1);
      final api = apiConJornada(null);

      final puede = await verificarAntesDeAccion(tester, api);

      expect(puede, isTrue);
      expect(api.enviadas('GET').where((p) => p.contains('jornadas')), isEmpty);
      await cerrarAvisos(tester);
    });

    testWidgets(
      'Sin conexión, con la jornada abierta guardada en el celular, deja '
      'continuar',
      (tester) async {
        await preparar(tester);
        await tester.runAsync(() async {
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
            'jornada_actual',
            jsonEncode(jornadaIniciadaHace(2)),
          );
        });

        final puede = await verificarAntesDeAccion(
          tester,
          ApiSimulada(sinConexion: true),
        );

        expect(puede, isTrue);
        await cerrarAvisos(tester);
      },
    );

    testWidgets(
      'Sin conexión, con la jornada iniciada sin conexión (en la cola), deja '
      'continuar',
      (tester) async {
        await preparar(tester);
        await tester.runAsync(
          () => DatabaseService.guardarOperacionPendiente(
            tipo: 'jornada',
            endpoint: 'jornadas/registrar',
            metodo: 'POST',
            body: {
              'evento': 'iniciar',
              'hora_local': DateTime.now()
                  .subtract(const Duration(hours: 1))
                  .toIso8601String(),
            },
          ),
        );

        final puede = await verificarAntesDeAccion(
          tester,
          ApiSimulada(sinConexion: true),
        );

        expect(puede, isTrue);
        await cerrarAvisos(tester);
      },
    );

    testWidgets(
      'Sin conexión y sin nada guardado, deja continuar (comportamiento '
      'actual)',
      (tester) async {
        await preparar(tester);

        final puede = await verificarAntesDeAccion(
          tester,
          ApiSimulada(sinConexion: true),
        );

        expect(puede, isTrue);
        expect(find.text(avisoSinJornada), findsNothing);
        await cerrarAvisos(tester);
      },
    );

    testWidgets(
      'Sin conexión, si lo guardado en el celular dice "sin jornada", no deja '
      'continuar y avisa "Debes iniciar tu jornada laboral primero"',
      (tester) async {
        await preparar(tester);
        await tester.runAsync(() async {
          final prefs = await SharedPreferences.getInstance();
          // Lo que guarda la app cuando la API responde que no hay jornada
          await prefs.setString('jornada_actual', jsonEncode(null));
        });

        final puede = await verificarAntesDeAccion(
          tester,
          ApiSimulada(sinConexion: true),
        );

        expect(puede, isFalse);
        expect(find.text(avisoSinJornada), findsOneWidget);
        await cerrarAvisos(tester);
      },
    );

    testWidgets(
      'Si con conexión la API respondió "sin jornada" (o ya la había cerrado) '
      'y después se pierde la señal, tampoco deja continuar',
      (tester) async {
        await preparar(tester);

        // 1) Con conexión: la API dice que no tiene jornada
        expect(
          await verificarAntesDeAccion(tester, apiConJornada(null)),
          isFalse,
        );
        await cerrarAvisos(tester);

        // 2) Sin señal: la app usa lo que guardó y sigue bloqueando
        final puede = await verificarAntesDeAccion(
          tester,
          ApiSimulada(sinConexion: true),
        );

        expect(puede, isFalse);
        expect(find.text(avisoSinJornada), findsOneWidget);
        await cerrarAvisos(tester);
      },
    );
  });
}
