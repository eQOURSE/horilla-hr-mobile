/// API client & Riverpod providers for Helpdesk v2.
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'helpdesk_models.dart';

const _supportPath = '/helpdesk/support/';

final helpdeskApiProvider = Provider<HelpdeskApi>(
  (ref) => HelpdeskApi(ref.watch(apiClientProvider).dio),
);

final supportInboxProvider = FutureProvider.autoDispose<SupportInbox>(
  (ref) => ref.watch(helpdeskApiProvider).fetchSupport(),
);

final ticketDetailProvider = FutureProvider.autoDispose
    .family<TicketDetailData, int>(
      (ref, ticketId) => ref.watch(helpdeskApiProvider).fetchDetail(ticketId),
    );

class HelpdeskApi {
  HelpdeskApi(this._dio);

  final Dio _dio;

  Future<SupportInbox> fetchSupport({String? query, String? status}) async {
    try {
      final params = <String, dynamic>{
        if (query != null && query.trim().isNotEmpty) 'q': query.trim(),
        if (status != null && status.isNotEmpty) 'status': status,
      };
      final response = await _dio.get<Map<String, dynamic>>(
        _supportPath,
        queryParameters: params.isEmpty ? null : params,
      );
      return SupportInbox.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw _failureFrom(e);
    }
  }

  Future<SupportTicket?> createTicket({
    required String category,
    required String title,
    required String description,
    String priority = 'normal',
    DateTime? dueDate,
    List<int> assigneeIds = const [],
  }) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        _supportPath,
        data: {
          'category': category,
          'title': title,
          'description': description,
          'priority': priority,
          if (dueDate != null)
            'due_date': DateFormat('yyyy-MM-dd').format(dueDate),
          if (assigneeIds.isNotEmpty) 'assignees': assigneeIds,
        },
      );
      return SupportTicket.fromJson(response.data);
    } on DioException catch (e) {
      throw _failureFrom(e, fallback: extractHelpdeskError(e));
    }
  }

  Future<SupportTicket?> updateStatus(int ticketId, String status) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$_supportPath$ticketId/status/',
        data: {'status': status},
      );
      return SupportTicket.fromJson(response.data, fallbackIsAssignee: true);
    } on DioException catch (e) {
      throw _failureFrom(e, fallback: extractHelpdeskError(e));
    }
  }

  Future<TicketDetailData> fetchDetail(
    int ticketId, {
    SupportTicket? fallback,
  }) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '$_supportPath$ticketId/',
      );
      return TicketDetailData.fromJson(response.data ?? const {});
    } on DioException catch (e) {
      if (e.response?.statusCode == 404 && fallback != null) {
        return TicketDetailData(
          ticket: fallback,
          replies: const [],
          isAssignee: fallback.isAssignee,
          personalStatus: fallback.myStatus,
          threadUnsupported: true,
        );
      }
      throw _failureFrom(e);
    }
  }

  Future<List<TicketReply>> sendReply(int ticketId, String message) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '$_supportPath$ticketId/',
        data: {'message': message},
      );
      final raw = response.data?['replies'];
      if (raw is List) {
        return raw.map(TicketReply.fromJson).whereType<TicketReply>().toList();
      }
      final single = TicketReply.fromJson(response.data?['reply']);
      return single == null ? const [] : [single];
    } on DioException catch (e) {
      throw _failureFrom(e, fallback: extractHelpdeskError(e));
    }
  }

  ApiFailure _failureFrom(DioException error, {String? fallback}) {
    final body = error.response?.data;
    final errors = body is Map ? body['errors'] : null;
    if (errors is Map && errors.isNotEmpty) {
      final parsed = <String, List<String>>{};
      var firstMessage = 'Could not save the ticket. Please try again.';
      errors.forEach((key, value) {
        final list = value is List
            ? value.map((e) => '$e').toList()
            : ['$value'];
        parsed['$key'] = list;
        if (list.isNotEmpty &&
            firstMessage == 'Could not save the ticket. Please try again.') {
          firstMessage = list.first;
        }
      });
      return ApiValidation(parsed, firstMessage);
    }
    final inner = error.error;
    if (inner is ApiFailure) return inner;
    if (fallback != null && fallback.isNotEmpty) {
      return ApiValidation(const {}, fallback);
    }
    return const ApiUnknown();
  }
}

String extractHelpdeskError(DioException error) {
  final body = error.response?.data;
  final errors = body is Map ? body['errors'] : null;
  if (errors is Map && errors.isNotEmpty) {
    final first = errors.values.first;
    if (first is List && first.isNotEmpty) return first.first.toString();
    return first.toString();
  }
  final failure = error.error;
  if (failure is ApiFailure) return failure.message;
  return 'Could not save the ticket. Please try again.';
}
