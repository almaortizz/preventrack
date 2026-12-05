// Datos que se muestran en el ticket del pedido (impreso y por WhatsApp)

const _dias = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo',
];

/// "Alma Ortiz": nombre y primer apellido del usuario
String nombreConPrimerApellido(Map<String, dynamic>? usuario) {
  if (usuario == null) return '';
  final nombre = (usuario['nombre'] ?? '').toString().trim();
  final apellidos = (usuario['apellidos'] ?? '').toString().trim();
  final primerApellido = apellidos.isEmpty ? '' : apellidos.split(' ').first;
  return '$nombre $primerApellido'.trim();
}

/// Siguiente día de trabajo después de [desde] (no se entrega en domingo)
DateTime siguienteDiaHabil(DateTime desde) {
  var dia = DateTime(desde.year, desde.month, desde.day + 1);
  if (dia.weekday == DateTime.sunday) {
    dia = DateTime(dia.year, dia.month, dia.day + 1);
  }
  return dia;
}

/// "2026-12-03" (como se guarda en la API)
String fechaParaApi(DateTime fecha) =>
    '${fecha.year}-${fecha.month.toString().padLeft(2, '0')}-'
    '${fecha.day.toString().padLeft(2, '0')}';

/// "Jueves 03/12/2026" a partir de "2026-12-03" (null si no hay fecha)
String? textoFechaEntrega(Object? valor) {
  final texto = valor?.toString() ?? '';
  if (texto.length < 10) return null;
  final fecha = DateTime.tryParse(texto.substring(0, 10));
  if (fecha == null) return null;
  return '${_dias[fecha.weekday - 1]} '
      '${fecha.day.toString().padLeft(2, '0')}/'
      '${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
}
