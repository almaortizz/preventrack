import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/services/folio_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'apoyo/entorno_de_prueba.dart';

void main() {
  // Año actual con dos dígitos, como lo usa el folio (p. ej. 26)
  final anio = (DateTime.now().year % 100).toString().padLeft(2, '0');
  final anioNum = DateTime.now().year % 100;

  setUp(() => prepararPrueba(valores: sesionDe(5)));

  group('Folio del pedido (serie y folio)', () {
    test(
      'El folio tiene el formato P{preventista}-{año}-{consecutivo de 4 dígitos}',
      () async {
        final folio = await FolioService.siguiente(5);

        expect(folio, 'P5-$anio-0001');
        expect(RegExp(r'^P\d+-\d{2}-\d{4,}$').hasMatch(folio), isTrue);
      },
    );

    test('El consecutivo continúa: 0001, 0002, 0003', () async {
      expect(await FolioService.siguiente(5), 'P5-$anio-0001');
      expect(await FolioService.siguiente(5), 'P5-$anio-0002');
      expect(await FolioService.siguiente(5), 'P5-$anio-0003');
    });

    test(
      'Cada preventista lleva su propia serie y su propio consecutivo',
      () async {
        expect(await FolioService.siguiente(5), 'P5-$anio-0001');
        expect(await FolioService.siguiente(5), 'P5-$anio-0002');
        expect(await FolioService.siguiente(8), 'P8-$anio-0001');
      },
    );

    test(
      'Continúa desde el último folio que tiene la API (0153 → 0154)',
      () async {
        final api = ApiSimulada(
          respuestas: {
            'GET ventas/ultimo-folio': (
              {'usuario_id': 5, 'anio': anioNum, 'consecutivo': 153},
              200,
            ),
          },
        );

        await api.usar(FolioService.actualizarDesdeApi);

        expect(await FolioService.siguiente(5), 'P5-$anio-0154');
      },
    );

    test(
      'Si la API tiene un número menor que el del celular, no retrocede',
      () async {
        for (var i = 0; i < 10; i++) {
          await FolioService.siguiente(5); // el celular ya va en 0010
        }
        final api = ApiSimulada(
          respuestas: {
            'GET ventas/ultimo-folio': (
              {'usuario_id': 5, 'anio': anioNum, 'consecutivo': 3},
              200,
            ),
          },
        );

        await api.usar(FolioService.actualizarDesdeApi);

        expect(await FolioService.siguiente(5), 'P5-$anio-0011');
      },
    );

    test(
      'Sin conexión sigue con el consecutivo guardado en el celular',
      () async {
        await FolioService.siguiente(5);
        final api = ApiSimulada(sinConexion: true);

        await api.usar(FolioService.actualizarDesdeApi);

        expect(await FolioService.siguiente(5), 'P5-$anio-0002');
      },
    );

    test('Después de 9999 sigue con 10000 sin romper el formato', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('folio_5_$anioNum', 9999);

      final folio = await FolioService.siguiente(5);

      expect(folio, 'P5-$anio-10000');
      expect(RegExp(r'^P\d+-\d{2}-\d{4,}$').hasMatch(folio), isTrue);
    });
  });
}
