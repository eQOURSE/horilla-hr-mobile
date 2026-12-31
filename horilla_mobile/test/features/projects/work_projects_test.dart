import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/api_failure.dart';
import 'package:eqourse_work/features/notifications/data/notifications_api.dart';
import 'package:eqourse_work/features/projects/data/projects_api.dart';
import 'package:eqourse_work/features/projects/data/projects_models.dart';
import 'package:eqourse_work/features/projects/ui/project_detail_screen.dart';
import 'package:eqourse_work/features/projects/ui/projects_screen.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyProjectsApi extends ProjectsApi {
  _SpyProjectsApi() : super(Dio());

  final List<Map<String, dynamic>> created = [];
  final List<String> postedUpdates = [];
  final List<Map<String, dynamic>> toggledTasks = [];

  WorkProjectsOverview overview = WorkProjectsOverview.fromJson({
    'portfolio': {'total': 2, 'active': 1, 'overdue': 1},
    'statuses': [
      {'value': 'new', 'label': 'New'},
      {'value': 'in_progress', 'label': 'In Progress'},
      {'value': 'completed', 'label': 'Completed'},
    ],
    'people': [
      {'id': 1, 'name': 'Nisha Prakash'},
      {'id': 2, 'name': 'Neha Gupta'},
      {'id': 3, 'name': 'Kartik Sharma'},
    ],
    'next_tasks': [
      {
        'id': 91,
        'title': 'Finalize Android release notes',
        'status': 'in_progress',
        'status_label': 'In Progress',
        'end_date': '2026-12-31',
        'overdue': false,
        'project_id': 7,
        'project_title': 'Mobile v2 Rollout',
      },
    ],
    'projects': [
      {
        'id': 7,
        'title': 'Mobile v2 Rollout',
        'description': 'Ship Play Store parity features across modules.',
        'status': 'in_progress',
        'status_label': 'In Progress',
        'start_date': '2026-12-01',
        'end_date': '2027-01-15',
        'task_total': 4,
        'task_complete': 3,
        'progress': 75,
        'can_manage': true,
        'managers': [
          {'id': 1, 'name': 'Nisha Prakash'},
        ],
        'team_members': [
          {'id': 2, 'name': 'Neha Gupta'},
          {'id': 3, 'name': 'Kartik Sharma'},
        ],
      },
      {
        'id': 8,
        'title': 'Payroll Automation',
        'description': 'Automate payslip PDF verification.',
        'status': 'completed',
        'status_label': 'Completed',
        'start_date': '2026-11-10',
        'end_date': '2026-12-20',
        'task_total': 3,
        'task_complete': 3,
        'progress': 100,
        'can_manage': false,
        'managers': [
          {'id': 2, 'name': 'Neha Gupta'},
        ],
        'team_members': [
          {'id': 1, 'name': 'Nisha Prakash'},
        ],
      },
    ],
  });

  WorkProjectDetail detail = WorkProjectDetail.fromJson({
    'project': {
      'id': 7,
      'title': 'Mobile v2 Rollout',
      'description': 'Ship Play Store parity features across modules.',
      'status': 'in_progress',
      'status_label': 'In Progress',
      'start_date': '2026-12-01',
      'end_date': '2027-01-15',
      'task_total': 2,
      'task_complete': 1,
      'progress': 50,
      'can_manage': true,
      'managers': [
        {'id': 1, 'name': 'Nisha Prakash'},
      ],
      'team_members': [
        {'id': 2, 'name': 'Neha Gupta'},
      ],
    },
    'statuses': [
      {'value': 'in_progress', 'label': 'In Progress'},
      {'value': 'completed', 'label': 'Completed'},
    ],
    'task_statuses': [
      {'value': 'to_do', 'label': 'To Do'},
      {'value': 'in_progress', 'label': 'In Progress'},
      {'value': 'completed', 'label': 'Completed'},
    ],
    'can_manage': true,
    'can_post': true,
    'task_counts': {'total': 2, 'complete': 1, 'overdue': 1},
    'task_progress': 50,
    'tasks': [
      {
        'id': 91,
        'title': 'Wire Work Projects mobile UI',
        'status': 'in_progress',
        'status_label': 'In Progress',
        'end_date': '2026-12-31',
        'overdue': true,
        'project_id': 7,
        'project_title': 'Mobile v2 Rollout',
      },
      {
        'id': 92,
        'title': 'Publish Update #10',
        'status': 'completed',
        'status_label': 'Completed',
        'end_date': '2026-12-30',
        'overdue': false,
        'project_id': 7,
        'project_title': 'Mobile v2 Rollout',
      },
    ],
    'people': [
      {'id': 1, 'name': 'Nisha Prakash'},
      {'id': 2, 'name': 'Neha Gupta'},
    ],
    'colleagues': [
      {'id': 1, 'name': 'Nisha Prakash'},
      {'id': 2, 'name': 'Neha Gupta'},
      {'id': 3, 'name': 'Kartik Sharma'},
    ],
    'updates': [
      {
        'id': 501,
        'author_id': 2,
        'author_name': 'Neha Gupta',
        'note': 'Backend Work Projects API verified.',
        'created_at': '2026-12-31T08:30:00Z',
      },
    ],
  })!;

  @override
  Future<WorkProjectsOverview?> fetchOverview({
    String query = '',
    String status = '',
  }) async => overview;

  @override
  Future<WorkProjectDetail?> fetchDetail(int projectId) async => detail;

  @override
  Future<WorkProjectDetail> createProject({
    required String title,
    required String description,
    required String status,
    required String startDate,
    String? endDate,
    List<int> teamMemberIds = const [],
  }) async {
    created.add({
      'title': title,
      'description': description,
      'status': status,
      'start_date': startDate,
      'end_date': endDate,
      'team_members': teamMemberIds,
    });
    return detail;
  }

  @override
  Future<WorkProjectDetail> postUpdate(int projectId, String note) async {
    postedUpdates.add(note);
    return detail;
  }

  @override
  Future<WorkProjectDetail> toggleTaskStatus(
    int projectId, {
    required int taskId,
    required String status,
  }) async {
    toggledTasks.add({'task_id': taskId, 'status': status});
    return detail;
  }
}

void main() {
  test('resolveNotificationRoute maps work-projects notifications', () {
    expect(
      resolveNotificationRoute('/project/work-projects?project=12'),
      '/me/projects/12',
    );
    expect(resolveNotificationRoute('/project/work-projects'), '/me/projects');
    expect(resolveNotificationRoute('/project/'), '/me/projects');
  });

  test('ProjectsApi returns null on 404 before server rollout', () async {
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          handler.reject(
            DioException(
              requestOptions: options,
              error: const ApiNotFound(),
              type: DioExceptionType.badResponse,
            ),
          );
        },
      ),
    );
    final api = ProjectsApi(dio);
    expect(await api.fetchOverview(), isNull);
    expect(await api.fetchDetail(7), isNull);
  });

  testWidgets('ProjectsScreen filters workspace projects and shows KPIs', (
    tester,
  ) async {
    final spy = _SpyProjectsApi();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectsApiProvider.overrideWithValue(spy)],
        child: const MaterialApp(home: ToastHost(child: ProjectsScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Projects'), findsOneWidget);
    expect(find.text('Finalize Android release notes'), findsOneWidget);
    final verticalList = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Payroll Automation'),
      200,
      scrollable: verticalList,
    );
    expect(find.text('Payroll Automation'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Completed'),
      -200,
      scrollable: verticalList,
    );
    await tester.tap(find.text('Completed').first);
    await tester.pumpAndSettle();

    expect(find.text('Payroll Automation'), findsOneWidget);
    expect(
      find.text('Ship Play Store parity features across modules.'),
      findsNothing,
    );
  });

  testWidgets('ProjectEditorSheet validates and creates a project', (
    tester,
  ) async {
    final spy = _SpyProjectsApi();
    WorkProjectDetail? poppedResult;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [projectsApiProvider.overrideWithValue(spy)],
        child: MaterialApp(
          home: ToastHost(
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      poppedResult =
                          await showModalBottomSheet<WorkProjectDetail>(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) => ProjectEditorSheet(
                              statuses: spy.overview.statuses,
                              people: spy.overview.people,
                            ),
                          );
                    },
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'e.g. Mobile v2 Launch'),
      'Q1 Hiring Push',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Goals, milestones, and deliverables...'),
      'Coordinate interview panels.',
    );
    final sheetScroll = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Neha Gupta'),
      120,
      scrollable: sheetScroll,
    );
    await tester.tap(find.text('Neha Gupta'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Create project').last,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Create project').last);
    await tester.pumpAndSettle();

    expect(spy.created.length, 1);
    expect(spy.created.first['title'], 'Q1 Hiring Push');
    expect(spy.created.first['team_members'], [2]);
    expect(poppedResult, isNotNull);
  });

  testWidgets(
    'ProjectDetailScreen posts updates, toggles tasks, and shows team',
    (tester) async {
      final spy = _SpyProjectsApi();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [projectsApiProvider.overrideWithValue(spy)],
          child: const MaterialApp(
            home: ToastHost(child: ProjectDetailScreen(projectId: 7)),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Mobile v2 Rollout'), findsOneWidget);
      expect(find.text('Backend Work Projects API verified.'), findsOneWidget);

      await tester.enterText(
        find.byType(TextField).first,
        'Mobile UI and tests complete.',
      );
      await tester.tap(find.text('Send update'));
      await tester.pumpAndSettle();
      expect(spy.postedUpdates, ['Mobile UI and tests complete.']);

      await tester.tap(find.text('Tasks (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Wire Work Projects mobile UI'), findsOneWidget);

      await tester.tap(find.text('Wire Work Projects mobile UI'));
      await tester.pumpAndSettle();
      expect(spy.toggledTasks, [
        {'task_id': 91, 'status': 'completed'},
      ]);

      await tester.tap(find.text('Team (2)'));
      await tester.pumpAndSettle();
      expect(find.text('Nisha Prakash'), findsOneWidget);
      expect(find.text('Neha Gupta'), findsOneWidget);
      expect(find.text('MANAGER'), findsOneWidget);
    },
  );
}
