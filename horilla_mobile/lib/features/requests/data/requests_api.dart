import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'request_models.dart';

class RequestsApi {
  RequestsApi(this._dio);

  final Dio _dio;

  String _timedRequestPath(bool shortBreak) =>
      shortBreak ? '/attendance/short-breaks/' : '/attendance/flexible-wfh/';

  Future<Map<String, dynamic>> fetchFlexibleWFH({
    bool shortBreak = false,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        _timedRequestPath(shortBreak),
      );
      return response.data ?? const {};
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> requestFlexibleWFH(
    DateTime startsAt,
    DateTime endsAt, {
    String? breakReason,
  }) async {
    try {
      await _dio.post<dynamic>(
        _timedRequestPath(breakReason != null),
        data: {
          'starts_at': startsAt.toUtc().toIso8601String(),
          'ends_at': endsAt.toUtc().toIso8601String(),
          'reason': ?breakReason,
        },
      );
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> reviewFlexibleWFH(
    int id,
    String decision, {
    bool shortBreak = false,
  }) async {
    try {
      await _dio.post<dynamic>(
        '${_timedRequestPath(shortBreak)}$id/',
        data: {'decision': decision},
      );
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  /// Four endpoints, one list.
  ///
  /// They are fetched concurrently, and a failure in any one does not take
  /// the screen down: a person with three shift requests should still see
  /// them when the asset service is unhappy. If every endpoint fails, the
  /// first [ApiFailure] is thrown so the screen can show an error and retry.
  Future<RequestInbox> fetchInbox() async {
    final sources = <(String, WorkRequest? Function(Object?))>[
      (
        '/base/shift-requests/',
        (v) => WorkRequest.fromShiftLike(v, RequestKind.shift),
      ),
      (
        '/base/worktype-requests/',
        (v) => WorkRequest.fromShiftLike(v, RequestKind.workType),
      ),
      ('/asset/asset-requests/', WorkRequest.fromAssetRequest),
      // Note the spelling: the server's route really is "reimbusement".
      ('/payroll/reimbusement/', WorkRequest.fromReimbursement),
    ];

    final failures = <ApiFailure>[];
    final results = await Future.wait(
      sources.map((s) async {
        try {
          return await _list(s.$1, s.$2);
        } on ApiFailure catch (f) {
          failures.add(f);
          return const <WorkRequest>[];
        }
      }),
    );
    if (failures.length == sources.length) throw failures.first;

    final merged = results.expand((r) => r).toList()
      // Newest first, and anything undated last rather than pinned to the top
      // by a null sorting as epoch.
      ..sort((a, b) {
        if (a.date == null && b.date == null) return 0;
        if (a.date == null) return 1;
        if (b.date == null) return -1;
        return b.date!.compareTo(a.date!);
      });

    return RequestInbox(requests: merged);
  }

  // --- lookups for the create screens ---------------------------------

  Future<List<RequestOption>> fetchShifts() =>
      _list('/base/employee-shift/', RequestOption.fromShift);

  Future<List<RequestOption>> fetchWorkTypes() =>
      _list('/base/worktypes/', RequestOption.fromWorkType);

  Future<List<AssetCategoryOption>> fetchAssetCategories() =>
      _list('/asset/asset-categories/', AssetCategoryOption.fromJson);

  Future<List<T>> _list<T>(String path, T? Function(Object?) parse) async {
    try {
      final response = await _dio.get<dynamic>(path);
      return _items(response.data, parse);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  List<T> _items<T>(Object? body, T? Function(Object?) parse) {
    final raw = switch (body) {
      final Map<String, dynamic> map => map['results'],
      final List list => list,
      _ => null,
    };
    if (raw is! List) return const [];
    return raw.map(parse).whereType<T>().toList();
  }

  // --- creating a request ------------------------------------------------

  // employeeId is always sent explicitly: the server only auto-fills it for
  // callers without add-permission on the request, so a manager or HR user
  // (who has that permission for everyone) submitting for themselves would
  // otherwise create an orphaned request with employee_id null. Verified
  // live: without it the created record had employee_id: null; with it,
  // correctly attributed.
  Future<void> submitShiftOrWorkType(
    ShiftOrWorkTypeRequest draft,
    int employeeId,
  ) async {
    try {
      await _dio.post<dynamic>(draft.path, data: draft.toJson(employeeId));
    } on DioException catch (e) {
      final failure = e.error;
      final mapped = failure is ApiFailure ? failure : const ApiUnknown();
      // Work-type create saves the request, *then* notifies the reporting
      // manager -- and answers 400 with an empty body if that fails (no
      // manager, no work information). Reporting that as a failure invites
      // a retry and a duplicate, so look for the request first. Only for
      // the empty-body case: real validation errors arrive as ApiValidation.
      if (!draft.forShift &&
          mapped is ApiUnknown &&
          await _workTypeRequestExists(draft, employeeId)) {
        return;
      }
      throw mapped;
    }
  }

  Future<bool> _workTypeRequestExists(
    ShiftOrWorkTypeRequest draft,
    int employeeId,
  ) async {
    final wanted = draft.toJson(employeeId)['requested_date'];
    try {
      final response = await _dio.get<dynamic>(
        '/base/worktype-requests/',
        queryParameters: {'page_size': 100},
      );
      return _items<Map<String, dynamic>>(
        response.data,
        (v) => v is Map<String, dynamic> ? v : null,
      ).any(
        (r) =>
            r['employee_id'] == employeeId &&
            r['work_type_id'] == draft.requestedId &&
            r['requested_date'] == wanted &&
            r['approved'] != true &&
            r['canceled'] != true,
      );
    } on DioException {
      return false;
    }
  }

  Future<void> submitAssetRequest(
    AssetRequestDraft draft,
    int employeeId,
  ) async {
    try {
      await _dio.post<dynamic>(
        '/asset/asset-requests/',
        data: draft.toJson(employeeId),
      );
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> submitReimbursement(
    ReimbursementDraft draft,
    int employeeId,
  ) async {
    try {
      final fields = draft.toJson(employeeId);
      final Object payload = draft.attachmentPath != null
          ? FormData.fromMap({
              ...fields,
              'attachment': await MultipartFile.fromFile(draft.attachmentPath!),
            })
          : fields;
      await _dio.post<dynamic>('/payroll/reimbusement/', data: payload);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }
}

final requestsApiProvider = Provider<RequestsApi>(
  (ref) => RequestsApi(ref.watch(apiClientProvider).dio),
);

final requestInboxProvider = FutureProvider<RequestInbox>((ref) {
  return ref.watch(requestsApiProvider).fetchInbox();
});

final shiftOptionsProvider = FutureProvider<List<RequestOption>>((ref) {
  return ref.watch(requestsApiProvider).fetchShifts();
});

final workTypeOptionsProvider = FutureProvider<List<RequestOption>>((ref) {
  return ref.watch(requestsApiProvider).fetchWorkTypes();
});

final assetCategoryOptionsProvider = FutureProvider<List<AssetCategoryOption>>((
  ref,
) {
  return ref.watch(requestsApiProvider).fetchAssetCategories();
});

final canRequestFlexibleWfhProvider = FutureProvider.autoDispose<bool>((
  ref,
) async {
  try {
    final data = await ref.watch(requestsApiProvider).fetchFlexibleWFH();
    return data['can_request'] == true;
  } on ApiFailure {
    return false;
  }
});
