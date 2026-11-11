/// Build-time configuration, passed with `--dart-define`.
///
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:3000
///
/// Release builds must set it. Debug builds may leave it out: the address is then
/// chosen on the login screen (see `server_address.dart`).
abstract final class Env {
  static const String apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Throws a clear error at startup if the base URL is missing or malformed.
  static Uri requireApiBaseUrl() {
    if (apiBaseUrl.isEmpty) {
      throw StateError(
        'API_BASE_URL is not set. Run with '
        '--dart-define=API_BASE_URL=http://<your-computer-ip>:3000',
      );
    }
    final uri = Uri.tryParse(apiBaseUrl);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw StateError('API_BASE_URL is not a valid URL: $apiBaseUrl');
    }
    return uri;
  }

  /// The `--dart-define` address, or null when none was given.
  /// A malformed value still fails fast.
  static Uri? defaultApiBaseUrl() =>
      apiBaseUrl.isEmpty ? null : requireApiBaseUrl();
}
