import 'transaction.dart';

/// A field a record needs before it can be Done (spec §4.4).
enum DoneField { source, counterparty, member }

/// What is missing for Done. Same rules as the backend (`transaction-rules.ts`): a payment
/// source, the payer / payee, and the member when the source names one. Amount, date and
/// account are always required, so every saved record has them.
List<DoneField> missingForDone({
  required PaymentSource? source,
  required bool hasCounterparty,
  required bool hasMember,
}) => [
  if (source == null) DoneField.source,
  if (!hasCounterparty) DoneField.counterparty,
  if ((source?.needsMember ?? false) && !hasMember) DoneField.member,
];

extension DoneRules on Transaction {
  List<DoneField> get missingForDoneFields => missingForDone(
    source: paymentSource,
    hasCounterparty: counterparty != null,
    hasMember: member != null,
  );
}

/// "LC | Direct Revenue: iGV Partner Fee" -> "Direct Revenue: iGV Partner Fee";
/// "Internal | Member-held LC funds" -> "Member-held LC funds". Also inside longer text
/// such as journal descriptions ("Income: LC | …").
String displayAccountName(String s) =>
    s.replaceAll(RegExp(r'\b(LC|Internal) \|\s*'), '');
