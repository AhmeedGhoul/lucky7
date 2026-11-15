import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/presentation/session_controller.dart';
import '../api/api_client.dart';
import '../api/providers.dart';
import 'caching_adapter.dart';

class NamedUser {
  const NamedUser(this.id, this.fullName);
  final String id;
  final String fullName;

  static NamedUser? fromJson(Object? j) => j is Map<String, dynamic>
      ? NamedUser(j['id'] as String, j['fullName'] as String? ?? '—')
      : null;
}

/// V31: an edit made offline that clashed with a newer version, as the server keeps it.
class SyncConflict {
  const SyncConflict({
    required this.id,
    required this.label,
    required this.entityType,
    required this.owner,
    required this.status,
    required this.createdAt,
    required this.canKeepServer,
    required this.canApplyMine,
    this.entityId,
    this.changedBy,
    this.changedAt,
    this.resolution,
    this.resolvedBy,
    this.resolvedAt,
  });

  factory SyncConflict.fromJson(Map<String, dynamic> j) => SyncConflict(
    id: j['id'] as String,
    label: j['label'] as String,
    entityType: j['entityType'] as String,
    entityId: j['entityId'] as String?,
    owner: NamedUser.fromJson(j['owner'])!,
    changedBy: NamedUser.fromJson(j['changedBy']),
    changedAt: _date(j['changedAt']),
    status: j['status'] as String,
    resolution: j['resolution'] as String?,
    resolvedBy: NamedUser.fromJson(j['resolvedBy']),
    resolvedAt: _date(j['resolvedAt']),
    createdAt: _date(j['createdAt'])!,
    canKeepServer: j['canKeepServer'] as bool? ?? false,
    canApplyMine: j['canApplyMine'] as bool? ?? false,
  );

  static DateTime? _date(Object? v) =>
      v is String ? DateTime.tryParse(v)?.toLocal() : null;

  final String id;
  final String label;
  final String entityType;
  final String? entityId;
  final NamedUser owner;
  final NamedUser? changedBy;
  final DateTime? changedAt;
  final String status;
  final String? resolution;
  final NamedUser? resolvedBy;
  final DateTime? resolvedAt;
  final DateTime createdAt;

  /// What this user may choose now (decided by the server's rules).
  final bool canKeepServer;
  final bool canApplyMine;

  bool get isOpen => status == 'OPEN';
  bool get appliedMine => resolution == 'APPLY_MINE';
}

/// `backend/src/sync-conflicts`. VP Finance sees everyone's; others their own.
class ConflictsApi {
  ConflictsApi(this._dio);
  final Dio _dio;

  /// [open]: true = waiting for a decision, false = decided.
  Future<List<SyncConflict>> list({required bool open}) => guardApi(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/sync-conflicts',
      queryParameters: {'status': open ? 'OPEN' : 'RESOLVED'},
    );
    return [
      for (final j in res.data!['items'] as List<dynamic>)
        SyncConflict.fromJson(j as Map<String, dynamic>),
    ];
  });

  Future<SyncConflict> resolve(String id, {required bool applyMine}) =>
      guardApi(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/sync-conflicts/$id/resolve',
          data: {'resolution': applyMine ? 'APPLY_MINE' : 'KEEP_SERVER'},
          options: Options(extra: {skipCacheExtra: true}),
        );
        return SyncConflict.fromJson(res.data!);
      });
}

final conflictsApiProvider = Provider<ConflictsApi>(
  (ref) => ConflictsApi(ref.watch(dioProvider)),
);

/// Open (true) or decided (false) conflicts this user sees.
final conflictsProvider = FutureProvider.autoDispose
    .family<List<SyncConflict>, bool>((ref, open) {
      if (ref.watch(currentUserProvider) == null) return const [];
      return ref.watch(conflictsApiProvider).list(open: open);
    });

/// How many wait for a decision (0 when unknown, e.g. offline with nothing saved).
final openConflictCountProvider = Provider.autoDispose<int>(
  (ref) => ref.watch(conflictsProvider(true)).value?.length ?? 0,
);
