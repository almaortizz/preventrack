// Dirección de la API.
//
// En desarrollo (sin indicar nada) usa la API local por el túnel de
// `adb reverse`. Para el APK del servidor se indica al compilar:
//   flutter build apk --release --dart-define=API_URL=https://<dominio>/api
class ApiConfig {
  static const _desdeCompilacion = String.fromEnvironment('API_URL');

  static String get baseUrl => _desdeCompilacion.isNotEmpty
      ? _desdeCompilacion
      : 'http://127.0.0.1:8000/api';

  // Ruta base de las imágenes de productos (las sirve la API).
  static String get storageUrl => '$baseUrl/imagenes';
}
