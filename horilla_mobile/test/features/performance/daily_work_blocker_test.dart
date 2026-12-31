import 'package:dio/dio.dart';
import 'package:eqourse_work/features/performance/data/performance_api.dart';
import 'package:eqourse_work/features/performance/data/performance_models.dart';
import 'package:eqourse_work/features/performance/ui/daily_work_panel.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpyPerformanceApi extends PerformanceApi {
  _SpyPerformanceApi() : super(Dio());

  final List<Map<String, dynamic>> submitted = [];

  @override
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
    submitted.add({
      'day': day,
      'segment': segment,
      'summary': summary,
      'status': status,
      'reason': reason,
      'assigned_by': assignedBy,
      'blocked_by': blockedBy,
      'blocker_note': blockerNote,
    });
  }
}

void main() {
  testWidgets(
    'DailyWorkPanel shows Blocked by (optional) for non-completed work and renders blocker chip',
    (tester) async {
      final spy = _SpyPerformanceApi();
      final data = DailyWorkOverview.fromJson({
        'day': '2026-12-31',
        'self_id': 1,
        'can_review_team': false,
        'segments': {'eqourse': 'eQOURSE', 'other': 'Other'},
        'statuses': {
          'completed': 'Completed',
          'on_hold': 'On hold',
          'pending': 'Pending',
        },
        'people': [
          {'id': 1, 'name': 'Nisha Prakash'},
          {'id': 9, 'name': 'Neha Gupta'},
        ],
        'document': '',
        'progress': {'completed': 0, 'total': 1},
        'report': null,
        'tasks': [
          {
            'id': 50,
            'segment': 'eqourse',
            'segment_label': 'eQOURSE',
            'summary': 'Waiting on payroll export check',
            'status': 'on_hold',
            'status_label': 'On hold',
            'effective_status': 'On hold',
            'reason': 'Need bank sheet sign-off',
            'assigned_by_id': 1,
            'assigned_by_name': 'Nisha Prakash',
            'blocked_by_id': 9,
            'blocked_by_name': 'Neha Gupta',
            'blocker_note': 'Please approve CSV totals',
          },
        ],
        'history': const [],
        'actions': const {},
      })!;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [performanceApiProvider.overrideWithValue(spy)],
          child: MaterialApp(
            home: ToastHost(
              child: Scaffold(
                body: SingleChildScrollView(child: DailyWorkPanel(data: data)),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Saved task shows Blocked by badge & note.
      expect(find.text('BLOCKED BY NEHA GUPTA'), findsOneWidget);
      expect(find.text('Please approve CSV totals'), findsOneWidget);

      // Open composer -> choose On hold -> select Blocked by Neha Gupta -> enter note -> save.
      await tester.tap(find.text('Log today’s work'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'What did you work on?'),
        'Finalize December payouts',
      );
      await tester.tap(find.text('On hold').last);
      await tester.pumpAndSettle();

      expect(find.text('BLOCKED BY (OPTIONAL)'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Why is this unfinished?'),
        'Waiting on verification',
      );

      await tester.tap(find.text('No dependency'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neha Gupta').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Optional note for Neha Gupta'),
        'Verify IFSC sheet',
      );

      await tester.ensureVisible(find.text('Save daily task'));
      await tester.tap(find.text('Save daily task'));
      await tester.pumpAndSettle();

      expect(spy.submitted, hasLength(1));
      expect(spy.submitted.single['status'], 'on_hold');
      expect(spy.submitted.single['blocked_by'], 9);
      expect(spy.submitted.single['blocker_note'], 'Verify IFSC sheet');
    },
  );
}
