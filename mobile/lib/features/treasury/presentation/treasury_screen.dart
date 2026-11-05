import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/states.dart';

class TreasuryScreen extends StatelessWidget {
  const TreasuryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabTreasury)),
      body: SafeArea(
        child: EmptyState(
          icon: Icons.account_balance_outlined,
          title: l10n.comingSoon,
          message: l10n.comingSoonBody,
        ),
      ),
    );
  }
}
