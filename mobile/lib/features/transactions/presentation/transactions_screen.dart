import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/router/routes.dart';
import '../../../core/widgets/states.dart';

class TransactionsScreen extends StatelessWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabTransactions)),
      body: SafeArea(
        child: EmptyState(
          icon: Icons.receipt_long_outlined,
          title: l10n.comingSoon,
          message: l10n.comingSoonBody,
          // Shows the detail route works inside this tab's own stack.
          actionLabel: l10n.transactionTitle,
          onAction: () => context.push(Routes.transaction('example')),
        ),
      ),
    );
  }
}
