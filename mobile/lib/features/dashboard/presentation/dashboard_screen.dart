import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session_controller.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(currentUserProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.tabDashboard)),
      body: SafeArea(
        child: EmptyState(
          icon: Icons.space_dashboard_outlined,
          title: user == null
              ? l10n.comingSoon
              : l10n.signedInAs(user.fullName),
          message: l10n.comingSoonBody,
        ),
      ),
    );
  }
}
