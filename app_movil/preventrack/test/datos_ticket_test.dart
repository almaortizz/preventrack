import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/utils/datos_ticket.dart';

void main() {
  group('Datos del ticket: preventista y día de entrega', () {
    test('El preventista aparece con su nombre y primer apellido', () {
      expect(
        nombreConPrimerApellido({
          'nombre': 'Alma',
          'apellidos': 'Ortiz García',
        }),
        'Alma Ortiz',
      );
    });

    test('Sin apellidos, aparece solo el nombre', () {
      expect(
        nombreConPrimerApellido({'nombre': 'Alma', 'apellidos': ''}),
        'Alma',
      );
      expect(nombreConPrimerApellido({'nombre': 'Alma'}), 'Alma');
    });

    test('El día de entrega se escribe con el día y la fecha en número', () {
      expect(textoFechaEntrega('2026-12-03'), 'Jueves 03/12/2026');
      expect(textoFechaEntrega('2026-12-05'), 'Sábado 05/12/2026');
      expect(
        textoFechaEntrega('2026-12-03T00:00:00.000000Z'),
        'Jueves 03/12/2026',
      );
    });

    test('Sin fecha de entrega no hay texto', () {
      expect(textoFechaEntrega(null), isNull);
      expect(textoFechaEntrega(''), isNull);
    });

    test('El siguiente día hábil es el día siguiente', () {
      // Lunes 30 de noviembre → martes 1 de diciembre
      expect(
        siguienteDiaHabil(DateTime(2026, 11, 30, 18)),
        DateTime(2026, 12, 1),
      );
    });

    test(
      'Después del sábado, el siguiente día hábil es el lunes (sin domingo)',
      () {
        // Sábado 5 de diciembre → lunes 7 de diciembre
        expect(
          siguienteDiaHabil(DateTime(2026, 12, 5, 10)),
          DateTime(2026, 12, 7),
        );
      },
    );

    test('La fecha se envía a la API como AAAA-MM-DD', () {
      expect(fechaParaApi(DateTime(2026, 12, 1)), '2026-12-01');
    });
  });
}
