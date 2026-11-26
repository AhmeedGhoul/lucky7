import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/money/money.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../auth/presentation/session_controller.dart';
import '../../transactions/presentation/tx_labels.dart' show formatDay;
import '../data/treasury_api.dart';
import '../domain/treasury.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';

/// V42: one location's choice for the current term.
class TermOpening {
  const TermOpening({
    required this.decided,
    required this.mode,
    required this.bookAmount,
    this.startAmount,
  });
  factory TermOpening.fromJson(Map<String, dynamic> j) => TermOpening(
    decided: j['decided'] as bool,
    mode: j['mode'] as String?,
    bookAmount: Money.parse(j['bookAmount']),
    startAmount: j['startAmount'] == null
        ? null
        : Money.parse(j['startAmount']),
  );
  final bool decided;
  final String? mode;
  final Decimal bookAmount;
  final Decimal? startAmount;
}

/// V42: GET /treasury/term.
class TermStatus {
  const TermStatus({
    required this.label,
    required this.from,
    required this.to,
    required this.previousLabel,
    required this.firstTerm,
    required this.openings,
  });
  factory TermStatus.fromJson(Map<String, dynamic> j) => TermStatus(
    label: j['label'] as String,
    from: DateTime.parse(j['from'] as String),
    to: DateTime.parse(j['to'] as String),
    previousLabel: (j['previous'] as Map<String, dynamic>)['label'] as String,
    firstTerm: j['firstTerm'] as bool? ?? true,
    openings: {
      for (final l in Location.values)
        l: TermOpening.fromJson(
          (j['openings'] as Map<String, dynamic>)[l.apiValue]
              as Map<String, dynamic>,
        ),
    },
  );
  final String label;
  final DateTime from;
  final DateTime to;
  final String previousLabel;

  /// The term Lucky7 started in: its opening balances already did this job.
  final bool firstTerm;
  final Map<Location, TermOpening> openings;

  bool get needsDecision =>
      !firstTerm && openings.values.any((o) => !o.decided);
}

final termStatusProvider = FutureProvider.autoDispose<TermStatus>(
  (ref) => ref.watch(treasuryApiProvider).term(),
);

/// V42: a new term (1 February). VP Finance keeps each balance as the books carry it over, or starts
/// the term from a new value; only the difference posts, never in the P&L. Hidden once decided.
class TermOpeningCard extends ConsumerWidget {
  const TermOpeningCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(termStatusProvider).value;
    if (t == null || !t.needsDecision || !ref.watch(isVpProvider)) {
      return const SizedBox.shrink();
    }
    final c = context.colors;
    final l10n = context.l10n;
    Future<void> decide(Location l, String mode, [Decimal? amount]) async {
      try {
        await ref.read(treasuryApiProvider).decideTermOpening(l, mode, amount);
        ref
          ..invalidate(termStatusProvider)
          ..invalidate(treasuryBalancesProvider);
        if (context.mounted) {
          AppSnackbar.success(
            context,
            mode == 'KEEP'
                ? '${l10n.locationName(l)}: kept as it is.'
                : '${l10n.locationName(l)}: new starting value saved.',
          );
        }
      } catch (e) {
        if (context.mounted) AppSnackbar.error(context, e);
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.md),
      child: AppCard(
        key: const Key('term-opening'),
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: const Color(0xFFF2B705),
              padding: const EdgeInsets.symmetric(
                horizontal: Space.md,
                vertical: Space.sm,
              ),
              child: OneLineLabel(
                'New term ${t.label}',
                textAlign: TextAlign.start,
                style: context.text.titleSmall?.copyWith(
                  color: const Color(0xFF16130F),
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Keep each balance as the books carry it over from term ${t.previousLabel}, or start this term from a new value. Only the difference is recorded on ${formatDay(t.from)}: never in the P&L.',
                    style: context.text.bodySmall?.copyWith(
                      color: c.textSecondary,
                    ),
                  ),
                  for (final l in Location.values)
                    if (!t.openings[l]!.decided)
                      Padding(
                        padding: const EdgeInsets.only(top: Space.md),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Name above the amount: nothing squeezes on a small screen.
                            OneLineLabel(
                              l10n.locationName(l),
                              textAlign: TextAlign.start,
                              style: context.text.titleSmall,
                            ),
                            MoneyText(t.openings[l]!.bookAmount),
                            const SizedBox(height: Space.xs),
                            Wrap(
                              spacing: Space.sm,
                              runSpacing: Space.xs,
                              children: [
                                AppButton(
                                  key: Key('term-keep-${l.apiValue}'),
                                  label: 'Keep as it is',
                                  onPressed: () => decide(l, 'KEEP'),
                                ),
                                AppButton.secondary(
                                  key: Key('term-set-${l.apiValue}'),
                                  label: 'New value',
                                  onPressed: () async {
                                    final v = await _askValue(
                                      context,
                                      l10n.locationName(l),
                                      t.openings[l]!.bookAmount,
                                    );
                                    if (v != null) await decide(l, 'SET', v);
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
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

Future<Decimal?> _askValue(
  BuildContext context,
  String location,
  Decimal book,
) {
  final ctl = TextEditingController(text: Money.toApi(book));
  final form = GlobalKey<FormState>();
  return showModalBottomSheet<Decimal>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        Space.lg,
        Space.lg,
        Space.lg,
        Space.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$location: starting value', style: context.text.titleLarge),
            const SizedBox(height: Space.md),
            MoneyInput(
              key: const Key('term-value'),
              controller: ctl,
              allowZero: true,
            ),
            const SizedBox(height: Space.lg),
            AppButton(
              key: const Key('term-save'),
              label: 'Save',
              expand: true,
              onPressed: () {
                if (!(form.currentState?.validate() ?? false)) return;
                Navigator.of(context).pop(Money.tryParseInput(ctl.text));
              },
            ),
          ],
        ),
      ),
    ),
  );
}
