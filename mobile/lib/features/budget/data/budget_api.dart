import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/providers.dart';
import '../../../core/refresh/refresh_all.dart';
import '../domain/budget.dart';

/// Semester budget calls (`backend/src/budget`). Tests use a fake.
class BudgetApi {
  BudgetApi(this._dio);
  final Dio _dio;

  Future<List<BudgetSemester>> semesters() => guardApi(() async {
    final res = await _dio.get<List<dynamic>>('/budgets');
    return [
      for (final s in res.data!)
        BudgetSemester.fromJson(s as Map<String, dynamic>),
    ];
  });

  /// The whole semester, or only [month] ("YYYY-MM").
  Future<BudgetReport> report(String semesterId, {String? month}) =>
      guardApi(() async {
        final res = await _dio.get<Map<String, dynamic>>(
          '/budgets/$semesterId',
          queryParameters: {'month': ?month},
        );
        return BudgetReport.fromJson(res.data!);
      });

  /// Reads an Excel or PDF budget; saves nothing. [term] = the year the term starts,
  /// [semester] = 1 or 2.
  Future<BudgetPreview> preview(
    Uint8List bytes,
    String fileName, {
    int? term,
    int? semester,
  }) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/budgets/preview',
      queryParameters: {
        'term': ?term?.toString(),
        'semester': ?semester?.toString(),
      },
      data: FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: fileName),
      }),
      options: Options(contentType: 'multipart/form-data'),
    );
    return BudgetPreview.fromJson(res.data!);
  });

  Future<BudgetReport> save(BudgetPreview preview) => guardApi(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/budgets',
      data: preview.toSaveJson(),
    );
    return BudgetReport.fromJson(res.data!);
  });

  /// One planned amount; the old one stays in the history.
  Future<BudgetReport> edit(
    String semesterId, {
    required String accountId,
    required String month,
    required String amount,
    String? reason,
  }) => guardApi(() async {
    final res = await _dio.patch<Map<String, dynamic>>(
      '/budgets/$semesterId/lines',
      data: {
        'accountId': accountId,
        'month': month,
        'amount': amount,
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    return BudgetReport.fromJson(res.data!);
  });

  Future<List<BudgetChange>> history(String semesterId, {String? accountId}) =>
      guardApi(() async {
        final res = await _dio.get<List<dynamic>>(
          '/budgets/$semesterId/history',
          queryParameters: {'accountId': ?accountId},
        );
        return [
          for (final c in res.data!)
            BudgetChange.fromJson(c as Map<String, dynamic>),
        ];
      });
}

final budgetApiProvider = Provider<BudgetApi>(
  (ref) => BudgetApi(ref.watch(dioProvider)),
);

final budgetSemestersProvider =
    FutureProvider.autoDispose<List<BudgetSemester>>(
      (ref) => ref.watch(budgetApiProvider).semesters(),
    );

/// One budget report per (semester, month); month null = the whole semester.
final budgetReportProvider = FutureProvider.autoDispose
    .family<BudgetReport, ({String semesterId, String? month})>(
      (ref, k) =>
          ref.watch(budgetApiProvider).report(k.semesterId, month: k.month),
    );

final budgetHistoryProvider = FutureProvider.autoDispose
    .family<List<BudgetChange>, ({String semesterId, String? accountId})>(
      (ref, k) => ref
          .watch(budgetApiProvider)
          .history(k.semesterId, accountId: k.accountId),
    );

/// Called by refreshAll().
void invalidateBudget(Invalidate invalidate) {
  invalidate(budgetSemestersProvider);
  invalidate(budgetReportProvider);
  invalidate(budgetHistoryProvider);
}
