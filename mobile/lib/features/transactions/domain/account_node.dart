/// A node of GET /chart-of-accounts: a group (not postable) with children, or a postable account.
class AccountNode {
  const AccountNode({
    required this.id,
    required this.name,
    required this.classification,
    required this.isPostable,
    required this.isRefund,
    this.children = const [],
  });

  factory AccountNode.fromJson(Map<String, dynamic> j) => AccountNode(
    id: j['id'] as String,
    name: j['name'] as String,
    classification: j['classification'] as String,
    isPostable: j['isPostable'] as bool,
    isRefund: j['isRefund'] as bool? ?? false,
    children: ((j['children'] as List<dynamic>?) ?? const [])
        .map((c) => AccountNode.fromJson(c as Map<String, dynamic>))
        .toList(),
  );

  final String id;
  final String name;
  final String classification;
  final bool isPostable;
  final bool isRefund;
  final List<AccountNode> children;
}

/// A group header and its accounts, after a search.
class AccountSection {
  const AccountSection(this.group, this.accounts);

  /// Null for top-level accounts with no group.
  final AccountNode? group;
  final List<AccountNode> accounts;
}

/// Groups the tree for the picker, keeping only accounts whose name contains [query].
List<AccountSection> searchAccounts(List<AccountNode> tree, String query) {
  final q = query.trim().toLowerCase();
  bool match(AccountNode a) => q.isEmpty || a.name.toLowerCase().contains(q);
  final sections = <AccountSection>[];
  final loose = <AccountNode>[];
  for (final n in tree) {
    if (n.isPostable) {
      if (match(n)) loose.add(n);
    } else {
      final kids = n.children.where(match).toList();
      if (kids.isNotEmpty) sections.add(AccountSection(n, kids));
    }
  }
  if (loose.isNotEmpty) sections.add(AccountSection(null, loose));
  return sections;
}
