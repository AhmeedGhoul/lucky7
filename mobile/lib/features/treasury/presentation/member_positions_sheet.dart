import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/error_text.dart';
import '../domain/treasury.dart';
import 'treasury_labels.dart';
import 'treasury_providers.dart';
import 'treasury_widgets.dart';

/// The people behind one member balance (held / owed / advances). Tap opens the person.
Future<void> showMemberPositions(
  BuildContext context,
  MemberBalanceKind kind,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => MemberPositionsSheet(kind: kind),
);

class MemberPositionsSheet extends ConsumerWidget {
  const MemberPositionsSheet({super.key, required this.kind});
  final MemberBalanceKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(memberPositionsProvider);
    return ListView(
      key: const Key('member-positions-sheet'),
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: Space.lg),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Space.md, Space.md, Space.md, 0),
          child: Text(
            l10n.memberKindTitle(kind),
            style: context.text.titleLarge,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Space.md),
          child: Text(
            l10n.memberKindExplain(kind),
            style: context.text.bodyMedium?.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        ),
        ...async.when(
          loading: () => [
            const Padding(
              padding: EdgeInsets.all(Space.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          ],
          error: (e, _) => [
            Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Text(
                appExceptionMessage(l10n, e),
                style: context.text.bodyLarge,
              ),
            ),
            AppButton.text(
              label: l10n.retry,
              onPressed: () => ref.invalidate(memberPositionsProvider),
            ),
          ],
          data: (p) => p.of(kind).isEmpty
              ? [
                  Padding(
                    padding: const EdgeInsets.all(Space.md),
                    child: Text(l10n.trNobody, style: context.text.bodyLarge),
                  ),
                ]
              : [
                  for (final pos in p.of(kind))
                    PositionRow(
                      pos,
                      onTap: () {
                        Navigator.pop(context);
                        context.push(Routes.person(pos.person.id));
                      },
                    ),
                ],
        ),
      ],
    );
  }
}
