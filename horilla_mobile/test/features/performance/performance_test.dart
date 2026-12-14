import 'package:eqourse_work/features/performance/data/performance_api.dart';
import 'package:eqourse_work/features/performance/data/performance_models.dart';
import 'package:eqourse_work/features/performance/ui/performance_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('performance models', () {
    test('parses EmployeeObjectiveItem and filters archived in overview', () {
      final obj1 = EmployeeObjectiveItem.fromJson({
        'id': 1,
        'objective': 'Ship Mobile Update #3',
        'objective_description': 'Deliver OKRs & feedback on Android',
        'status': 'On Track',
        'progress_percentage': 80,
        'archive': false,
      });
      final obj2 = EmployeeObjectiveItem.fromJson({
        'id': 2,
        'objective_id': {'id': 10, 'title': 'Improve Test Coverage'},
        'status': 'Behind',
        'progress_percentage': 50,
        'archive': false,
      });
      final archived = EmployeeObjectiveItem.fromJson({
        'id': 3,
        'objective': 'Old Cycle',
        'status': 'Closed',
        'progress_percentage': 100,
        'archive': true,
      });

      expect(obj1, isNotNull);
      expect(obj2?.title, 'Improve Test Coverage');
      expect(EmployeeObjectiveItem.fromJson({'objective': 'missing id'}), null);

      final overview = PerformanceOverview(
        objectives: [obj1!, obj2!, archived!],
        feedbacks: const [
          FeedbackItem(
            id: 11,
            reviewCycle: 'Q4 Check-in',
            status: 'On Track',
            questionTemplateId: 5,
          ),
          FeedbackItem(id: 12, reviewCycle: 'Q3 Check-in', status: 'Closed'),
        ],
        meetings: [
          MeetingItem(
            id: 21,
            title: 'Weekly 1:1',
            date: DateTime.now().add(const Duration(days: 2)),
            managers: const ['Kartik'],
          ),
        ],
      );

      expect(overview.activeObjectives.length, 2);
      expect(overview.averageProgress, 65);
      expect(overview.onTrackCount, 1);
      expect(overview.pendingFeedbackCount, 1);
      expect(overview.upcomingMeetingsCount, 1);
    });

    test('parses EmployeeKeyResultItem and FeedbackItem safely', () {
      final kr = EmployeeKeyResultItem.fromJson({
        'id': 7,
        'key_result_id': {'id': 2, 'title': 'Zero crash-free regressions'},
        'progress_type': '%',
        'status': 'On Track',
        'start_value': 0,
        'current_value': 95,
        'target_value': 100,
        'progress_percentage': 95,
      });
      expect(kr?.title, 'Zero crash-free regressions');
      expect(kr?.unitLabel, '%');
      expect(kr?.progressPercentage, 95);

      final fb = FeedbackItem.fromJson({
        'id': 4,
        'review_cycle': 'Annual Review 2026',
        'status': 'Not Started',
        'employee_id': {'id': 1, 'get_full_name': 'Harshmeet Singh'},
        'manager_id': {'id': 2, 'get_full_name': 'Kartik Sharma'},
        'question_template_id': {'id': 9, 'question_template': 'Core Values'},
      });
      expect(fb?.employeeName, 'Harshmeet Singh');
      expect(fb?.managerName, 'Kartik Sharma');
      expect(fb?.questionTemplateId, 9);
      expect(fb?.questionTemplateTitle, 'Core Values');
    });
  });

  group('PerformanceScreen widget', () {
    final sampleOverview = PerformanceOverview(
      objectives: const [
        EmployeeObjectiveItem(
          id: 1,
          title: 'Ship Mobile Update #3',
          description: 'OKRs, feedback, and 1-on-1 meetings',
          status: 'On Track',
          progressPercentage: 80,
        ),
        EmployeeObjectiveItem(
          id: 2,
          title: 'Reduce Punch Latency',
          description: 'Optimize check-in camera flow',
          status: 'Behind',
          progressPercentage: 50,
        ),
      ],
      feedbacks: const [
        FeedbackItem(
          id: 11,
          reviewCycle: 'Q4 Self & Manager Review',
          status: 'On Track',
          employeeName: 'Harshmeet Singh',
          managerName: 'Kartik Sharma',
          questionTemplateId: 3,
          questionTemplateTitle: 'Quarterly Growth',
        ),
      ],
      meetings: [
        MeetingItem(
          id: 21,
          title: 'Sprint Sync 1:1',
          date: DateTime(2026, 12, 20, 11, 0),
          managers: const ['Kartik Sharma'],
          employees: const ['Harshmeet Singh'],
          response: 'Great progress on mobile CI.',
          showResponse: true,
        ),
      ],
    );

    Widget buildApp() {
      return ProviderScope(
        overrides: [
          performanceOverviewProvider.overrideWith(
            (ref) async => sampleOverview,
          ),
          objectiveKeyResultsProvider(1).overrideWith(
            (ref) async => const [
              EmployeeKeyResultItem(
                id: 101,
                title: 'Release build 32 to pilot',
                description: '',
                progressType: '%',
                status: 'On Track',
                startValue: 0,
                currentValue: 80,
                targetValue: 100,
                progressPercentage: 80,
              ),
            ],
          ),
          objectiveCommentsProvider(1).overrideWith(
            (ref) async => const [
              ObjectiveCommentItem(
                id: 501,
                comment: 'Pilot rollout verified.',
                authorName: 'Kartik Sharma',
              ),
            ],
          ),
        ],
        child: const MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.3)),
            child: PerformanceScreen(),
          ),
        ),
      );
    }

    testWidgets('renders OKRs, switches tabs, and opens objective detail', (
      tester,
    ) async {
      await tester.pumpWidget(buildApp());
      await tester.pumpAndSettle();

      expect(find.text('Performance'), findsOneWidget);
      expect(find.text('65%'), findsOneWidget);
      expect(find.text('1 of 2 on track'), findsOneWidget);
      expect(find.text('Ship Mobile Update #3'), findsOneWidget);

      // Switch to Feedback tab.
      await tester.tap(find.text('Feedback (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Q4 Self & Manager Review'), findsOneWidget);

      // Switch to Meetings tab.
      await tester.tap(find.text('Meetings (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Sprint Sync 1:1'), findsOneWidget);
      expect(find.text('Great progress on mobile CI.'), findsOneWidget);

      // Switch back to OKRs and open Objective detail sheet.
      await tester.tap(find.text('OKRs (2)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ship Mobile Update #3'));
      await tester.pumpAndSettle();

      expect(find.text('KEY RESULTS'), findsOneWidget);
      expect(find.text('CHECK-IN NOTES'), findsOneWidget);
      expect(find.text('Release build 32 to pilot'), findsOneWidget);
      expect(find.text('Pilot rollout verified.'), findsOneWidget);
    });
  });
}
