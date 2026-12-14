/// Update #2 widget tests: Shared Casual Leave pay preference + Missed punch.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:eqourse_work/core/auth/session.dart';
import 'package:eqourse_work/core/theme/app_theme.dart';
import 'package:eqourse_work/features/attendance/data/attendance_api.dart';
import 'package:eqourse_work/features/attendance/data/attendance_models.dart';
import 'package:eqourse_work/features/attendance/data/correction_models.dart';
import 'package:eqourse_work/features/attendance/ui/attendance_screen.dart';
import 'package:eqourse_work/features/attendance/ui/correction_screen.dart';
import 'package:eqourse_work/features/auth/data/auth_models.dart';
import 'package:eqourse_work/features/leave/data/leave_api.dart';
import 'package:eqourse_work/features/leave/data/leave_models.dart';
import 'package:eqourse_work/features/leave/ui/leave_apply_screen.dart';
import 'package:eqourse_work/l10n/app_localizations.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';

class _TestSession extends SessionController {
  @override
  Session? build() => const Session(
    host: 'https://work.eqourse.com',
    user: SignedInUser(id: 42, fullName: 'Arun Menon'),
    capabilities: Capabilities(role: 'employee', permissions: {}, features: {}),
    isCleartext: false,
    geoFencingEnabled: false,
    faceDetectionEnabled: false,
  );
}

class _FakeLeaveApi extends LeaveApi {
  _FakeLeaveApi() : super(Dio());

  LeaveApplication? submitted;

  @override
  Future<int?> apply(LeaveApplication application, int employeeId) async {
    submitted = application;
    return 77;
  }
}

class _FakeAttendanceApi extends AttendanceApi {
  _FakeAttendanceApi() : super(Dio());

  AttendanceCorrection? missedPunch;
  bool fetchDayCalled = false;

  @override
  Future<Map<String, dynamic>> fetchDay(int id) async {
    fetchDayCalled = true;
    return {};
  }

  @override
  Future<void> createMissedPunch(AttendanceCorrection correction) async {
    missedPunch = correction;
  }
}

Widget _wrap({required List<Override> overrides, required GoRouter router}) =>
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: buildAppTheme(),
        localizationsDelegates: const [
          AppL10n.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppL10n.supportedLocales,
        routerConfig: router,
        builder: (_, child) => ToastHost(child: child!),
      ),
    );

void main() {
  testWidgets(
    'LeaveApplyScreen shows Pay preference for shared casual leave and updates note',
    (tester) async {
      tester.view.physicalSize = const Size(402 * 3, 874 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final api = _FakeLeaveApi();
      final casual = const LeaveBalance(
        id: 1,
        type: LeaveType(id: 1, name: 'Casual Leave'),
        availableDays: 1,
        carryforwardDays: 0,
        usesSharedBalance: true,
      );

      final router = GoRouter(
        initialLocation: '/time/leave/apply',
        routes: [
          GoRoute(
            path: '/time/leave',
            builder: (_, _) => const SizedBox(),
            routes: [
              GoRoute(
                path: 'apply',
                builder: (_, _) => const LeaveApplyScreen(),
              ),
            ],
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap(
          router: router,
          overrides: [
            sessionProvider.overrideWith(_TestSession.new),
            leaveApiProvider.overrideWithValue(api),
            leaveBalancesProvider.overrideWith((ref) async => [casual]),
            leaveOverviewProvider.overrideWith(
              (ref) async => LeaveOverview(
                balances: [casual],
                requests: const [],
                holidays: const [],
              ),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('PAY PREFERENCE'), findsOneWidget);
      expect(find.text('Use balance first'), findsOneWidget);
      expect(find.text('Mark unpaid'), findsOneWidget);

      // Pick 15 -> 17 (3 days) first, while calendar is centered on screen.
      await tester.ensureVisible(find.text('15').first);
      await tester.tap(find.text('15').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('17').first);
      await tester.tap(find.text('17').first);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Mark unpaid'));
      await tester.tap(find.text('Mark unpaid'));
      await tester.pumpAndSettle();
      expect(
        find.text('Marked unpaid — your paid balance stays untouched.'),
        findsOneWidget,
      );
      expect(find.textContaining('server may refuse it'), findsNothing);

      // Switch back to Use balance first across 3 days (> 1d balance) -> split note.
      await tester.tap(find.text('Use balance first'));
      await tester.pumpAndSettle();
      expect(
        find.text('About 1 paid · 2 unpaid (extra days covered as unpaid).'),
        findsOneWidget,
      );
      expect(find.textContaining('server may refuse it'), findsNothing);

      await tester.dragUntilVisible(
        find.byType(TextField),
        find.byType(ListView),
        const Offset(0, -300),
      );
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Personal work');
      await tester.pump();
      await tester.dragUntilVisible(
        find.text('Submit request'),
        find.byType(ListView),
        const Offset(0, -300),
      );
      await tester.tap(find.text('Submit request'));
      await tester.pumpAndSettle();

      expect(api.submitted?.payPreference, 'balance');
    },
  );

  testWidgets(
    'AttendanceScreen navigates to Missed punch and submits cleanly',
    (tester) async {
      tester.view.physicalSize = const Size(402 * 3, 874 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      final api = _FakeAttendanceApi();
      final overview = AttendanceOverview(
        month: DateTime(2026, 12),
        hourAccount: const HourAccount(
          month: 'December',
          year: '2026',
          workedHours: '40:00',
          pendingHours: '120:00',
          overtime: '00:00',
        ),
        days: const Paged<AttendanceDay>(results: [], count: 0),
      );

      final router = GoRouter(
        initialLocation: '/time',
        routes: [
          GoRoute(path: '/time', builder: (_, _) => const AttendanceScreen()),
          GoRoute(
            path: '/time/missed-punch',
            builder: (_, _) => const CorrectionScreen(),
          ),
        ],
      );

      await tester.pumpWidget(
        _wrap(
          router: router,
          overrides: [
            sessionProvider.overrideWith(_TestSession.new),
            attendanceApiProvider.overrideWithValue(api),
            attendanceOverviewProvider.overrideWith((ref) async => overview),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Missed punch'), findsOneWidget);
      await tester.tap(find.text('Missed punch'));
      await tester.pumpAndSettle();

      expect(find.text('Request attendance'), findsOneWidget);
      expect(api.fetchDayCalled, isFalse);

      await tester.enterText(find.byType(TextField), 'Left phone in cab');
      await tester.pump();
      await tester.tap(find.text('Request attendance'));
      await tester.pumpAndSettle();

      expect(api.missedPunch, isNotNull);
      expect(api.missedPunch!.attendanceId, isNull);
      expect(api.missedPunch!.reason, 'Left phone in cab');
    },
  );
}
