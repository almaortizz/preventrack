import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:preventrack/services/print_service.dart';
import 'package:preventrack/services/whatsapp_service.dart';

void main() {
  const folio = 'P2-26-0153';

  // Pedido como lo arma la app: 2 focos de $50 y 1 extensión de $40,
  // con $10 de descuento (total $130)
  Map<String, dynamic> pedido() => {
    'numero_orden': folio,
    'total': 130,
    'descuento': 10,
    'created_at': '2026-11-23T18:30:00.000Z',
    'detalle': [
      {
        'cantidad': 2,
        'precio_unitario': 50,
        'producto': {'nombre': 'Foco LED'},
      },
      {
        'cantidad': 1,
        'precio_unitario': 40,
        'producto': {'nombre': 'Extensión'},
      },
    ],
  };

  group('Ticket del pedido (envío por WhatsApp)', () {
    test('El ticket incluye el folio del pedido', () {
      final ticket = WhatsappService.armarMensaje(
        pedido(),
        clienteNombre: 'Tienda Lupita',
      );

      expect(ticket, contains('Remisión: $folio'));
    });

    test('El ticket incluye el cliente y quién lo atendió', () {
      final ticket = WhatsappService.armarMensaje(
        pedido(),
        clienteNombre: 'Tienda Lupita',
        preventistaNombre: 'Ana López',
      );

      expect(ticket, contains('Cliente: Tienda Lupita'));
      expect(ticket, contains('Atendió: Ana López'));
    });

    test(
      'El ticket incluye cada producto con su cantidad, precio e importe',
      () {
        final ticket = WhatsappService.armarMensaje(
          pedido(),
          clienteNombre: 'Tienda Lupita',
        );

        expect(ticket, contains(r'• 2 x Foco LED ($50.00) = $100.00'));
        expect(ticket, contains(r'• 1 x Extensión ($40.00) = $40.00'));
      },
    );

    test('El ticket incluye el subtotal, el descuento y el total', () {
      final ticket = WhatsappService.armarMensaje(
        pedido(),
        clienteNombre: 'Tienda Lupita',
      );

      expect(ticket, contains(r'Subtotal: $140.00'));
      expect(ticket, contains(r'Descuento: -$10.00'));
      expect(ticket, contains(r'*Total: $130.00*'));
    });

    test('Sin descuento no muestra subtotal ni descuento', () {
      final sinDescuento = {...pedido(), 'descuento': 0, 'total': 140};

      final ticket = WhatsappService.armarMensaje(
        sinDescuento,
        clienteNombre: 'Tienda Lupita',
      );

      expect(ticket, isNot(contains('Descuento')));
      expect(ticket, contains(r'*Total: $140.00*'));
    });
  });

  group('Ticket impreso (comandos ESC/POS para la impresora de 58 mm)', () {
    setUpAll(TestWidgetsFlutterBinding.ensureInitialized);

    // El mismo pedido, con el cliente como lo envía la API
    Map<String, dynamic> pedidoConCliente() => {
      ...pedido(),
      'domicilio': {
        'cliente': {'nombre_negocio': 'Tienda Lupita'},
      },
    };

    /// Arma el ticket y regresa su texto (los comandos de formato quedan
    /// como caracteres sueltos; el texto impreso se conserva)
    Future<String> textoDelTicket(Map<String, dynamic> venta) async {
      final bytes = await PrintService.armarTicket(
        venta: venta,
        preventistaNombre: 'Ana Lopez',
      );
      expect(bytes, isNotEmpty);
      return latin1.decode(bytes, allowInvalid: true);
    }

    test('El ticket impreso incluye el folio del pedido', () async {
      final texto = await textoDelTicket(pedidoConCliente());

      expect(texto, contains('# Remision:'));
      expect(texto, contains(folio));
    });

    test(
      'El ticket impreso incluye el nombre del cliente y del preventista',
      () async {
        final texto = await textoDelTicket(pedidoConCliente());

        expect(texto, contains('CLIENTE'));
        expect(texto, contains('Tienda Lupita'));
        expect(texto, contains('Ana Lopez'));
      },
    );

    test('El ticket impreso incluye el subtotal, el descuento, el total y las '
        'unidades', () async {
      final texto = await textoDelTicket(pedidoConCliente());

      expect(texto, contains(r'$140.00')); // subtotal
      expect(texto, contains(r'$10.00')); // descuento
      expect(texto, contains('TOTAL:'));
      expect(texto, contains(r'$130.00')); // total
      expect(texto, contains('3 unidades'));
    });

    test('El ticket impreso ya no incluye la línea de IVA', () async {
      final texto = await textoDelTicket(pedidoConCliente());

      expect(texto, isNot(contains('IVA')));
    });

    test('El ticket impreso incluye el día de entrega (sin acentos para la '
        'impresora)', () async {
      final texto = await textoDelTicket({
        ...pedidoConCliente(),
        'fecha_entrega_programada': '2026-12-02',
      });

      expect(texto, contains('Entrega:'));
      expect(texto, contains('Miercoles 02/12/2026'));
    });

    test(
      'Sin día de entrega, el ticket impreso no muestra esa línea',
      () async {
        final texto = await textoDelTicket(pedidoConCliente());

        expect(texto, isNot(contains('Entrega:')));
      },
    );

    test(
      'Un nombre de preventista largo pasa completo a la línea de abajo',
      () async {
        final bytes = await PrintService.armarTicket(
          venta: pedidoConCliente(),
          preventistaNombre: 'María Guadalupe Hernández',
        );
        final texto = latin1.decode(bytes, allowInvalid: true);

        expect(texto, contains('Preventista:'));
        expect(texto, contains('Maria Guadalupe Hernandez'));
      },
    );
  });

  group('Ticket por WhatsApp: día de entrega', () {
    test('El mensaje incluye el día de entrega', () {
      final ticket = WhatsappService.armarMensaje({
        ...pedido(),
        'fecha_entrega_programada': '2026-12-03',
      }, clienteNombre: 'Tienda Lupita');

      expect(ticket, contains('*Entrega: Jueves 03/12/2026*'));
    });
  });
}
