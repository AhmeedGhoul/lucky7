import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/surfaces.dart';
import '../domain/attachment.dart';
import 'attachments_section.dart';

/// Proof of one exchange payment. Payments are posted, so it is add-only.
Future<void> showPaymentProofSheet(BuildContext context, String paymentId) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => PaymentProofSheet(paymentId: paymentId),
    );

class PaymentProofSheet extends StatelessWidget {
  const PaymentProofSheet({super.key, required this.paymentId});
  final String paymentId;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return SheetScaffold(
      key: const Key('payment-proof-sheet'),
      title: l10n.attPaymentProofTitle,
      message: l10n.attPaymentProofMessage,
      body: [AttachmentsSection(parent: ExchangePaymentParent(paymentId))],
      actions: [
        AppButton.text(
          label: l10n.attClose,
          expand: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }
}
