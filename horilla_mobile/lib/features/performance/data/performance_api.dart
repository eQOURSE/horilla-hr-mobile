import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'performance_models.dart';

class PerformanceApi {
  PerformanceApi(this._dio);

  final Dio _dio;

  List<dynamic> _extractResults(dynamic body) {
    final raw = switch (body) {
      final Map<String, dynamic> map => map['results'],
      final List list => list,
      _ => null,
    };
    return raw is List ? raw : const [];
  }

  Future<List<EmployeeObjectiveItem>> fetchObjectives() async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/employee-objective/',
        queryParameters: {'page_size': 100},
      );
      return _extractResults(response.data)
          .map(EmployeeObjectiveItem.fromJson)
          .whereType<EmployeeObjectiveItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<EmployeeKeyResultItem>> fetchKeyResults(int objectiveId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/employee-objective/$objectiveId/employee-key-result/',
      );
      return _extractResults(response.data)
          .map(EmployeeKeyResultItem.fromJson)
          .whereType<EmployeeKeyResultItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<EmployeeKeyResultItem?> updateKeyResult(
    int keyResultId, {
    int? currentValue,
    String? status,
    int? progressPercentage,
  }) async {
    try {
      final payload = <String, dynamic>{
        'current_value': ?currentValue,
        'status': ?status,
        'progress_percentage': ?progressPercentage,
      };
      final response = await _dio.put<dynamic>(
        '/pms/employee-key-result/$keyResultId/',
        data: payload,
      );
      return EmployeeKeyResultItem.fromJson(response.data);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<ObjectiveCommentItem>> fetchComments(int objectiveId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/employee-objective/$objectiveId/comment/',
      );
      return _extractResults(response.data)
          .map(ObjectiveCommentItem.fromJson)
          .whereType<ObjectiveCommentItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> addComment(
    int objectiveId,
    String comment, {
    int? employeeId,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/pms/employee-objective/$objectiveId/comment/',
        data: {'comment': comment.trim(), 'employee_id_write': ?employeeId},
      );
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<FeedbackItem>> fetchFeedbacks() async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/feedback/',
        queryParameters: {'page_size': 100},
      );
      return _extractResults(response.data)
          .map(FeedbackItem.fromJson)
          .whereType<FeedbackItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<FeedbackQuestionItem>> fetchFeedbackQuestions(
    int templateId,
  ) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/question-template/$templateId/question/',
      );
      return _extractResults(response.data)
          .map(FeedbackQuestionItem.fromJson)
          .whereType<FeedbackQuestionItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<FeedbackAnswerItem>> fetchFeedbackAnswers(int feedbackId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/feedback/$feedbackId/answer/',
      );
      return _extractResults(response.data)
          .map(FeedbackAnswerItem.fromJson)
          .whereType<FeedbackAnswerItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> submitFeedbackAnswer({
    required int feedbackId,
    required int questionId,
    required String answer,
    int? employeeId,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/pms/feedback/$feedbackId/answer/',
        data: {
          'question_id_write': questionId,
          'answer': {'answer': answer.trim()},
          'employee_id_write': ?employeeId,
        },
      );
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<List<MeetingItem>> fetchMeetings() async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/meetings/',
        queryParameters: {'page_size': 100},
      );
      return _extractResults(response.data)
          .map(MeetingItem.fromJson)
          .whereType<MeetingItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<DailyWorkOverview?> fetchDailyWork({String? day}) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/daily-work/',
        queryParameters: day == null ? null : {'day': day},
      );
      return DailyWorkOverview.fromJson(response.data);
    } on DioException catch (e) {
      final failure = e.error;
      if (failure is ApiNotFound) return null;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> submitDailyWork({
    required String day,
    String? document,
    String? segment,
    String? otherSegment,
    String? summary,
    String? status,
    String? reason,
    int? assignedBy,
    int? blockedBy,
    String? blockerNote,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/pms/daily-work/',
        data: {
          'day': day,
          'document': ?document,
          if (summary != null && summary.trim().isNotEmpty) ...{
            'segment': segment ?? 'eqourse',
            if (otherSegment != null && otherSegment.trim().isNotEmpty)
              'other_segment': otherSegment.trim(),
            'summary': summary.trim(),
            'status': status ?? 'completed',
            if (reason != null && reason.trim().isNotEmpty)
              'reason': reason.trim(),
            'assigned_by': ?assignedBy,
            'blocked_by': ?blockedBy,
            if (blockerNote != null && blockerNote.trim().isNotEmpty)
              'blocker_note': blockerNote.trim(),
          },
        },
      );
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map && body['error'] is String) {
        throw ApiValidation(const {}, body['error'] as String);
      }
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> dailyWorkAction({
    required String action,
    int? taskId,
    int? reportId,
    String? status,
    String? reason,
    String? decision,
    String? note,
    int? rating,
    String? managerRemarks,
  }) async {
    try {
      await _dio.post<dynamic>(
        '/pms/daily-work/action/',
        data: {
          'action': action,
          'task_id': ?taskId,
          'report_id': ?reportId,
          'status': ?status,
          'reason': ?reason,
          'decision': ?decision,
          'note': ?note,
          'rating': ?rating,
          'manager_remarks': ?managerRemarks,
        },
      );
    } on DioException catch (e) {
      final body = e.response?.data;
      if (body is Map && body['error'] is String) {
        throw ApiValidation(const {}, body['error'] as String);
      }
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<DailyWorkReportCardsData?> fetchDailyWorkReportCards({
    String period = 'latest',
    String? start,
    String? end,
    int? employeeId,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/pms/daily-work/report-cards/',
        queryParameters: {
          'period': period,
          if (start != null && start.isNotEmpty) 'start': start,
          if (end != null && end.isNotEmpty) 'end': end,
          'employee': ?employeeId,
        },
      );
      return DailyWorkReportCardsData.fromJson(response.data);
    } on DioException catch (e) {
      final failure = e.error;
      if (failure is ApiNotFound) return null;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<Uint8List> exportDailyWorkReportCard({
    String period = 'latest',
    String? start,
    String? end,
    int? employeeId,
    required String exportFormat,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        '/pms/daily-work/report-cards/export/',
        queryParameters: {
          'period': period,
          if (start != null && start.isNotEmpty) 'start': start,
          if (end != null && end.isNotEmpty) 'end': end,
          'employee': ?employeeId,
          'export_format': exportFormat,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = response.data;
      if (bytes == null || bytes.isEmpty) {
        throw const ApiUnknown('Report export returned an empty file.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<PerformanceOverview> fetchOverview({String? dailyWorkDay}) async {
    // Load each section independently so a permission-restricted sub-endpoint
    // does not hide the rest of the Performance hub, while still surfacing a
    // top-level failure if every request fails.
    Object? firstError;
    var anySucceeded = false;
    final unavailable = <String>{};

    Future<List<T>> safeLoad<T>(
      String section,
      Future<List<T>> Function() loader,
    ) async {
      try {
        final result = await loader();
        anySucceeded = true;
        return result;
      } catch (e) {
        firstError ??= e;
        unavailable.add(section);
        return <T>[];
      }
    }

    Future<DailyWorkOverview?> safeDailyWork() async {
      try {
        final res = await fetchDailyWork(day: dailyWorkDay);
        if (res != null) anySucceeded = true;
        return res;
      } catch (e) {
        firstError ??= e;
        unavailable.add('daily_work');
        return null;
      }
    }

    final results = await Future.wait([
      safeLoad('objectives', fetchObjectives),
      safeLoad('feedback', fetchFeedbacks),
      safeLoad('meetings', fetchMeetings),
      safeDailyWork(),
    ]);

    if (!anySucceeded && firstError != null) {
      throw firstError!;
    }

    return PerformanceOverview(
      objectives: results[0] as List<EmployeeObjectiveItem>,
      feedbacks: results[1] as List<FeedbackItem>,
      meetings: results[2] as List<MeetingItem>,
      dailyWork: results[3] as DailyWorkOverview?,
      unavailableSections: unavailable,
    );
  }
}

final performanceApiProvider = Provider<PerformanceApi>(
  (ref) => PerformanceApi(ref.watch(apiClientProvider).dio),
);

final performanceDayProvider =
    NotifierProvider<PerformanceDayNotifier, String?>(
      PerformanceDayNotifier.new,
    );

class PerformanceDayNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setDay(String? day) => state = day;
}

class ReportCardsFilter {
  const ReportCardsFilter({
    this.period = 'latest',
    this.start,
    this.end,
    this.employeeId,
  });

  final String period;
  final String? start;
  final String? end;
  final int? employeeId;

  ReportCardsFilter copyWith({
    String? period,
    String? start,
    String? end,
    int? employeeId,
    bool clearDates = false,
  }) => ReportCardsFilter(
    period: period ?? this.period,
    start: clearDates ? null : (start ?? this.start),
    end: clearDates ? null : (end ?? this.end),
    employeeId: employeeId ?? this.employeeId,
  );
}

class ReportCardsFilterNotifier extends Notifier<ReportCardsFilter> {
  @override
  ReportCardsFilter build() => const ReportCardsFilter();

  void update(ReportCardsFilter next) => state = next;
}

final reportCardsFilterProvider =
    NotifierProvider<ReportCardsFilterNotifier, ReportCardsFilter>(
      ReportCardsFilterNotifier.new,
    );

final dailyWorkReportCardsProvider =
    FutureProvider.autoDispose<DailyWorkReportCardsData?>((ref) {
      final filter = ref.watch(reportCardsFilterProvider);
      return ref
          .watch(performanceApiProvider)
          .fetchDailyWorkReportCards(
            period: filter.period,
            start: filter.start,
            end: filter.end,
            employeeId: filter.employeeId,
          );
    });

final performanceOverviewProvider = FutureProvider<PerformanceOverview>((ref) {
  final day = ref.watch(performanceDayProvider);
  return ref.watch(performanceApiProvider).fetchOverview(dailyWorkDay: day);
});

final objectiveKeyResultsProvider =
    FutureProvider.family<List<EmployeeKeyResultItem>, int>((ref, objectiveId) {
      return ref.watch(performanceApiProvider).fetchKeyResults(objectiveId);
    });

final objectiveCommentsProvider =
    FutureProvider.family<List<ObjectiveCommentItem>, int>((ref, objectiveId) {
      return ref.watch(performanceApiProvider).fetchComments(objectiveId);
    });

final feedbackDetailProvider =
    FutureProvider.family<
      FeedbackDetailData,
      ({int feedbackId, int? templateId})
    >((ref, args) async {
      final api = ref.watch(performanceApiProvider);
      final answersFuture = api.fetchFeedbackAnswers(args.feedbackId);
      final questionsFuture = args.templateId != null
          ? api.fetchFeedbackQuestions(args.templateId!)
          : Future.value(const <FeedbackQuestionItem>[]);
      final results = await Future.wait([questionsFuture, answersFuture]);
      return FeedbackDetailData(
        questions: results[0] as List<FeedbackQuestionItem>,
        answers: results[1] as List<FeedbackAnswerItem>,
      );
    });
