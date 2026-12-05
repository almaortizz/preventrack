// Entorno aislado para las pruebas de la app:
// - Base SQLite EN MEMORIA (en la PC), nunca la base del celular.
// - Almacenamiento local (SharedPreferences) simulado con datos ficticios.
// - API simulada: ninguna petición sale a la red ni llega a la API real.
// ignore_for_file: implementation_imports, depend_on_referenced_packages
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:preventrack/services/database_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common/src/mixin/import_mixin.dart'
    show buildDatabaseFactory, SqfliteInvokeHandler;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// ─────────────────────────────────────────────────────────────
//  Base de datos en memoria
// ─────────────────────────────────────────────────────────────

/// Fábrica de bases de sqflite (SQLite de la PC, sin celular) que abre
/// SIEMPRE una base en memoria, sin importar el archivo que pida la app
/// (preventrack_offline.db), y con una carpeta de bases ficticia: no se crea
/// ningún archivo.
///
/// Nota: sqflite solo acepta fábricas creadas con su función
/// `buildDatabaseFactory`, que no se exporta de forma pública; por eso se
/// importa desde `sqflite_common` (solo en las pruebas).
final DatabaseFactory fabricaEnMemoria = buildDatabaseFactory(
  tag: 'pruebas-en-memoria',
  invokeMethod: (String metodo, [Object? argumentos]) {
    if (metodo == 'getDatabasesPath') {
      return Future<dynamic>.value('/base-en-memoria');
    }
    if (argumentos is Map && argumentos.containsKey('path')) {
      argumentos = {...argumentos, 'path': inMemoryDatabasePath};
    }
    return (databaseFactoryFfiNoIsolate as SqfliteInvokeHandler)
        .invokeMethod<dynamic>(metodo, argumentos);
  },
);

bool _baseLista = false;

/// Prepara el entorno de una prueba: base en memoria vacía y almacenamiento
/// local simulado con [valores].
Future<void> prepararPrueba({Map<String, Object> valores = const {}}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (!_baseLista) {
    sqfliteFfiInit();
    databaseFactory = fabricaEnMemoria;
    _baseLista = true;
  }
  SharedPreferences.setMockInitialValues(valores);

  // Candado: la base abierta debe estar en memoria (SQLite reporta el
  // archivo vacío para una base en memoria)
  final db = await DatabaseService.database;
  final bases = await db.rawQuery('PRAGMA database_list');
  final archivo = bases.firstWhere((b) => b['name'] == 'main')['file'];
  expect(
    archivo,
    anyOf(isNull, isEmpty),
    reason: 'Las pruebas solo pueden usar una base en memoria',
  );
  await DatabaseService.limpiarTodo();
}

/// Datos de sesión ficticios de un usuario (token y usuario guardados)
Map<String, Object> sesionDe(int id, {int rol = 2}) => {
  'token': 'token-de-prueba-$id',
  'usuario': jsonEncode({
    'id': id,
    'nombre': 'Usuario $id',
    'rol_id': rol,
    'terminos_aceptados': 1,
  }),
};

/// Cambia el usuario con sesión sin borrar el resto del almacenamiento
/// (como cuando otra persona inicia sesión en el mismo celular)
Future<void> cambiarSesionA(int id, {int rol = 2}) async {
  final prefs = await SharedPreferences.getInstance();
  final sesion = sesionDe(id, rol: rol);
  await prefs.setString('token', sesion['token'] as String);
  await prefs.setString('usuario', sesion['usuario'] as String);
}

/// Fecha y hora local con el formato en que la API envía las horas
String horaApi(DateTime fecha) {
  String dos(int n) => n.toString().padLeft(2, '0');
  return '${fecha.year}-${dos(fecha.month)}-${dos(fecha.day)} '
      '${dos(fecha.hour)}:${dos(fecha.minute)}:${dos(fecha.second)}';
}

// ─────────────────────────────────────────────────────────────
//  API simulada
// ─────────────────────────────────────────────────────────────

/// API simulada. Responde solo las rutas registradas en [respuestas]
/// ('GET jornadas/actual' → (cuerpo, código)); las demás, 404. Con
/// [sinConexion] = true, toda petición falla como si no hubiera señal.
class ApiSimulada {
  ApiSimulada({
    this.sinConexion = false,
    Map<String, (Object?, int)>? respuestas,
  }) : respuestas = respuestas ?? {};

  bool sinConexion;
  final Map<String, (Object?, int)> respuestas;
  final List<http.Request> peticiones = [];

  /// Peticiones de un método ('POST', 'GET'…), como "POST ventas"
  List<String> enviadas(String metodo) => peticiones
      .where((p) => p.method == metodo)
      .map((p) => '${p.method} ${_ruta(p)}')
      .toList();

  static String _ruta(http.Request p) {
    final ruta = p.url.path;
    final i = ruta.indexOf('/api/');
    return i >= 0 ? ruta.substring(i + 5) : ruta;
  }

  MockClient get cliente => MockClient((peticion) async {
    peticiones.add(peticion);
    if (sinConexion) {
      throw http.ClientException('Sin conexión (simulado)', peticion.url);
    }
    final respuesta = respuestas['${peticion.method} ${_ruta(peticion)}'];
    final (cuerpo, codigo) =
        respuesta ?? ({'message': 'Ruta no simulada'}, 404);
    return http.Response.bytes(
      utf8.encode(jsonEncode(cuerpo)),
      codigo,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });

  /// Ejecuta [cuerpo] con esta API simulada en lugar de la red
  Future<T> usar<T>(Future<T> Function() cuerpo) =>
      http.runWithClient(cuerpo, () => cliente);
}
