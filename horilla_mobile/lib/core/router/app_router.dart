/// Routes.
///
/// Two structural decisions worth knowing:
///
/// * The five tabs are branches of a [StatefulShellRoute], so a pushed detail
///   screen keeps its tab lit and each tab keeps its own back stack. A screen
///   like `leave_apply` lives inside the Time branch and needs no knowledge
///   that it should keep Time selected.
/// * The three screens the handoff hides the tab bar on -- signin, punch and
///   apply_job -- are top-level routes *outside* the shell. The bar is absent
///   because it is genuinely not in the tree, rather than present-but-hidden
///   behind a flag that can drift.
library;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/announcements/ui/announcements_screen.dart';
import '../../features/auth/ui/sign_in_screen.dart';
import '../../features/approvals/ui/approvals_screen.dart';
import '../../features/approvals/ui/time_review_screen.dart';
import '../../features/attendance/data/attendance_models.dart';
import '../../features/attendance/ui/attendance_screen.dart';
import '../../features/attendance/ui/correction_screen.dart';
import '../../features/employee/ui/directory_screen.dart';
import '../../features/employee/ui/me_screen.dart';
import '../../features/employee/ui/personal_info_screen.dart';
import '../../features/facedetection/ui/face_enrolment_screen.dart';
import '../../features/punch/ui/punch_photo_capture_screen.dart';
import '../../features/home/data/home_models.dart';
import '../../features/home/ui/home_screen.dart';
import '../../features/punch/ui/punch_screen.dart';
import '../../features/leave/ui/leave_allocation_screen.dart';
import '../../features/leave/ui/leave_apply_screen.dart';
import '../../features/leave/ui/leave_screen.dart';
import '../../features/notifications/ui/notifications_screen.dart';
import '../../features/payroll/ui/payslip_detail_screen.dart';
import '../../features/payroll/ui/payslips_screen.dart';
import '../../features/performance/ui/performance_screen.dart';
import '../../features/projects/ui/project_detail_screen.dart';
import '../../features/projects/ui/projects_screen.dart';
import '../../features/requests/data/helpdesk_models.dart';
import '../../features/requests/ui/asset_request_screen.dart';
import '../../features/requests/ui/day_off_work_screen.dart';
import '../../features/requests/ui/flexible_wfh_screen.dart';
import '../../features/requests/ui/helpdesk_screen.dart';
import '../../features/requests/ui/office_wfh_screen.dart';
import '../../features/requests/ui/reimburse_screen.dart';
import '../../features/requests/ui/requests_screen.dart';
import '../../features/requests/ui/shift_request_screen.dart';
import '../../features/requests/ui/ticket_detail_screen.dart';
import '../../features/shell/ui/app_shell.dart';
import '../../features/team/ui/team_screen.dart';
import '../scope.dart';
import '../theme/tokens.dart';
import '../../shared/widgets/not_in_this_build_screen.dart';

final _rootKey = GlobalKey<NavigatorState>();

CustomTransitionPage<void> _fadeSlidePage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 180),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.04, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

CustomTransitionPage<void> _punchSheetPage(GoRouterState state, Widget child) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    opaque: false,
    barrierColor: AppColors.ink.withValues(alpha: 0.72),
    transitionDuration: const Duration(milliseconds: 240),
    reverseTransitionDuration: const Duration(milliseconds: 200),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: CurvedAnimation(
          parent: animation,
          curve: const Interval(0.0, 0.5, curve: Curves.easeOut),
        ),
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 1),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

/// Screens reachable without a session. Everything else redirects to sign-in.
const _publicRoutes = {'/signin'};

/// [isSignedIn] is read on every navigation, and [refreshOn] tells the router
/// when to re-evaluate -- so a session lost mid-use (a refresh token that no
/// longer works, or an explicit sign-out) bounces to sign-in wherever the
/// user happens to be, rather than leaving them on a screen that can no
/// longer load anything.
GoRouter buildRouter({
  String initialLocation = '/signin',
  bool Function()? isSignedIn,
  Listenable? refreshOn,
}) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: initialLocation,
    refreshListenable: refreshOn,
    redirect: isSignedIn == null
        ? null
        : (context, state) {
            final signedIn = isSignedIn();
            final atPublicRoute = _publicRoutes.contains(state.matchedLocation);

            if (!signedIn && !atPublicRoute) return '/signin';
            if (signedIn && atPublicRoute) return '/home';
            return null;
          },
    routes: [
      GoRoute(
        path: '/signin',
        builder: (context, state) =>
            SignInScreen(onSignedIn: () => context.go('/home')),
      ),

      // Tab-bar-hidden, and outside the shell for that reason.
      GoRoute(
        path: '/punch',
        pageBuilder: (context, state) {
          // Passed as extra rather than re-fetched: home already knows the
          // punch state and the fence, and a second fetch here would let the
          // two screens disagree about which way the punch goes.
          final args = state.extra;
          return _punchSheetPage(
            state,
            PunchScreen(
              isClockingIn: args is PunchArgs ? args.isClockingIn : true,
              geofence: args is PunchArgs
                  ? args.geofence
                  : const GeofenceState(enabled: false),
              today: args is PunchArgs ? args.today : TodayTotals.zero,
              clockInTime: args is PunchArgs ? args.clockInTime : null,
              attendancePaused: args is PunchArgs
                  ? args.attendancePaused
                  : false,
            ),
          );
        },
        routes: [
          GoRoute(
            path: 'face-check',
            pageBuilder: (context, state) =>
                _fadeSlidePage(state, const PunchPhotoCaptureScreen()),
          ),
        ],
      ),

      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            AppShell(navigationShell: navigationShell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'notifications',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const NotificationsScreen()),
                  ),
                  GoRoute(
                    path: 'announcements',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const AnnouncementsScreen()),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) => _fadeSlidePage(
                          state,
                          AnnouncementDetailScreen(
                            announcementId:
                                int.tryParse(
                                  state.pathParameters['id'] ?? '',
                                ) ??
                                0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/time',
                builder: (context, state) => const AttendanceScreen(),
                routes: [
                  GoRoute(
                    path: 'correction',
                    pageBuilder: (context, state) {
                      // The day comes from the row that was tapped; there is
                      // no useful screen here without one.
                      final day = state.extra;
                      if (day is! AttendanceDay) {
                        return _fadeSlidePage(state, const AttendanceScreen());
                      }
                      return _fadeSlidePage(state, CorrectionScreen(day: day));
                    },
                  ),
                  GoRoute(
                    path: 'missed-punch',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const CorrectionScreen()),
                  ),
                  GoRoute(
                    path: 'leave',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const LeaveScreen()),
                    routes: [
                      // Inside the Time branch, so applying for leave keeps
                      // the Time tab lit -- the handoff's group rule.
                      GoRoute(
                        path: 'apply',
                        pageBuilder: (context, state) =>
                            _fadeSlidePage(state, const LeaveApplyScreen()),
                      ),
                      GoRoute(
                        path: 'allocation',
                        pageBuilder: (context, state) => _fadeSlidePage(
                          state,
                          const LeaveAllocationScreen(),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              // Registered even when switched off, so branch indices stay
              // stable and re-enabling a module is one flag rather than a
              // renumbering exercise.
              GoRoute(
                path: '/requests',
                builder: (context, state) => Modules.requests
                    ? const RequestsScreen()
                    : const NotInThisBuildScreen(title: 'Requests'),
                routes: [
                  GoRoute(
                    path: 'payslips',
                    pageBuilder: (context, state) => _fadeSlidePage(
                      state,
                      Modules.payroll
                          ? const PayslipsScreen()
                          : const NotInThisBuildScreen(title: 'Payslips'),
                    ),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) => _fadeSlidePage(
                          state,
                          Modules.payroll
                              ? PayslipDetailScreen(
                                  payslipId:
                                      int.tryParse(
                                        state.pathParameters['id'] ?? '',
                                      ) ??
                                      0,
                                )
                              : const NotInThisBuildScreen(title: 'Payslip'),
                        ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'shift-request',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const ShiftRequestScreen()),
                  ),
                  GoRoute(
                    path: 'flexible-wfh',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const FlexibleWFHScreen()),
                  ),
                  GoRoute(
                    path: 'office-wfh',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const OfficeWfhScreen()),
                  ),
                  GoRoute(
                    path: 'day-off-work',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const DayOffWorkScreen()),
                  ),
                  GoRoute(
                    path: 'short-breaks',
                    pageBuilder: (context, state) => _fadeSlidePage(
                      state,
                      const FlexibleWFHScreen(shortBreak: true),
                    ),
                  ),
                  GoRoute(
                    path: 'asset',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const AssetRequestScreen()),
                  ),
                  GoRoute(
                    path: 'reimburse',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const ReimburseScreen()),
                  ),
                  GoRoute(
                    path: 'helpdesk',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const HelpdeskScreen()),
                    routes: [
                      GoRoute(
                        path: ':id',
                        pageBuilder: (context, state) {
                          final id =
                              int.tryParse(state.pathParameters['id'] ?? '') ??
                              0;
                          final ticket = state.extra is SupportTicket
                              ? state.extra as SupportTicket
                              : null;
                          return _fadeSlidePage(
                            state,
                            TicketDetailScreen(
                              ticketId: id,
                              initialTicket: ticket,
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/team',
                // Managers land on their team; everyone else on the
                // directory, which is all this tab ever was for them.
                builder: (context, state) => Modules.employee
                    ? const TeamTab()
                    : const NotInThisBuildScreen(title: 'Team'),
                routes: [
                  GoRoute(
                    path: 'approvals',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const ApprovalsScreen()),
                  ),
                  GoRoute(
                    path: 'time-review',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const TimeReviewScreen()),
                  ),
                  GoRoute(
                    path: 'directory',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const DirectoryScreen()),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/me',
                builder: (context, state) => const MeScreen(),
                routes: [
                  GoRoute(
                    path: 'personal-information',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const PersonalInfoScreen()),
                  ),
                  GoRoute(
                    path: 'face-enrolment',
                    pageBuilder: (context, state) =>
                        _fadeSlidePage(state, const FaceEnrolmentScreen()),
                  ),
                  if (Modules.performance)
                    GoRoute(
                      path: 'performance',
                      pageBuilder: (context, state) =>
                          _fadeSlidePage(state, const PerformanceScreen()),
                    ),
                  if (Modules.project)
                    GoRoute(
                      path: 'projects',
                      pageBuilder: (context, state) =>
                          _fadeSlidePage(state, const ProjectsScreen()),
                      routes: [
                        GoRoute(
                          path: ':id',
                          pageBuilder: (context, state) {
                            final id =
                                int.tryParse(
                                  state.pathParameters['id'] ?? '',
                                ) ??
                                0;
                            return _fadeSlidePage(
                              state,
                              ProjectDetailScreen(projectId: id),
                            );
                          },
                        ),
                      ],
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
  );
}
