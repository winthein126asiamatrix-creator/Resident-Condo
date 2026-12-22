import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:test/core/network/api_exception.dart';

ApiException fromResponse(int status, Object? data) {
  final options = RequestOptions(path: '/parking');
  return ApiException.from(
    DioException(
      requestOptions: options,
      response: Response<dynamic>(
        requestOptions: options,
        statusCode: status,
        data: data,
      ),
      type: DioExceptionType.badResponse,
    ),
  );
}

void main() {
  test('reads a top-level REST error code and message', () {
    final error = fromResponse(409, <String, dynamic>{
      'code': 'NOT_CANCELLABLE',
      'message': 'This request is checked in.',
    });

    expect(error.statusCode, 409);
    expect(error.code, 'NOT_CANCELLABLE');
    expect(error.message, 'This request is checked in.');
    expect(error.isNotCancellable, isTrue);
  });

  test('reads a nested error code and message', () {
    final error = fromResponse(409, <String, dynamic>{
      'error': <String, dynamic>{
        'code': 'NOT_CANCELLABLE',
        'message': 'Already released.',
      },
    });

    expect(error.code, 'NOT_CANCELLABLE');
    expect(error.message, 'Already released.');
    expect(error.isNotCancellable, isTrue);
  });

  test('detects NOT_CANCELLABLE from the message when no code exists', () {
    final error = fromResponse(409, 'NOT_CANCELLABLE: already checked in');

    expect(error.code, isNull);
    expect(error.isNotCancellable, isTrue);
  });

  test('a normal validation error is not a cancellation conflict', () {
    final error = fromResponse(422, <String, dynamic>{
      'message': 'Visit duration is too long.',
    });

    expect(error.code, isNull);
    expect(error.message, 'Visit duration is too long.');
    expect(error.isNotCancellable, isFalse);
  });

  test('an HTML error page falls back to the status wording', () {
    final error = fromResponse(500, '<html>Internal error</html>');

    expect(error.message, contains('server had a problem'));
    expect(error.isNotCancellable, isFalse);
  });
}
