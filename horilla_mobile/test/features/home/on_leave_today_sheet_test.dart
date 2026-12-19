import 'package:eqourse_work/features/auth/data/auth_models.dart';
import 'package:eqourse_work/features/home/data/home_api.dart';
import 'package:eqourse_work/features/home/data/home_models.dart';
import 'package:eqourse_work/features/home/ui/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

void main() {
  testWidgets(
    'tapping On leave today opens popup with all colleagues instead of /team',
    (tester) async {
      tester.view
        ..physicalSize = const Size(393, 852)
        ..devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final homeData = HomeData(
        user: const SignedInUser(id: 7, fullName: 'Bhavesh Kumar'),
        capabilities: const Capabilities(
          role: 'manager',
          permissions: {},
          features: {'leave': true, 'attendance': true},
        ),
        punch: PunchState(isClockedIn: false),
        geofence: GeofenceState(enabled: false),
        today: TodayTotals.zero,
        onLeaveToday: const [
          ColleagueOnLeave(id: 12, name: 'Ananya Rao', leaveType: 'Sick Leave'),
          ColleagueOnLeave(
            id: 18,
            name: 'Rohan Verma',
            leaveType: 'Casual Leave',
          ),
        ],
        unreadNotifications: 0,
      );

      var navigatedToTeam = false;
      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/team',
            builder: (context, state) {
              navigatedToTeam = true;
              return const Scaffold(body: Text('Team Tab'));
            },
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [homeProvider.overrideWith((ref) async => homeData)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('On leave today'), findsOneWidget);
      await tester.ensureVisible(find.text('2 people →'));
      await tester.tap(find.text('2 people →'));
      await tester.pumpAndSettle();

      expect(navigatedToTeam, isFalse);
      expect(find.text('2 AWAY'), findsOneWidget);
      expect(find.text('Ananya Rao'), findsOneWidget);
      expect(find.text('Rohan Verma'), findsOneWidget);
      expect(find.text('Casual Leave'), findsWidgets);
    },
  );
}
