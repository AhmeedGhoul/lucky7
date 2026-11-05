import 'package:flutter/widgets.dart' show Locale;
import 'package:dio/dio.dart';
import 'package:finbardo/core/api/app_exception.dart';
import 'package:finbardo/core/api/error_mapper.dart';
import 'package:finbardo/core/l10n/l10n.dart';
import 'package:finbardo/core/widgets/error_text.dart';
import 'package:flutter_test/flutter_test.dart';

DioException http(int status, [Object? body]) {
  final req = RequestOptions(path: '/x');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response<dynamic>(
      requestOptions: req,
      statusCode: status,
      data: body,
    ),
  );
}

Map<String, dynamic> body(
  int status,
  String message, [
  List<String>? details,
]) => {
  'statusCode': status,
  'error': 'x',
  'message': message,
  'details': ?details,
  'path': '/x',
  'timestamp': '2026-11-05T10:00:00Z',
};

void main() {
  test('maps each status to its kind and keeps the backend message', () {
    final cases = {
      400: AppErrorKind.validation,
      401: AppErrorKind.unauthorized,
      403: AppErrorKind.forbidden,
      404: AppErrorKind.notFound,
      409: AppErrorKind.conflict,
      429: AppErrorKind.rateLimited,
      500: AppErrorKind.server,
      503: AppErrorKind.server,
    };
    cases.forEach((status, kind) {
      final e = mapError(http(status, body(status, 'Person not found')));
      expect(e.kind, kind, reason: '$status');
      expect(e.statusCode, status);
      expect(e.serverMessage, status >= 500 ? isNull : 'Person not found');
    });
  });

  test('validation details are kept, generic "Validation failed" dropped', () {
    final e = mapError(
      http(
        400,
        body(400, 'Validation failed', ['amount must be a money string']),
      ),
    );
    expect(e.details, ['amount must be a money string']);
    expect(e.serverMessage, isNull);
  });

  test('network and timeout errors', () {
    final req = RequestOptions(path: '/x');
    expect(
      mapError(
        DioException(
          requestOptions: req,
          type: DioExceptionType.connectionError,
        ),
      ).kind,
      AppErrorKind.network,
    );
    expect(
      mapError(
        DioException(
          requestOptions: req,
          type: DioExceptionType.connectionTimeout,
        ),
      ).kind,
      AppErrorKind.timeout,
    );
    expect(
      mapError(
        DioException(
          requestOptions: req,
          type: DioExceptionType.receiveTimeout,
        ),
      ).kind,
      AppErrorKind.timeout,
    );
    expect(mapError(StateError('x')).kind, AppErrorKind.unknown);
  });

  test('non-JSON error bodies do not crash', () {
    expect(
      mapError(http(502, '<html>Bad gateway</html>')).kind,
      AppErrorKind.server,
    );
  });

  group('appExceptionMessage', () {
    late AppLocalizations l10n;
    setUpAll(
      () async =>
          l10n = await AppLocalizations.delegate.load(const Locale('en')),
    );

    test('prefers details, then server message, then our wording', () {
      expect(
        appExceptionMessage(
          l10n,
          const AppException(AppErrorKind.validation, details: ['a', 'b']),
        ),
        'a\nb',
      );
      expect(
        appExceptionMessage(
          l10n,
          const AppException(AppErrorKind.conflict, serverMessage: 'Duplicate'),
        ),
        'Duplicate',
      );
      expect(
        appExceptionMessage(l10n, const AppException(AppErrorKind.network)),
        l10n.errNetwork,
      );
      expect(
        appExceptionMessage(l10n, const AppException(AppErrorKind.server)),
        l10n.errServer,
      );
    });

    test('401 never echoes the raw server text', () {
      expect(
        appExceptionMessage(
          l10n,
          const AppException(
            AppErrorKind.unauthorized,
            serverMessage: 'Unauthorized',
          ),
        ),
        l10n.errUnauthorized,
      );
    });
  });
}
