import 'package:dio/dio.dart';

import '../errors/app_failure.dart';

/// Maps a failed API call to the app's failure types. The API answers with
/// `{ statusCode, code, message, recoveryHint? }`.
AppFailure mapApiError(Object error) {
  if (error is AppFailure) return error;
  if (error is! DioException) return const UnexpectedFailure();

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return const NetworkFailure();
    default:
      break;
  }

  final response = error.response;
  if (response == null) return const NetworkFailure();
  final status = response.statusCode ?? 0;
  final data = response.data;
  final body = data is Map ? data : const <String, dynamic>{};
  final code = (body['code'] ?? body['errorCode'] ?? 'HTTP_$status').toString();
  final rawMessage = body['message'];
  final message = rawMessage is List
      ? rawMessage.join(', ')
      : (rawMessage?.toString() ?? 'Request failed ($status).');
  final hint = body['recoveryHint']?.toString();

  switch (code) {
    case 'AUCTION_CLOSED':
      return AuctionClosedFailure(
        message: message,
        recoveryHint: hint ?? 'Browse other live auctions on Nati Lotto.',
      );
    case 'PROVIDER_DECLINED':
    case 'PAYMENT_REFUNDED':
    case 'INSUFFICIENT_WALLET_BALANCE':
    case 'PAYMENT_METHOD_UNAVAILABLE':
      return PaymentFailure(message: message, code: code, recoveryHint: hint);
    case 'RECONCILIATION_PENDING':
      return PaymentFailure(
        message: message,
        code: code,
        recoveryHint: hint,
        needsReconciliation: true,
      );
  }

  if (status == 401 || status == 403) {
    return AuthFailure(
      message: message == 'Unauthorized'
          ? 'Your session has ended. Please sign in again.'
          : message,
      code: code,
      recoveryHint: hint,
    );
  }
  if (status == 400 || status == 404 || status == 409 || status == 422) {
    return ValidationFailure(message: message, code: code, recoveryHint: hint);
  }
  if (status == 429) {
    return ValidationFailure(
      message: 'Too many attempts. Please wait a minute and try again.',
      code: code,
    );
  }
  if (status >= 500) {
    return UnexpectedFailure(message: message, code: code);
  }
  return UnexpectedFailure(message: message, code: code, recoveryHint: hint);
}

/// Runs an API call and rethrows failures as [AppFailure]s.
Future<T> guardApi<T>(Future<T> Function() call) async {
  try {
    return await call();
  } catch (error) {
    throw mapApiError(error);
  }
}
