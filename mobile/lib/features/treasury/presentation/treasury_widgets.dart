import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/error_text.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../domain/insufficient_balance.dart';
import '../domain/treasury.dart';
import 'treasury_labels.dart';

/// A big amount that shrinks instead of wrapping or being cut.
class HeroAmount extends StatelessWidget {
  const HeroAmount(
    this.amount, {
    super.key,
    this.reversed = false,
    this.signed = false,
  });
  final Decimal amount;
  final bool reversed;
  final bool signed;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: MoneyText(
      amount,
      reversed: reversed,
      signed: signed,
      style: context.text.displaySmall,
    ),
  );
}

/// A one-line amount for a narrow slot (list rows, cards).
class SlotAmount extends StatelessWidget {
  const SlotAmount(
    this.amount, {
    super.key,
    this.signed = false,
    this.reversed = false,
    this.style,
  });
  final Decimal amount;
  final bool signed;
  final bool reversed;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: AlignmentDirectional.centerStart,
    child: MoneyText(
      amount,
      signed: signed,
      reversed: reversed,
      style: style ?? context.text.titleMedium,
    ),
  );
}

/// Status of a reconciliation as a small outlined chip.
class ReconciliationChip extends StatelessWidget {
  const ReconciliationChip(this.status, {super.key});
  final ReconciliationStatus status;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final (icon, color) = switch (status) {
      ReconciliationStatus.underInvestigation => (Icons.search, c.warning),
      ReconciliationStatus.confirmedShortage => (
        Icons.report_outlined,
        c.error,
      ),
      ReconciliationStatus.resolvedNoLoss => (Icons.check_circle, c.success),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: Space.xs, vertical: 2),
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: BorderRadius.circular(Radii.pill),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: Space.xxs),
          Flexible(
            child: OneLineLabel(
              context.l10n.reconciliationStatusLabel(status),
              style: context.text.labelSmall?.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// The error of a failed submit. A D3 "insufficient balance" refusal gets its own wording.
class SubmitErrorBanner extends StatelessWidget {
  const SubmitErrorBanner(this.error, {super.key});
  final Object error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
    final d3 = InsufficientBalance.from(error);
    return Semantics(
      liveRegion: true,
      child: Container(
        key: Key(d3 != null ? 'insufficient-balance' : 'submit-error'),
        padding: const EdgeInsets.all(Space.sm),
        decoration: BoxDecoration(
          color: c.tintOf(c.error),
          border: Border.all(color: c.error),
          borderRadius: BorderRadius.circular(Radii.sm),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, color: c.error),
            const SizedBox(width: Space.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (d3 != null) ...[
                    Text(
                      l10n.d3Title,
                      style: context.text.titleSmall?.copyWith(color: c.error),
                    ),
                    Text(
                      l10n.d3Body(
                        d3.what,
                        Money.format(Money.parse(d3.book)),
                        Money.format(Money.parse(d3.requested)),
                      ),
                      style: context.text.bodyMedium,
                    ),
                  ] else
                    Text(
                      appExceptionMessage(l10n, error),
                      style: context.text.bodyMedium,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A read-only field that opens a picker. With no [onTap] it is shown disabled.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.onTap,
    this.helper,
    this.error,
  });
  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback? onTap;
  final String? helper;
  final String? error;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(Radii.sm),
    child: InputDecorator(
      isEmpty: value == null,
      decoration: InputDecoration(
        labelText: label,
        helperText: helper,
        helperMaxLines: 4,
        errorText: error,
        errorMaxLines: 3,
        enabled: onTap != null,
        prefixIcon: Icon(icon),
        suffixIcon: onTap != null ? const Icon(Icons.arrow_drop_down) : null,
      ),
      child: value == null ? null : Text(value!),
    ),
  );
}

Future<T?> _sheet<T>(BuildContext context, WidgetBuilder builder) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: builder,
    );

/// Picks one of the three locations. [disabled] is shown but cannot be chosen
/// (a transfer's source can never be its destination).
Future<Location?> pickLocation(
  BuildContext context, {
  required String title,
  Location? disabled,
  Map<Location, Decimal>? balances,
}) => _sheet(context, (context) {
  final l10n = context.l10n;
  final c = context.colors;
  return ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.only(bottom: Space.lg),
    children: [
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(title, style: context.text.titleLarge),
      ),
      for (final l in Location.values)
        ListTile(
          key: Key('pick-${l.apiValue}'),
          enabled: l != disabled,
          leading: Icon(l.icon),
          title: Text(l10n.locationName(l)),
          subtitle: l == disabled
              ? Text(l10n.pickSameLocation)
              : (balances == null
                    ? null
                    : Text(
                        l10n.trBookBalance(Money.format(balances[l]!)),
                        style: TextStyle(color: c.textSecondary),
                      )),
          onTap: () => Navigator.pop(context, l),
        ),
    ],
  );
});

/// Picks a person from a list of positions (e.g. members holding LC money), with each amount.
Future<MemberPosition?> pickMemberPosition(
  BuildContext context, {
  required String title,
  required List<MemberPosition> positions,
  required String empty,
}) => _sheet(
  context,
  (context) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.only(bottom: Space.lg),
    children: [
      Padding(
        padding: const EdgeInsets.all(Space.md),
        child: Text(title, style: context.text.titleLarge),
      ),
      if (positions.isEmpty)
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Text(empty, style: context.text.bodyLarge),
        ),
      for (final p in positions)
        PositionRow(p, onTap: () => Navigator.pop(context, p)),
    ],
  ),
);

/// A person with an amount; stacks when the width per text size is tight.
class PositionRow extends StatelessWidget {
  const PositionRow(this.p, {super.key, this.onTap});
  final MemberPosition p;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final name = Text(p.person.fullName, style: context.text.bodyLarge);
    final amount = MoneyText(p.amount, style: context.text.titleMedium);
    return InkWell(
      key: Key('position-${p.person.id}'),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Sizes.touchTarget),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.gutter,
            vertical: Space.xs,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final avatar = context.largeText
                  ? null
                  : InitialsAvatar(name: p.person.fullName, size: 36);
              if (shouldStack(context, box.maxWidth, minWidth: 300)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [name, SlotAmount(p.amount)],
                );
              }
              return Row(
                children: [
                  if (avatar != null) ...[
                    avatar,
                    const SizedBox(width: Space.sm),
                  ],
                  Expanded(child: name),
                  const SizedBox(width: Space.sm),
                  amount,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
