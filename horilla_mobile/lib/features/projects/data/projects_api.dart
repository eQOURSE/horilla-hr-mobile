/// Work Projects API + Riverpod providers (Update #11).
library;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import 'projects_models.dart';

class ProjectsApi {
  ProjectsApi(this._dio);

  final Dio _dio;

  Future<WorkProjectsOverview?> fetchOverview({
    String query = '',
    String status = '',
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        '/project/work-projects/',
        queryParameters: {
          if (query.trim().isNotEmpty) 'q': query.trim(),
          if (status.trim().isNotEmpty) 'status': status.trim(),
        },
      );
      if (response.data is Map<String, dynamic>) {
        return WorkProjectsOverview.fromJson(
          response.data as Map<String, dynamic>,
        );
      }
      return const WorkProjectsOverview(
        portfolio: WorkProjectPortfolio(total: 0, active: 0, overdue: 0),
        statuses: [],
        people: [],
        nextTasks: [],
        projects: [],
      );
    } on DioException catch (e) {
      final failure = e.error;
      if (failure is ApiNotFound) return null;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<WorkProjectDetail> createProject({
    required String title,
    required String description,
    required String status,
    required String startDate,
    String? endDate,
    List<int> teamMemberIds = const [],
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/project/work-projects/',
        data: {
          'title': title.trim(),
          'description': description.trim(),
          'status': status,
          'start_date': startDate,
          if (endDate != null && endDate.isNotEmpty) 'end_date': endDate,
          'team_members': teamMemberIds,
        },
      );
      final detail = WorkProjectDetail.fromJson(response.data);
      if (detail == null) throw const ApiUnknown();
      return detail;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<WorkProjectDetail?> fetchDetail(int projectId) async {
    try {
      final response = await _dio.get<dynamic>(
        '/project/work-projects/$projectId/',
      );
      return WorkProjectDetail.fromJson(response.data);
    } on DioException catch (e) {
      final failure = e.error;
      if (failure is ApiNotFound) return null;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<WorkProjectDetail> manageProject(
    int projectId, {
    required String title,
    required String description,
    required String status,
    required String startDate,
    String? endDate,
    List<int> teamMemberIds = const [],
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        '/project/work-projects/$projectId/',
        data: {
          'action': 'manage',
          'title': title.trim(),
          'description': description.trim(),
          'status': status,
          'start_date': startDate,
          'end_date': (endDate == null || endDate.isEmpty) ? '' : endDate,
          'team_members': teamMemberIds,
        },
      );
      final detail = WorkProjectDetail.fromJson(response.data);
      if (detail == null) throw const ApiUnknown();
      return detail;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<WorkProjectDetail> postUpdate(int projectId, String note) async {
    try {
      final response = await _dio.post<dynamic>(
        '/project/work-projects/$projectId/',
        data: {'action': 'update', 'note': note.trim()},
      );
      final detail = WorkProjectDetail.fromJson(response.data);
      if (detail == null) throw const ApiUnknown();
      return detail;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<WorkProjectDetail> toggleTaskStatus(
    int projectId, {
    required int taskId,
    required String status,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        '/project/work-projects/$projectId/',
        data: {'action': 'toggle_task', 'task_id': taskId, 'status': status},
      );
      final detail = WorkProjectDetail.fromJson(response.data);
      if (detail == null) throw const ApiUnknown();
      return detail;
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }
}

final projectsApiProvider = Provider<ProjectsApi>((ref) {
  return ProjectsApi(ref.watch(apiClientProvider).dio);
});

final workProjectsOverviewProvider = FutureProvider<WorkProjectsOverview?>((
  ref,
) {
  return ref.watch(projectsApiProvider).fetchOverview();
});

final workProjectDetailProvider =
    FutureProvider.family<WorkProjectDetail?, int>((ref, projectId) {
      return ref.watch(projectsApiProvider).fetchDetail(projectId);
    });
