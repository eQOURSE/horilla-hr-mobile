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
      final response = await _dio.get<dynamic>('/pms/employee-objective/');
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
      final response = await _dio.get<dynamic>('/pms/feedback/');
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
      final response = await _dio.get<dynamic>('/pms/meetings/');
      return _extractResults(response.data)
          .map(MeetingItem.fromJson)
          .whereType<MeetingItem>()
          .toList(growable: false);
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<PerformanceOverview> fetchOverview() async {
    // Load each section independently so a permission-restricted sub-endpoint
    // does not hide the rest of the Performance hub, while still surfacing a
    // top-level failure if every request fails.
    Object? firstError;
    var anySucceeded = false;

    Future<List<T>> safeLoad<T>(Future<List<T>> Function() loader) async {
      try {
        final result = await loader();
        anySucceeded = true;
        return result;
      } catch (e) {
        firstError ??= e;
        return <T>[];
      }
    }

    final results = await Future.wait([
      safeLoad(fetchObjectives),
      safeLoad(fetchFeedbacks),
      safeLoad(fetchMeetings),
    ]);

    if (!anySucceeded && firstError != null) {
      throw firstError!;
    }

    return PerformanceOverview(
      objectives: results[0] as List<EmployeeObjectiveItem>,
      feedbacks: results[1] as List<FeedbackItem>,
      meetings: results[2] as List<MeetingItem>,
    );
  }
}

final performanceApiProvider = Provider<PerformanceApi>(
  (ref) => PerformanceApi(ref.watch(apiClientProvider).dio),
);

final performanceOverviewProvider = FutureProvider<PerformanceOverview>((ref) {
  return ref.watch(performanceApiProvider).fetchOverview();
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
