import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'states.dart';

enum PlaceholderKind { transaction, person }

/// Temporary screen for routes whose feature is built in a later step.
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({super.key, this.title, this.kind, this.id});

  const PlaceholderScreen.detail({
    super.key,
    required PlaceholderKind this.kind,
    required String this.id,
  }) : title = null;

  final String? title;
  final PlaceholderKind? kind;
  final String? id;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final heading =
        title ??
        switch (kind) {
          PlaceholderKind.transaction => l10n.transactionTitle,
          PlaceholderKind.person => l10n.personTitle,
          null => l10n.comingSoon,
        };
    return Scaffold(
      appBar: AppBar(title: Text(heading)),
      body: SafeArea(
        child: EmptyState(
          icon: Icons.construction_outlined,
          title: l10n.comingSoon,
          message: id != null
              ? l10n.detailPlaceholder(id!)
              : l10n.comingSoonBody,
        ),
      ),
    );
  }
}
