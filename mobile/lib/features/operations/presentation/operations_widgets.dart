import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/widgets/surfaces.dart';
import '../../treasury/domain/treasury.dart';
import '../domain/participant.dart';

extension OperationsLabels on AppLocalizations {
  String directionName(ExchangeDirection d) => switch (d) {
    ExchangeDirection.ogx => opsOgx,
    ExchangeDirection.icx => opsIcx,
  };

  String durationName(ExchangeDuration? d) => switch (d) {
    ExchangeDuration.short => opsDurationShort,
    ExchangeDuration.mid => opsDurationMid,
    ExchangeDuration.long => opsDurationLong,
    null => opsUnknown,
  };

  String paymentStatusName(PaymentStatus s) => switch (s) {
    PaymentStatus.toBeSet => opsStatusToBeSet,
    PaymentStatus.unpaid => opsStatusUnpaid,
    PaymentStatus.partial => opsStatusPartial,
    PaymentStatus.paid => opsStatusPaid,
    PaymentStatus.reapproved => opsStatusReapproved,
  };

  String methodName(ExchangePaymentMethod m) => switch (m) {
    ExchangePaymentMethod.bank1 => opsMethodBank1,
    ExchangePaymentMethod.bank2 => opsMethodBank2,
    ExchangePaymentMethod.cash => opsMethodCash,
  };

  /// Why a participant needs review, in plain words (unknown codes are shown as they are).
  String reviewReason(String code) => switch (code) {
    'UNKNOWN_PROGRAMME' => opsReviewUnknownProgramme,
    'UNKNOWN_DURATION' => opsReviewUnknownDuration,
    'STATUS_REGRESSED' => opsReviewStatusRegressed,
    'FEE_TO_BE_SET' => opsReviewFeeToBeSet,
    'LEFT_ACCEPTED' => opsReviewLeftAccepted,
    _ => code,
  };
}

/// Where a payment's money lands in the treasury (cash = Petty Cash, unless a member holds it).
extension MethodLocation on ExchangePaymentMethod {
  Location get location => switch (this) {
    ExchangePaymentMethod.bank1 => Location.bank1,
    ExchangePaymentMethod.bank2 => Location.bank2,
    ExchangePaymentMethod.cash => Location.pettyCash,
  };
}

String formatShortDate(DateTime d) => DateFormat('d MMM yyyy').format(d);
String formatSyncTime(DateTime d) => DateFormat('d MMM yyyy, HH:mm').format(d);

/// oGTa, iGV…: the same chip everywhere.
class CategoryChip extends StatelessWidget {
  const CategoryChip(this.category, {super.key});
  final ExchangeCategory? category;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TonalChip(
      label: category?.label ?? context.l10n.opsUnknown,
      color: category == null
          ? c.textSecondary
          : category!.isOutgoing
          ? c.info
          : c.accent,
      compact: true,
    );
  }
}

class PaymentStatusChip extends StatelessWidget {
  const PaymentStatusChip(this.status, {super.key, this.compact = true});
  final PaymentStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (color, icon) = switch (status) {
      PaymentStatus.toBeSet => (c.textSecondary, Icons.help_outline),
      PaymentStatus.unpaid => (c.error, Icons.schedule),
      PaymentStatus.partial => (c.warning, Icons.timelapse),
      PaymentStatus.paid => (c.success, Icons.check_circle_outline),
      PaymentStatus.reapproved => (c.textSecondary, Icons.replay),
    };
    return TonalChip(
      key: Key('pay-status-${status.apiValue}'),
      label: context.l10n.paymentStatusName(status),
      color: color,
      icon: icon,
      compact: compact,
    );
  }
}

/// Small "needs review" marker.
class NeedsReviewMarker extends StatelessWidget {
  const NeedsReviewMarker({super.key});

  @override
  Widget build(BuildContext context) => TonalChip(
    key: const Key('needs-review'),
    label: context.l10n.opsNeedsReview,
    icon: Icons.flag_outlined,
    color: context.colors.warning,
    compact: true,
  );
}
