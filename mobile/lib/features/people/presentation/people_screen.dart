import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/page.dart';
import '../../../core/api/paginated.dart';
import '../../../core/api/providers.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/router/routes.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/paginated_list_view.dart';

/// Minimal person row, just enough to prove the generic paginated list end to end.
/// The full People feature comes in a later step.
class PersonRow {
  const PersonRow({
    required this.id,
    required this.fullName,
    required this.isMember,
  });
  factory PersonRow.fromJson(Map<String, dynamic> j) => PersonRow(
    id: j['id'] as String,
    fullName: j['fullName'] as String,
    isMember: j['type'] == 'LC_MEMBER',
  );
  final String id;
  final String fullName;
  final bool isMember;
}

final peopleListProvider = paginatedProvider<PersonRow>((ref, next) {
  final dio = ref.read(dioProvider);
  return guardApi(() async {
    final res = await dio.get<Map<String, dynamic>>(
      '/people',
      queryParameters: {'page': next ?? 1, 'pageSize': 30},
    );
    return PageResult.fromJson(res.data!, PersonRow.fromJson);
  });
});

class PeopleScreen extends StatelessWidget {
  const PeopleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: AppBarTitle(context.l10n.tabPeople)),
      body: SafeArea(
        child: PaginatedListView<PersonRow>(
          provider: peopleListProvider,
          itemBuilder: (context, p) => AppListTile(
            title: p.fullName,
            leading: Icon(
              p.isMember ? Icons.badge_outlined : Icons.person_outline,
              semanticLabel: p.isMember
                  ? context.l10n.personTypeMember
                  : context.l10n.personTypeOther,
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push(Routes.person(p.id)),
          ),
        ),
      ),
    );
  }
}
