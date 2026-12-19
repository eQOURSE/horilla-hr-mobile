import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/performance/data/performance_api.dart';
import 'package:eqourse_work/features/performance/data/performance_models.dart';
import 'package:eqourse_work/features/performance/ui/performance_screen.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.routes, {this.onRequest});

  final Map<String, (int, Object?)> routes;
  final void Function(RequestOptions)? onRequest;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    onRequest?.call(options);
    final (status, body) =
        routes['${options.method} ${options.path}'] ?? (404, {});
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _FakePerfApi extends PerformanceApi {
  _FakePerfApi(this.overview) : super(Dio());

  final PerformanceOverview overview;
  final List<Map<String, dynamic>> actions = [];

  @override
  Future<PerformanceOverview> fetchOverview({String? dailyWorkDay}) async =>
      overview;

  @override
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
    actions.add({
      'action': action,
      'task_id': taskId,
      'decision': decision,
      'status': status,
    });
  }
}

void main() {
  test(
    'PerformanceApi fetches page_size=100 and tolerates 404 on daily-work',
    () async {
      final queries = <String, Map<String, dynamic>>{};
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _StubAdapter({
          'GET /pms/employee-objective/': (200, {'results': const []}),
          'GET /pms/feedback/': (
            200,
            {
              'results': [
                {'id': 9, 'review_cycle': 'Q4 360', 'status': 'On Track'},
              ],
            },
          ),
          'GET /pms/meetings/': (
            200,
            {
              'results': [
                {'id': 14, 'title': '1:1 Sync'},
              ],
            },
          ),
        }, onRequest: (o) => queries[o.path] = o.queryParameters)
        ..interceptors.add(ErrorInterceptor());

      final overview = await PerformanceApi(dio).fetchOverview();
      expect(overview.feedbacks.length, 1);
      expect(overview.meetings.length, 1);
      expect(overview.dailyWork, isNull);
      expect(queries['/pms/employee-objective/']?['page_size'], 100);
      expect(queries['/pms/feedback/']?['page_size'], 100);
      expect(queries['/pms/meetings/']?['page_size'], 100);
    },
  );

  testWidgets(
    'PerformanceScreen opens Daily Work when OKRs are empty and supports Resolve',
    (tester) async {
      final overview = PerformanceOverview(
        objectives: const [],
        feedbacks: const [],
        meetings: const [],
        dailyWork: DailyWorkOverview.fromJson({
          'day': '2026-12-19',
          'self_id': 1,
          'can_review_team': true,
          'document': '',
          'progress': {'completed': 1, 'total': 2},
          'report': null,
          'people': [
            {'id': 1, 'name': 'Bhavesh AI'},
            {'id': 9, 'name': 'Neha Gupta'},
          ],
          'tasks': [
            {
              'id': 10,
              'segment': 'eqourse',
              'segment_label': 'eQOURSE',
              'summary': 'Reviewed Helpdesk API',
              'status': 'completed',
              'status_label': 'Completed',
              'effective_status': 'Completed',
              'assigned_by_name': 'Bhavesh AI',
            },
            {
              'id': 11,
              'segment': 'tutrain',
              'segment_label': 'Tutrain',
              'summary': 'Test short break approval',
              'status': 'ongoing',
              'status_label': 'On going',
              'effective_status': 'On going',
              'reason': 'Waiting on QA',
              'assigned_by_name': 'Bhavesh AI',
            },
          ],
          'history': const [],
          'actions': {
            'unfinished': const [],
            'to_review': [
              {
                'id': 20,
                'employee_name': 'Neha Gupta',
                'segment': 'eqourse',
                'segment_label': 'eQOURSE',
                'summary': 'Shipped mobile onboarding copy',
                'status': 'completed',
                'status_label': 'Completed',
                'effective_status': 'Awaiting review',
              },
            ],
            'blockers': const [],
            'team_reports': const [],
          },
        }),
      );

      final api = _FakePerfApi(overview);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [performanceApiProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ToastHost(child: PerformanceScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('1 of 2 tasks complete'), findsOneWidget);
      expect(find.text('Reviewed Helpdesk API'), findsOneWidget);

      await tester.tap(find.text('Pending work (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Shipped mobile onboarding copy'), findsOneWidget);

      await tester.tap(find.text('Resolve'));
      await tester.pumpAndSettle();
      expect(api.actions.single, {
        'action': 'review',
        'task_id': 20,
        'decision': 'resolved',
        'status': null,
      });
    },
  );
}
