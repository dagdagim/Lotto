import 'package:equatable/equatable.dart';

/// Centralized domain failure hierarchy for consistent error recovery UI.
sealed class AppFailure extends Equatable {
  const AppFailure({required this.message, this.code, this.recoveryHint});

  final String message;
  final String? code;
  final String? recoveryHint;

  @override
  List<Object?> get props => [message, code, recoveryHint];
}

final class ValidationFailure extends AppFailure {
  const ValidationFailure({
    required super.message,
    super.code,
    super.recoveryHint,
  });
}

final class NetworkFailure extends AppFailure {
  const NetworkFailure({
    super.message = 'Unable to reach Nati Lotto servers right now.',
    super.code = 'NETWORK_ERROR',
    super.recoveryHint = 'Check your connection and tap Retry.',
  });
}

final class AuthFailure extends AppFailure {
  const AuthFailure({
    required super.message,
    super.code = 'AUTH_ERROR',
    super.recoveryHint,
  });
}

final class PaymentFailure extends AppFailure {
  const PaymentFailure({
    required super.message,
    super.code = 'PAYMENT_ERROR',
    super.recoveryHint,
    this.needsReconciliation = false,
  });

  final bool needsReconciliation;

  @override
  List<Object?> get props => [...super.props, needsReconciliation];
}

final class AuctionClosedFailure extends AppFailure {
  const AuctionClosedFailure({
    super.message = 'This auction has closed and can no longer accept bids.',
    super.code = 'AUCTION_CLOSED',
    super.recoveryHint = 'Browse other live auctions on Nati Lotto.',
  });
}

final class UnexpectedFailure extends AppFailure {
  const UnexpectedFailure({
    super.message = 'Something unexpected happened.',
    super.code = 'UNEXPECTED',
    super.recoveryHint = 'Please try again or contact Nati Lotto Support.',
  });
}
