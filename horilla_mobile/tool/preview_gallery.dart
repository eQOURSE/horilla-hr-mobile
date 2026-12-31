/// Renders Update #1 UI preview PNGs from fixed sample data.
///
///     flutter test --no-pub tool/preview_gallery.dart
///
/// Writes PNGs to the coordinator's brain previews directory so every updated
/// screen can be visually inspected without a device, server, or sign-in.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:eqourse_work/app.dart';
import 'package:eqourse_work/core/api/api_client.dart';
import 'package:eqourse_work/core/auth/session.dart';
import 'package:eqourse_work/core/auth/token_store.dart';
import 'package:eqourse_work/core/theme/tokens.dart';
import 'package:eqourse_work/features/home/data/home_models.dart';
import 'package:eqourse_work/features/punch/data/location_service.dart';
import 'package:eqourse_work/features/punch/ui/punch_screen.dart';
import 'package:eqourse_work/features/requests/data/requests_api.dart';
import 'package:eqourse_work/main_preview.dart';
import 'package:eqourse_work/shared/widgets/app_button.dart';
import 'package:eqourse_work/shared/widgets/app_top_bar.dart';
import 'package:eqourse_work/shared/widgets/biometric_frame.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

const _outputDir =
    r'C:\Users\yobha\.gemini\antigravity\brain\91b8bfa8-6dd1-4aec-b28d-2149886bb0f3\previews';

final _punchExtra = PunchArgs(
  isClockingIn: false,
  geofence: const GeofenceState(
    enabled: true,
    latitude: 12.9716,
    longitude: 77.5946,
    radiusInMeters: 150,
  ),
  today: const TodayTotals(
    worked: '03:12:40',
    breakTime: '00:30:00',
    overtime: '00:45:00',
  ),
  clockInTime: '09:04',
);

final List<(String name, String path, Object? extra)> _shots = [
  ('home', '/home', null),
  ('punch', '/punch', _punchExtra),
  ('attendance', '/time', null),
  ('missed-punch', '/time/missed-punch', null),
  ('leave', '/time/leave', null),
  ('leave-detail', '/time/leave', null),
  ('leave-apply', '/time/leave/apply', null),
  ('requests', '/requests', null),
  ('helpdesk', '/requests/helpdesk', null),
  ('helpdesk-detail', '/requests/helpdesk/104', null),
  ('flexible-wfh', '/requests/flexible-wfh', null),
  ('office-wfh', '/requests/office-wfh', null),
  ('day-off-work', '/requests/day-off-work', null),
  ('approvals', '/team/approvals', null),
  ('approvals-attendance', '/team/approvals', null),
  ('time-review', '/team/time-review', null),
  ('me', '/me', null),
  ('performance-daily-work', '/me/performance', null),
  ('performance-report-cards', '/me/performance', null),
  ('performance-okrs', '/me/performance', null),
  ('performance-kr-detail', '/me/performance', null),
  ('performance-feedback', '/me/performance', null),
  ('performance-meetings', '/me/performance', null),
  ('payslip-detail', '/requests/payslips/42', null),
  ('home-on-leave-today', '/home', null),
  ('reimburse-receipt', '/requests/reimburse', null),
  ('work-projects', '/me/projects', null),
  ('work-project-detail', '/me/projects/7', null),
];

class _PreviewLocationService implements LocationService {
  const _PreviewLocationService();

  @override
  Future<Coordinates> current() async => Coordinates(
    latitude: 12.9719,
    longitude: 77.5949,
    accuracy: 11.4,
    capturedAt: DateTime.now(),
  );
}

ApiClient _buildPreviewApiClient() {
  final dio = Dio();
  final client = ApiClient(
    tokenStore: TokenStore(),
    onSessionLost: () {},
    dio: dio,
  );
  dio.interceptors.insert(
    0,
    InterceptorsWrapper(
      onRequest: (options, handler) {
        final path = options.path;
        if (path == '/project/work-projects/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'portfolio': {'total': 3, 'active': 2, 'overdue': 1},
                'statuses': [
                  {'value': 'new', 'label': 'New'},
                  {'value': 'in_progress', 'label': 'In Progress'},
                  {'value': 'on_hold', 'label': 'On Hold'},
                  {'value': 'completed', 'label': 'Completed'},
                ],
                'people': [
                  {'id': 1, 'name': 'Nisha Prakash'},
                  {'id': 2, 'name': 'Neha Gupta'},
                  {'id': 3, 'name': 'Kartik Sharma'},
                  {'id': 4, 'name': 'Harshmeet Singh'},
                ],
                'next_tasks': [
                  {
                    'id': 91,
                    'title': 'Finalize Android v42 release',
                    'status': 'in_progress',
                    'status_label': 'In Progress',
                    'end_date': '2026-12-31',
                    'overdue': false,
                    'project_id': 7,
                    'project_title': 'Mobile v2 Rollout',
                  },
                  {
                    'id': 94,
                    'title': 'Audit payroll webhook retries',
                    'status': 'to_do',
                    'status_label': 'To Do',
                    'end_date': '2027-01-04',
                    'overdue': false,
                    'project_id': 9,
                    'project_title': 'Ops Reliability',
                  },
                ],
                'projects': [
                  {
                    'id': 7,
                    'title': 'Mobile v2 Rollout',
                    'description':
                        'Feature parity sprint for Attendance, Daily Work, and Projects.',
                    'status': 'in_progress',
                    'status_label': 'In Progress',
                    'start_date': '2026-12-01',
                    'end_date': '2027-01-15',
                    'task_total': 8,
                    'task_complete': 6,
                    'progress': 75,
                    'can_manage': true,
                    'managers': [
                      {'id': 1, 'name': 'Nisha Prakash'},
                    ],
                    'team_members': [
                      {'id': 2, 'name': 'Neha Gupta'},
                      {'id': 3, 'name': 'Kartik Sharma'},
                      {'id': 4, 'name': 'Harshmeet Singh'},
                    ],
                  },
                  {
                    'id': 8,
                    'title': 'Payroll Automation',
                    'description':
                        'One-tap payslip PDFs and automated transfer sheet checks.',
                    'status': 'completed',
                    'status_label': 'Completed',
                    'start_date': '2026-11-10',
                    'end_date': '2026-12-20',
                    'task_total': 5,
                    'task_complete': 5,
                    'progress': 100,
                    'can_manage': false,
                    'managers': [
                      {'id': 2, 'name': 'Neha Gupta'},
                    ],
                    'team_members': [
                      {'id': 1, 'name': 'Nisha Prakash'},
                    ],
                  },
                  {
                    'id': 9,
                    'title': 'Ops Reliability',
                    'description':
                        'Q1 server health alerts and zero-downtime deploys.',
                    'status': 'in_progress',
                    'status_label': 'In Progress',
                    'start_date': '2026-12-15',
                    'end_date': '2027-01-25',
                    'task_total': 4,
                    'task_complete': 1,
                    'progress': 25,
                    'can_manage': true,
                    'managers': [
                      {'id': 1, 'name': 'Nisha Prakash'},
                    ],
                    'team_members': [
                      {'id': 3, 'name': 'Kartik Sharma'},
                    ],
                  },
                ],
              },
            ),
          );
          return;
        }
        if (path == '/project/work-projects/7/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'project': {
                  'id': 7,
                  'title': 'Mobile v2 Rollout',
                  'description':
                      'Feature parity sprint for Attendance, Daily Work, and Projects.',
                  'status': 'in_progress',
                  'status_label': 'In Progress',
                  'start_date': '2026-12-01',
                  'end_date': '2027-01-15',
                  'task_total': 8,
                  'task_complete': 6,
                  'progress': 75,
                  'can_manage': true,
                  'managers': [
                    {'id': 1, 'name': 'Nisha Prakash'},
                  ],
                  'team_members': [
                    {'id': 2, 'name': 'Neha Gupta'},
                    {'id': 3, 'name': 'Kartik Sharma'},
                    {'id': 4, 'name': 'Harshmeet Singh'},
                  ],
                },
                'statuses': [
                  {'value': 'new', 'label': 'New'},
                  {'value': 'in_progress', 'label': 'In Progress'},
                  {'value': 'on_hold', 'label': 'On Hold'},
                  {'value': 'completed', 'label': 'Completed'},
                ],
                'task_statuses': [
                  {'value': 'to_do', 'label': 'To Do'},
                  {'value': 'in_progress', 'label': 'In Progress'},
                  {'value': 'completed', 'label': 'Completed'},
                ],
                'can_manage': true,
                'can_post': true,
                'task_counts': {'total': 8, 'complete': 6, 'overdue': 1},
                'task_progress': 75,
                'tasks': [
                  {
                    'id': 91,
                    'title': 'Finalize Android v42 release',
                    'status': 'in_progress',
                    'status_label': 'In Progress',
                    'end_date': '2026-12-31',
                    'overdue': false,
                    'project_id': 7,
                    'project_title': 'Mobile v2 Rollout',
                  },
                  {
                    'id': 92,
                    'title': 'Ship Work Projects mobile UI',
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
                  {'id': 3, 'name': 'Kartik Sharma'},
                  {'id': 4, 'name': 'Harshmeet Singh'},
                ],
                'colleagues': [
                  {'id': 1, 'name': 'Nisha Prakash'},
                  {'id': 2, 'name': 'Neha Gupta'},
                  {'id': 3, 'name': 'Kartik Sharma'},
                  {'id': 4, 'name': 'Harshmeet Singh'},
                ],
                'updates': [
                  {
                    'id': 501,
                    'author_id': 2,
                    'author_name': 'Neha Gupta',
                    'note':
                        'Work Projects REST endpoints are ready and tested across managers and team members.',
                    'created_at': '2026-12-31T08:45:00Z',
                  },
                  {
                    'id': 502,
                    'author_id': 1,
                    'author_name': 'Nisha Prakash',
                    'note':
                        'Mobile UI timeline feed, member stacks, and create/edit sheet integrated cleanly.',
                    'created_at': '2026-12-31T07:20:00Z',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (path == '/helpdesk/support/') {
          if (options.path == '/attendance/web-time-review/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_review': true,
                  'summary': {'pending': 2, 'early': 1, 'overtime': 1},
                  'pending_reviews': [
                    {
                      'id': 71,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'date': '2026-12-28',
                      'kind': 'early',
                      'kind_label': 'Early check-in',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '08:55',
                      'clock_out': '18:10',
                      'early_minutes': 35,
                      'delta_label': '35m early · 08:55 vs 09:30',
                    },
                    {
                      'id': 72,
                      'employee_id': 11,
                      'employee_name': 'Arun Menon',
                      'date': '2026-12-28',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:28',
                      'clock_out': '20:00',
                      'overtime': '01:15',
                      'overtime_seconds': 4500,
                      'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                    },
                  ],
                  'reviews': [
                    {
                      'id': 71,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'date': '2026-12-28',
                      'kind': 'early',
                      'kind_label': 'Early check-in',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '08:55',
                      'clock_out': '18:10',
                      'early_minutes': 35,
                      'delta_label': '35m early · 08:55 vs 09:30',
                    },
                    {
                      'id': 72,
                      'employee_id': 11,
                      'employee_name': 'Arun Menon',
                      'date': '2026-12-28',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:28',
                      'clock_out': '20:00',
                      'overtime': '01:15',
                      'overtime_seconds': 4500,
                      'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                    },
                    {
                      'id': 70,
                      'employee_id': 12,
                      'employee_name': 'Priya Nair',
                      'date': '2026-12-26',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'approved',
                      'status_label': 'Approved',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:31',
                      'clock_out': '19:35',
                      'overtime': '00:50',
                      'overtime_seconds': 3000,
                      'delta_label': '+50m OT · 19:35 vs 18:45',
                      'reviewed_by': 'Bhavesh AI',
                      'reviewed_at': '2026-12-27T10:15:00Z',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/day-off-work/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'portions': {'half': 'Half day', 'full': 'Full day'},
                  'can_review': true,
                  'requests': [
                    {
                      'id': 41,
                      'employee_id': 1,
                      'employee_name': 'Aarav Verma',
                      'day': '2026-12-13',
                      'portion': 'full',
                      'portion_label': 'Full day',
                      'starts_at': '09:30',
                      'ends_at': '18:30',
                      'reason':
                          'Release cutover monitoring and QA verification',
                      'status': 'approved',
                      'status_label': 'Approved',
                      'leave_credited_at': '2026-12-13T19:00:00Z',
                    },
                    {
                      'id': 42,
                      'employee_id': 1,
                      'employee_name': 'Aarav Verma',
                      'day': '2026-12-27',
                      'portion': 'half',
                      'portion_label': 'Half day',
                      'starts_at': '09:30',
                      'ends_at': '13:30',
                      'reason': 'Year-end client onboarding checklist',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'leave_credited_at': null,
                    },
                  ],
                  'pending_reviews': [
                    {
                      'id': 43,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'day': '2026-12-27',
                      'portion': 'half',
                      'portion_label': 'Half day',
                      'starts_at': '10:00',
                      'ends_at': '14:00',
                      'reason': 'Sunday support desk coverage',
                      'status': 'pending',
                      'status_label': 'Pending',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/office-wfh/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_submit': true,
                  'can_review': true,
                  'requests': [
                    {
                      'id': 31,
                      'requested_date': '2026-12-22',
                      'requested_till': '2026-12-23',
                      'description': 'Intercity travel',
                      'status': 'pending',
                    },
                  ],
                  'pending_reviews': [
                    {
                      'id': 32,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'requested_date': '2026-12-24',
                      'requested_till': '2026-12-24',
                      'description': 'Doctor follow-up',
                      'status': 'pending',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/short-breaks/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_review': true,
                  'requests': const [],
                  'pending_reviews': [
                    {
                      'id': 88,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'starts_at': '2026-12-19T11:00:00Z',
                      'ends_at': '2026-12-19T11:30:00Z',
                      'status': 'pending',
                      'reason': 'Urgent bank visit',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/daily-work/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'day': '2026-12-19',
                  'self_id': 1,
                  'can_review_team': true,
                  'document': '',
                  'progress': {'completed': 1, 'total': 2},
                  'report': {
                    'id': 5,
                    'day': '2026-12-19',
                    'rating': 4,
                    'rating_label': 'Good',
                    'manager_remarks': 'Smooth sprint progress across mobile.',
                    'rated_by_name': 'Sunil GM',
                  },
                  'people': [
                    {'id': 1, 'name': 'Bhavesh AI'},
                    {'id': 9, 'name': 'Neha Gupta'},
                  ],
                  'tasks': [
                    {
                      'id': 10,
                      'segment': 'eqourse',
                      'segment_label': 'eQOURSE',
                      'summary': 'Unified approvals & short breaks live',
                      'status': 'completed',
                      'status_label': 'Completed',
                      'effective_status': 'Completed',
                      'assigned_by_name': 'Bhavesh AI',
                    },
                    {
                      'id': 11,
                      'segment': 'tutrain',
                      'segment_label': 'Tutrain',
                      'summary': 'Verify guided Office WFH request screen',
                      'status': 'ongoing',
                      'status_label': 'On going',
                      'effective_status': 'On going',
                      'reason': 'Waiting on final QA',
                      'assigned_by_name': 'Bhavesh AI',
                    },
                  ],
                  'history': [
                    {
                      'id': 4,
                      'day': '2026-12-18',
                      'rating': 5,
                      'task_count': 3,
                    },
                  ],
                  'actions': {
                    'unfinished': const [],
                    'to_review': [
                      {
                        'id': 20,
                        'employee_name': 'Neha Gupta',
                        'segment': 'eqourse',
                        'segment_label': 'eQOURSE',
                        'summary': 'QA verification of Build 36',
                        'status': 'completed',
                        'status_label': 'Completed',
                        'effective_status': 'Awaiting review',
                      },
                    ],
                    'blockers': const [],
                    'team_reports': const [],
                  },
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/employee-objective/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 1,
                      'objective': 'Ship Mobile Update #3 (OKRs & Feedback)',
                      'objective_description':
                          'Deliver smooth OKR tracking, 360° feedback & 1:1s.',
                      'status': 'On Track',
                      'progress_percentage': 82,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                    {
                      'id': 2,
                      'objective': 'Zero Crash-Free Punch Regressions',
                      'objective_description':
                          'Keep Play Internal Testing & production > 99.5% crash-free.',
                      'status': 'On Track',
                      'progress_percentage': 94,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                    {
                      'id': 3,
                      'objective': 'Reduce Approval Turnaround < 4h',
                      'objective_description':
                          'Streamline leave and attendance manager approvals.',
                      'status': 'Behind',
                      'progress_percentage': 45,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path.contains('/employee-key-result/')) {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 101,
                      'key_result': 'Pass all 360+ Flutter & widget tests',
                      'progress_type': '%',
                      'status': 'On Track',
                      'start_value': 0,
                      'current_value': 100,
                      'target_value': 100,
                      'progress_percentage': 100,
                    },
                    {
                      'id': 102,
                      'key_result':
                          'Roll out internal pilot to 15+ team phones',
                      'progress_type': '#',
                      'status': 'On Track',
                      'start_value': 0,
                      'current_value': 12,
                      'target_value': 15,
                      'progress_percentage': 80,
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path.contains('/comment/')) {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 501,
                      'comment':
                          'Build 32 pilot verified on Kartik & Harshmeet devices.',
                      'employee_id': {
                        'id': 2,
                        'get_full_name': 'Kartik Sharma',
                      },
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/daily-work/report-cards/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'period': 'latest',
                  'start': '2026-12-01',
                  'end': '2026-12-30',
                  'company_access': true,
                  'group_label': 'My team',
                  'subject': {'id': 1, 'name': 'Nisha Prakash'},
                  'people': [
                    {'id': 1, 'name': 'Nisha Prakash'},
                    {'id': 2, 'name': 'Neha Gupta'},
                    {'id': 3, 'name': 'Arun Menon'},
                  ],
                  'summary': {
                    'days': 14,
                    'total': 42,
                    'complete': 38,
                    'pending': 4,
                    'reviews': 10,
                    'rated_days': 8,
                    'average': 4.5,
                  },
                  'cards': [
                    {
                      'id': 201,
                      'day': '2026-12-29',
                      'complete': 3,
                      'pending': 0,
                      'percent': 100,
                      'score': 5.0,
                      'document': '',
                      'reviews': [
                        {
                          'reviewer': 'Bhavesh AI',
                          'role': 'Manager',
                          'rating': 5,
                          'rating_label': 'Excellent',
                          'feedback':
                              'Time review & mobile rollout verified smoothly.',
                        },
                      ],
                      'tasks': [
                        {
                          'id': 1,
                          'segment': 'eqourse',
                          'segment_label': 'eQOURSE',
                          'summary': 'Shipped Update #9 Time Review',
                          'status': 'completed',
                          'status_label': 'Completed',
                          'effective_status': 'Completed',
                        },
                      ],
                    },
                    {
                      'id': 202,
                      'day': '2026-12-28',
                      'complete': 2,
                      'pending': 1,
                      'percent': 67,
                      'score': 4.0,
                      'document': '',
                      'reviews': const [],
                      'tasks': const [],
                    },
                  ],
                  'leaderboard': [
                    {
                      'employee_id': 2,
                      'employee_name': 'Neha Gupta',
                      'average': 4.8,
                      'rated_days': 10,
                      'complete': 28,
                      'pending': 1,
                    },
                    {
                      'employee_id': 1,
                      'employee_name': 'Nisha Prakash',
                      'average': 4.5,
                      'rated_days': 8,
                      'complete': 38,
                      'pending': 4,
                    },
                  ],
                  'teams': [
                    {
                      'name': 'Bhavesh AI',
                      'complete': 66,
                      'pending': 5,
                      'total': 71,
                      'rated_days': 18,
                      'average': 4.6,
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/feedback/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 11,
                      'review_cycle': 'Q4 2026 Self & Manager Check-in',
                      'status': 'On Track',
                      'start_date': '2026-12-01',
                      'end_date': '2026-12-28',
                      'employee_id': {
                        'id': 1,
                        'get_full_name': 'Harshmeet Singh',
                      },
                      'manager_id': {'id': 2, 'get_full_name': 'Kartik Sharma'},
                      'question_template_id': {
                        'id': 3,
                        'question_template': 'Quarterly Engineering Review',
                      },
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/meetings/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 21,
                      'title': 'Weekly Engineering 1-on-1',
                      'date': DateTime.now()
                          .add(const Duration(days: 2, hours: 11))
                          .toUtc()
                          .toIso8601String(),
                      'manager': [
                        {'id': 2, 'get_full_name': 'Kartik Sharma'},
                      ],
                      'employee_id': [
                        {'id': 1, 'get_full_name': 'Harshmeet Singh'},
                      ],
                      'response':
                          'Focus on Update #3 Performance rollout & Play Store pilot feedback.',
                      'show_response': true,
                    },
                  ],
                },
              ),
            );
            return;
          }
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: const {
                'categories': {
                  'attendance': 'Attendance or app',
                  'hr': 'Leave or HR',
                  'other': 'Other support',
                },
                'priorities': {
                  'normal': 'Normal',
                  'high': 'High',
                  'urgent': 'Urgent',
                },
                'statuses': {
                  'new': 'New',
                  'in_progress': 'In progress',
                  'resolved': 'Resolved',
                },
                'colleagues': [
                  {'id': 2, 'name': 'Kartik Sharma'},
                  {'id': 3, 'name': 'Harshmeet Singh'},
                  {'id': 4, 'name': 'Anuj HR'},
                ],
                'can_view_company': true,
                'assigned': [
                  {
                    'id': 104,
                    'title': 'VPN & biometric sync check for new joinee',
                    'description':
                        'Need face enrolment + attendance shift check before Monday.',
                    'category': 'Attendance or app',
                    'category_key': 'attendance',
                    'priority': 'urgent',
                    'priority_label': 'Urgent',
                    'due_date': '2026-12-22',
                    'status': 'in_progress',
                    'status_label': 'In progress',
                    'my_status': 'new',
                    'is_assignee': true,
                    'employee_name': 'Arun Menon',
                    'assignee_name': 'Kartik Sharma',
                    'assignees': [
                      {
                        'id': 2,
                        'name': 'Kartik Sharma',
                        'status': 'resolved',
                        'status_label': 'Resolved',
                      },
                      {
                        'id': 3,
                        'name': 'Harshmeet Singh',
                        'status': 'new',
                        'status_label': 'New',
                      },
                    ],
                    'reply_count': 2,
                    'created_at': '2026-12-18T10:15:00Z',
                  },
                ],
                'tickets': [
                  {
                    'id': 201,
                    'title': 'Reimbursement receipt upload check',
                    'description':
                        'Confirming PDF expense receipt format for December claim.',
                    'category': 'Leave or HR',
                    'category_key': 'hr',
                    'priority': 'high',
                    'priority_label': 'High',
                    'due_date': '2026-12-24',
                    'status': 'new',
                    'status_label': 'New',
                    'my_status': 'new',
                    'is_assignee': false,
                    'employee_name': 'You',
                    'assignee_name': 'Anuj HR',
                    'assignees': [
                      {
                        'id': 4,
                        'name': 'Anuj HR',
                        'status': 'new',
                        'status_label': 'New',
                      },
                    ],
                    'reply_count': 1,
                    'created_at': '2026-12-18T14:20:00Z',
                  },
                  {
                    'id': 198,
                    'title': 'December HRA tax exemption query',
                    'description':
                        'Confirming whether November rent receipts carry forward.',
                    'category': 'Leave or HR',
                    'category_key': 'hr',
                    'priority': 'normal',
                    'priority_label': 'Normal',
                    'status': 'resolved',
                    'status_label': 'Resolved',
                    'my_status': 'resolved',
                    'is_assignee': false,
                    'employee_name': 'You',
                    'assignee_name': 'Anuj HR',
                    'reply_count': 3,
                    'created_at': '2026-12-10T09:00:00Z',
                  },
                ],
                'company_tickets': [
                  {
                    'id': 104,
                    'title': 'VPN & biometric sync check for new joinee',
                    'description':
                        'Need face enrolment + attendance shift check before Monday.',
                    'category': 'Attendance or app',
                    'priority': 'urgent',
                    'priority_label': 'Urgent',
                    'due_date': '2026-12-22',
                    'status': 'in_progress',
                    'status_label': 'In progress',
                    'employee_name': 'Arun Menon',
                    'assignee_name': 'Kartik Sharma',
                    'reply_count': 2,
                  },
                ],
              },
            ),
          );
          return;
        }
        if (path == '/helpdesk/support/104/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: const {
                'ticket': {
                  'id': 104,
                  'title': 'VPN & biometric sync check for new joinee',
                  'description':
                      'Need face enrolment + attendance shift check before Monday onboarding.',
                  'category': 'Attendance or app',
                  'priority': 'urgent',
                  'priority_label': 'Urgent',
                  'due_date': '2026-12-22',
                  'status': 'in_progress',
                  'status_label': 'In progress',
                  'my_status': 'new',
                  'is_assignee': true,
                  'employee_name': 'Arun Menon',
                  'assignee_name': 'Kartik Sharma',
                  'assignees': [
                    {
                      'id': 2,
                      'name': 'Kartik Sharma',
                      'status': 'resolved',
                      'status_label': 'Resolved',
                      'completed_at': '2026-12-18T12:10:00Z',
                    },
                    {
                      'id': 3,
                      'name': 'Harshmeet Singh',
                      'status': 'new',
                      'status_label': 'New',
                    },
                  ],
                  'reply_count': 2,
                  'created_at': '2026-12-18T10:15:00Z',
                },
                'is_assignee': true,
                'personal_status': 'new',
                'replies': [
                  {
                    'id': 1,
                    'author_id': 2,
                    'author_name': 'Kartik Sharma',
                    'is_mine': false,
                    'message':
                        'Provisioned VPN profile and verified SSO login.',
                    'created_at': '2026-12-18T12:08:00Z',
                  },
                  {
                    'id': 2,
                    'author_id': 3,
                    'author_name': 'Harshmeet Singh',
                    'is_mine': true,
                    'message':
                        'Checking shift assignment and face enrolment now.',
                    'created_at': '2026-12-18T12:45:00Z',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (path == '/attendance/flexible-wfh/' ||
            path == '/attendance/short-breaks/') {
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          if (options.path == '/attendance/web-time-review/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_review': true,
                  'summary': {'pending': 2, 'early': 1, 'overtime': 1},
                  'pending_reviews': [
                    {
                      'id': 71,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'date': '2026-12-28',
                      'kind': 'early',
                      'kind_label': 'Early check-in',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '08:55',
                      'clock_out': '18:10',
                      'early_minutes': 35,
                      'delta_label': '35m early · 08:55 vs 09:30',
                    },
                    {
                      'id': 72,
                      'employee_id': 11,
                      'employee_name': 'Arun Menon',
                      'date': '2026-12-28',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:28',
                      'clock_out': '20:00',
                      'overtime': '01:15',
                      'overtime_seconds': 4500,
                      'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                    },
                  ],
                  'reviews': [
                    {
                      'id': 71,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'date': '2026-12-28',
                      'kind': 'early',
                      'kind_label': 'Early check-in',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '08:55',
                      'clock_out': '18:10',
                      'early_minutes': 35,
                      'delta_label': '35m early · 08:55 vs 09:30',
                    },
                    {
                      'id': 72,
                      'employee_id': 11,
                      'employee_name': 'Arun Menon',
                      'date': '2026-12-28',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:28',
                      'clock_out': '20:00',
                      'overtime': '01:15',
                      'overtime_seconds': 4500,
                      'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                    },
                    {
                      'id': 70,
                      'employee_id': 12,
                      'employee_name': 'Priya Nair',
                      'date': '2026-12-26',
                      'kind': 'overtime',
                      'kind_label': 'Overtime',
                      'status': 'approved',
                      'status_label': 'Approved',
                      'shift_start': '09:30',
                      'shift_end': '18:45',
                      'clock_in': '09:31',
                      'clock_out': '19:35',
                      'overtime': '00:50',
                      'overtime_seconds': 3000,
                      'delta_label': '+50m OT · 19:35 vs 18:45',
                      'reviewed_by': 'Bhavesh AI',
                      'reviewed_at': '2026-12-27T10:15:00Z',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/day-off-work/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'portions': {'half': 'Half day', 'full': 'Full day'},
                  'can_review': true,
                  'requests': [
                    {
                      'id': 41,
                      'employee_id': 1,
                      'employee_name': 'Aarav Verma',
                      'day': '2026-12-13',
                      'portion': 'full',
                      'portion_label': 'Full day',
                      'starts_at': '09:30',
                      'ends_at': '18:30',
                      'reason':
                          'Release cutover monitoring and QA verification',
                      'status': 'approved',
                      'status_label': 'Approved',
                      'leave_credited_at': '2026-12-13T19:00:00Z',
                    },
                    {
                      'id': 42,
                      'employee_id': 1,
                      'employee_name': 'Aarav Verma',
                      'day': '2026-12-27',
                      'portion': 'half',
                      'portion_label': 'Half day',
                      'starts_at': '09:30',
                      'ends_at': '13:30',
                      'reason': 'Year-end client onboarding checklist',
                      'status': 'pending',
                      'status_label': 'Pending',
                      'leave_credited_at': null,
                    },
                  ],
                  'pending_reviews': [
                    {
                      'id': 43,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'day': '2026-12-27',
                      'portion': 'half',
                      'portion_label': 'Half day',
                      'starts_at': '10:00',
                      'ends_at': '14:00',
                      'reason': 'Sunday support desk coverage',
                      'status': 'pending',
                      'status_label': 'Pending',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/office-wfh/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_submit': true,
                  'can_review': true,
                  'requests': [
                    {
                      'id': 31,
                      'requested_date': '2026-12-22',
                      'requested_till': '2026-12-23',
                      'description': 'Intercity travel',
                      'status': 'pending',
                    },
                  ],
                  'pending_reviews': [
                    {
                      'id': 32,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'requested_date': '2026-12-24',
                      'requested_till': '2026-12-24',
                      'description': 'Doctor follow-up',
                      'status': 'pending',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/attendance/short-breaks/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'can_review': true,
                  'requests': const [],
                  'pending_reviews': [
                    {
                      'id': 88,
                      'employee_id': 9,
                      'employee_name': 'Neha Gupta',
                      'starts_at': '2026-12-19T11:00:00Z',
                      'ends_at': '2026-12-19T11:30:00Z',
                      'status': 'pending',
                      'reason': 'Urgent bank visit',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/daily-work/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'day': '2026-12-19',
                  'self_id': 1,
                  'can_review_team': true,
                  'document': '',
                  'progress': {'completed': 1, 'total': 2},
                  'report': {
                    'id': 5,
                    'day': '2026-12-19',
                    'rating': 4,
                    'rating_label': 'Good',
                    'manager_remarks': 'Smooth sprint progress across mobile.',
                    'rated_by_name': 'Sunil GM',
                  },
                  'people': [
                    {'id': 1, 'name': 'Bhavesh AI'},
                    {'id': 9, 'name': 'Neha Gupta'},
                  ],
                  'tasks': [
                    {
                      'id': 10,
                      'segment': 'eqourse',
                      'segment_label': 'eQOURSE',
                      'summary': 'Unified approvals & short breaks live',
                      'status': 'completed',
                      'status_label': 'Completed',
                      'effective_status': 'Completed',
                      'assigned_by_name': 'Bhavesh AI',
                    },
                    {
                      'id': 11,
                      'segment': 'tutrain',
                      'segment_label': 'Tutrain',
                      'summary': 'Verify guided Office WFH request screen',
                      'status': 'ongoing',
                      'status_label': 'On going',
                      'effective_status': 'On going',
                      'reason': 'Waiting on final QA',
                      'assigned_by_name': 'Bhavesh AI',
                    },
                  ],
                  'history': [
                    {
                      'id': 4,
                      'day': '2026-12-18',
                      'rating': 5,
                      'task_count': 3,
                    },
                  ],
                  'actions': {
                    'unfinished': const [],
                    'to_review': [
                      {
                        'id': 20,
                        'employee_name': 'Neha Gupta',
                        'segment': 'eqourse',
                        'segment_label': 'eQOURSE',
                        'summary': 'QA verification of Build 36',
                        'status': 'completed',
                        'status_label': 'Completed',
                        'effective_status': 'Awaiting review',
                      },
                    ],
                    'blockers': const [],
                    'team_reports': const [],
                  },
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/employee-objective/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 1,
                      'objective': 'Ship Mobile Update #3 (OKRs & Feedback)',
                      'objective_description':
                          'Deliver smooth OKR tracking, 360° feedback & 1:1s.',
                      'status': 'On Track',
                      'progress_percentage': 82,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                    {
                      'id': 2,
                      'objective': 'Zero Crash-Free Punch Regressions',
                      'objective_description':
                          'Keep Play Internal Testing & production > 99.5% crash-free.',
                      'status': 'On Track',
                      'progress_percentage': 94,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                    {
                      'id': 3,
                      'objective': 'Reduce Approval Turnaround < 4h',
                      'objective_description':
                          'Streamline leave and attendance manager approvals.',
                      'status': 'Behind',
                      'progress_percentage': 45,
                      'start_date': '2026-10-01',
                      'end_date': '2026-12-31',
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path.contains('/employee-key-result/')) {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 101,
                      'key_result': 'Pass all 360+ Flutter & widget tests',
                      'progress_type': '%',
                      'status': 'On Track',
                      'start_value': 0,
                      'current_value': 100,
                      'target_value': 100,
                      'progress_percentage': 100,
                    },
                    {
                      'id': 102,
                      'key_result':
                          'Roll out internal pilot to 15+ team phones',
                      'progress_type': '#',
                      'status': 'On Track',
                      'start_value': 0,
                      'current_value': 12,
                      'target_value': 15,
                      'progress_percentage': 80,
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path.contains('/comment/')) {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 501,
                      'comment':
                          'Build 32 pilot verified on Kartik & Harshmeet devices.',
                      'employee_id': {
                        'id': 2,
                        'get_full_name': 'Kartik Sharma',
                      },
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/daily-work/report-cards/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'period': 'latest',
                  'start': '2026-12-01',
                  'end': '2026-12-30',
                  'company_access': true,
                  'group_label': 'My team',
                  'subject': {'id': 1, 'name': 'Nisha Prakash'},
                  'people': [
                    {'id': 1, 'name': 'Nisha Prakash'},
                    {'id': 2, 'name': 'Neha Gupta'},
                    {'id': 3, 'name': 'Arun Menon'},
                  ],
                  'summary': {
                    'days': 14,
                    'total': 42,
                    'complete': 38,
                    'pending': 4,
                    'reviews': 10,
                    'rated_days': 8,
                    'average': 4.5,
                  },
                  'cards': [
                    {
                      'id': 201,
                      'day': '2026-12-29',
                      'complete': 3,
                      'pending': 0,
                      'percent': 100,
                      'score': 5.0,
                      'document': '',
                      'reviews': [
                        {
                          'reviewer': 'Bhavesh AI',
                          'role': 'Manager',
                          'rating': 5,
                          'rating_label': 'Excellent',
                          'feedback':
                              'Time review & mobile rollout verified smoothly.',
                        },
                      ],
                      'tasks': [
                        {
                          'id': 1,
                          'segment': 'eqourse',
                          'segment_label': 'eQOURSE',
                          'summary': 'Shipped Update #9 Time Review',
                          'status': 'completed',
                          'status_label': 'Completed',
                          'effective_status': 'Completed',
                        },
                      ],
                    },
                    {
                      'id': 202,
                      'day': '2026-12-28',
                      'complete': 2,
                      'pending': 1,
                      'percent': 67,
                      'score': 4.0,
                      'document': '',
                      'reviews': const [],
                      'tasks': const [],
                    },
                  ],
                  'leaderboard': [
                    {
                      'employee_id': 2,
                      'employee_name': 'Neha Gupta',
                      'average': 4.8,
                      'rated_days': 10,
                      'complete': 28,
                      'pending': 1,
                    },
                    {
                      'employee_id': 1,
                      'employee_name': 'Nisha Prakash',
                      'average': 4.5,
                      'rated_days': 8,
                      'complete': 38,
                      'pending': 4,
                    },
                  ],
                  'teams': [
                    {
                      'name': 'Bhavesh AI',
                      'complete': 66,
                      'pending': 5,
                      'total': 71,
                      'rated_days': 18,
                      'average': 4.6,
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/feedback/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 11,
                      'review_cycle': 'Q4 2026 Self & Manager Check-in',
                      'status': 'On Track',
                      'start_date': '2026-12-01',
                      'end_date': '2026-12-28',
                      'employee_id': {
                        'id': 1,
                        'get_full_name': 'Harshmeet Singh',
                      },
                      'manager_id': {'id': 2, 'get_full_name': 'Kartik Sharma'},
                      'question_template_id': {
                        'id': 3,
                        'question_template': 'Quarterly Engineering Review',
                      },
                    },
                  ],
                },
              ),
            );
            return;
          }
          if (options.path == '/pms/meetings/') {
            handler.resolve(
              Response<Map<String, dynamic>>(
                requestOptions: options,
                statusCode: 200,
                data: {
                  'results': [
                    {
                      'id': 21,
                      'title': 'Weekly Engineering 1-on-1',
                      'date': DateTime.now()
                          .add(const Duration(days: 2, hours: 11))
                          .toUtc()
                          .toIso8601String(),
                      'manager': [
                        {'id': 2, 'get_full_name': 'Kartik Sharma'},
                      ],
                      'employee_id': [
                        {'id': 1, 'get_full_name': 'Harshmeet Singh'},
                      ],
                      'response':
                          'Focus on Update #3 Performance rollout & Play Store pilot feedback.',
                      'show_response': true,
                    },
                  ],
                },
              ),
            );
            return;
          }
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'can_request': true,
                'can_review': true,
                'requests': [
                  {
                    'id': 12,
                    'starts_at': today
                        .add(const Duration(days: 1, hours: 10))
                        .toUtc()
                        .toIso8601String(),
                    'ends_at': today
                        .add(const Duration(days: 1, hours: 18))
                        .toUtc()
                        .toIso8601String(),
                    'status': 'approved',
                  },
                  {
                    'id': 13,
                    'starts_at': today
                        .add(const Duration(days: 3, hours: 11))
                        .toUtc()
                        .toIso8601String(),
                    'ends_at': today
                        .add(const Duration(days: 3, hours: 19))
                        .toUtc()
                        .toIso8601String(),
                    'status': 'pending',
                  },
                ],
                'pending_reviews': [
                  {
                    'id': 44,
                    'employee_name': 'Priya Nair',
                    'starts_at': today
                        .add(const Duration(days: 2, hours: 10, minutes: 30))
                        .toUtc()
                        .toIso8601String(),
                    'ends_at': today
                        .add(const Duration(days: 2, hours: 18, minutes: 30))
                        .toUtc()
                        .toIso8601String(),
                    'status': 'pending',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/attendance/web-time-review/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'can_review': true,
                'summary': {'pending': 2, 'early': 1, 'overtime': 1},
                'pending_reviews': [
                  {
                    'id': 71,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'date': '2026-12-28',
                    'kind': 'early',
                    'kind_label': 'Early check-in',
                    'status': 'pending',
                    'status_label': 'Pending',
                    'shift_start': '09:30',
                    'shift_end': '18:45',
                    'clock_in': '08:55',
                    'clock_out': '18:10',
                    'early_minutes': 35,
                    'delta_label': '35m early · 08:55 vs 09:30',
                  },
                  {
                    'id': 72,
                    'employee_id': 11,
                    'employee_name': 'Arun Menon',
                    'date': '2026-12-28',
                    'kind': 'overtime',
                    'kind_label': 'Overtime',
                    'status': 'pending',
                    'status_label': 'Pending',
                    'shift_start': '09:30',
                    'shift_end': '18:45',
                    'clock_in': '09:28',
                    'clock_out': '20:00',
                    'overtime': '01:15',
                    'overtime_seconds': 4500,
                    'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                  },
                ],
                'reviews': [
                  {
                    'id': 71,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'date': '2026-12-28',
                    'kind': 'early',
                    'kind_label': 'Early check-in',
                    'status': 'pending',
                    'status_label': 'Pending',
                    'shift_start': '09:30',
                    'shift_end': '18:45',
                    'clock_in': '08:55',
                    'clock_out': '18:10',
                    'early_minutes': 35,
                    'delta_label': '35m early · 08:55 vs 09:30',
                  },
                  {
                    'id': 72,
                    'employee_id': 11,
                    'employee_name': 'Arun Menon',
                    'date': '2026-12-28',
                    'kind': 'overtime',
                    'kind_label': 'Overtime',
                    'status': 'pending',
                    'status_label': 'Pending',
                    'shift_start': '09:30',
                    'shift_end': '18:45',
                    'clock_in': '09:28',
                    'clock_out': '20:00',
                    'overtime': '01:15',
                    'overtime_seconds': 4500,
                    'delta_label': '+1h 15m OT · 20:00 vs 18:45',
                  },
                  {
                    'id': 70,
                    'employee_id': 12,
                    'employee_name': 'Priya Nair',
                    'date': '2026-12-26',
                    'kind': 'overtime',
                    'kind_label': 'Overtime',
                    'status': 'approved',
                    'status_label': 'Approved',
                    'shift_start': '09:30',
                    'shift_end': '18:45',
                    'clock_in': '09:31',
                    'clock_out': '19:35',
                    'overtime': '00:50',
                    'overtime_seconds': 3000,
                    'delta_label': '+50m OT · 19:35 vs 18:45',
                    'reviewed_by': 'Bhavesh AI',
                    'reviewed_at': '2026-12-27T10:15:00Z',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/attendance/day-off-work/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'portions': {'half': 'Half day', 'full': 'Full day'},
                'can_review': true,
                'requests': [
                  {
                    'id': 41,
                    'employee_id': 1,
                    'employee_name': 'Aarav Verma',
                    'day': '2026-12-13',
                    'portion': 'full',
                    'portion_label': 'Full day',
                    'starts_at': '09:30',
                    'ends_at': '18:30',
                    'reason': 'Release cutover monitoring and QA verification',
                    'status': 'approved',
                    'status_label': 'Approved',
                    'leave_credited_at': '2026-12-13T19:00:00Z',
                  },
                  {
                    'id': 42,
                    'employee_id': 1,
                    'employee_name': 'Aarav Verma',
                    'day': '2026-12-27',
                    'portion': 'half',
                    'portion_label': 'Half day',
                    'starts_at': '09:30',
                    'ends_at': '13:30',
                    'reason': 'Year-end client onboarding checklist',
                    'status': 'pending',
                    'status_label': 'Pending',
                    'leave_credited_at': null,
                  },
                ],
                'pending_reviews': [
                  {
                    'id': 43,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'day': '2026-12-27',
                    'portion': 'half',
                    'portion_label': 'Half day',
                    'starts_at': '10:00',
                    'ends_at': '14:00',
                    'reason': 'Sunday support desk coverage',
                    'status': 'pending',
                    'status_label': 'Pending',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/attendance/office-wfh/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'can_submit': true,
                'can_review': true,
                'requests': [
                  {
                    'id': 31,
                    'requested_date': '2026-12-22',
                    'requested_till': '2026-12-23',
                    'description': 'Intercity travel',
                    'status': 'pending',
                  },
                ],
                'pending_reviews': [
                  {
                    'id': 32,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'requested_date': '2026-12-24',
                    'requested_till': '2026-12-24',
                    'description': 'Doctor follow-up',
                    'status': 'pending',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/attendance/short-breaks/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'can_review': true,
                'requests': const [],
                'pending_reviews': [
                  {
                    'id': 88,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'starts_at': '2026-12-19T11:00:00Z',
                    'ends_at': '2026-12-19T11:30:00Z',
                    'status': 'pending',
                    'reason': 'Urgent bank visit',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/pms/daily-work/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'day': '2026-12-19',
                'self_id': 1,
                'can_review_team': true,
                'document': '',
                'progress': {'completed': 1, 'total': 2},
                'report': {
                  'id': 5,
                  'day': '2026-12-19',
                  'rating': 4,
                  'rating_label': 'Good',
                  'manager_remarks': 'Smooth sprint progress across mobile.',
                  'rated_by_name': 'Sunil GM',
                },
                'people': [
                  {'id': 1, 'name': 'Bhavesh AI'},
                  {'id': 9, 'name': 'Neha Gupta'},
                ],
                'tasks': [
                  {
                    'id': 10,
                    'segment': 'eqourse',
                    'segment_label': 'eQOURSE',
                    'summary': 'Unified approvals & short breaks live',
                    'status': 'completed',
                    'status_label': 'Completed',
                    'effective_status': 'Completed',
                    'assigned_by_name': 'Bhavesh AI',
                  },
                  {
                    'id': 11,
                    'segment': 'tutrain',
                    'segment_label': 'Tutrain',
                    'summary': 'Verify guided Office WFH request screen',
                    'status': 'ongoing',
                    'status_label': 'On going',
                    'effective_status': 'On going',
                    'reason': 'Waiting on final QA',
                    'assigned_by_name': 'Bhavesh AI',
                  },
                ],
                'history': [
                  {'id': 4, 'day': '2026-12-18', 'rating': 5, 'task_count': 3},
                ],
                'actions': {
                  'unfinished': const [],
                  'to_review': [
                    {
                      'id': 20,
                      'employee_name': 'Neha Gupta',
                      'segment': 'eqourse',
                      'segment_label': 'eQOURSE',
                      'summary': 'QA verification of Build 36',
                      'status': 'completed',
                      'status_label': 'Completed',
                      'effective_status': 'Awaiting review',
                    },
                  ],
                  'blockers': const [],
                  'team_reports': const [],
                },
              },
            ),
          );
          return;
        }
        if (options.path == '/pms/employee-objective/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 1,
                    'objective': 'Ship Mobile Update #3 (OKRs & Feedback)',
                    'objective_description':
                        'Deliver smooth OKR tracking, 360° feedback & 1:1s.',
                    'status': 'On Track',
                    'progress_percentage': 82,
                    'start_date': '2026-10-01',
                    'end_date': '2026-12-31',
                  },
                  {
                    'id': 2,
                    'objective': 'Zero Crash-Free Punch Regressions',
                    'objective_description':
                        'Keep Play Internal Testing & production > 99.5% crash-free.',
                    'status': 'On Track',
                    'progress_percentage': 94,
                    'start_date': '2026-10-01',
                    'end_date': '2026-12-31',
                  },
                  {
                    'id': 3,
                    'objective': 'Reduce Approval Turnaround < 4h',
                    'objective_description':
                        'Streamline leave and attendance manager approvals.',
                    'status': 'Behind',
                    'progress_percentage': 45,
                    'start_date': '2026-10-01',
                    'end_date': '2026-12-31',
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path.contains('/employee-key-result/')) {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 101,
                    'key_result': 'Pass all 360+ Flutter & widget tests',
                    'progress_type': '%',
                    'status': 'On Track',
                    'start_value': 0,
                    'current_value': 100,
                    'target_value': 100,
                    'progress_percentage': 100,
                  },
                  {
                    'id': 102,
                    'key_result': 'Roll out internal pilot to 15+ team phones',
                    'progress_type': '#',
                    'status': 'On Track',
                    'start_value': 0,
                    'current_value': 12,
                    'target_value': 15,
                    'progress_percentage': 80,
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path.contains('/comment/')) {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 501,
                    'comment':
                        'Build 32 pilot verified on Kartik & Harshmeet devices.',
                    'employee_id': {'id': 2, 'get_full_name': 'Kartik Sharma'},
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/pms/daily-work/report-cards/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'period': 'latest',
                'start': '2026-12-01',
                'end': '2026-12-30',
                'company_access': true,
                'group_label': 'My team',
                'subject': {'id': 1, 'name': 'Nisha Prakash'},
                'people': [
                  {'id': 1, 'name': 'Nisha Prakash'},
                  {'id': 2, 'name': 'Neha Gupta'},
                  {'id': 3, 'name': 'Arun Menon'},
                ],
                'summary': {
                  'days': 14,
                  'total': 42,
                  'complete': 38,
                  'pending': 4,
                  'reviews': 10,
                  'rated_days': 8,
                  'average': 4.5,
                },
                'cards': [
                  {
                    'id': 201,
                    'day': '2026-12-29',
                    'complete': 3,
                    'pending': 0,
                    'percent': 100,
                    'score': 5.0,
                    'document': '',
                    'reviews': [
                      {
                        'reviewer': 'Bhavesh AI',
                        'role': 'Manager',
                        'rating': 5,
                        'rating_label': 'Excellent',
                        'feedback':
                            'Time review & mobile rollout verified smoothly.',
                      },
                    ],
                    'tasks': [
                      {
                        'id': 1,
                        'segment': 'eqourse',
                        'segment_label': 'eQOURSE',
                        'summary': 'Shipped Update #9 Time Review',
                        'status': 'completed',
                        'status_label': 'Completed',
                        'effective_status': 'Completed',
                      },
                    ],
                  },
                  {
                    'id': 202,
                    'day': '2026-12-28',
                    'complete': 2,
                    'pending': 1,
                    'percent': 67,
                    'score': 4.0,
                    'document': '',
                    'reviews': const [],
                    'tasks': const [],
                  },
                ],
                'leaderboard': [
                  {
                    'employee_id': 2,
                    'employee_name': 'Neha Gupta',
                    'average': 4.8,
                    'rated_days': 10,
                    'complete': 28,
                    'pending': 1,
                  },
                  {
                    'employee_id': 1,
                    'employee_name': 'Nisha Prakash',
                    'average': 4.5,
                    'rated_days': 8,
                    'complete': 38,
                    'pending': 4,
                  },
                ],
                'teams': [
                  {
                    'name': 'Bhavesh AI',
                    'complete': 66,
                    'pending': 5,
                    'total': 71,
                    'rated_days': 18,
                    'average': 4.6,
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/pms/feedback/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 11,
                    'review_cycle': 'Q4 2026 Self & Manager Check-in',
                    'status': 'On Track',
                    'start_date': '2026-12-01',
                    'end_date': '2026-12-28',
                    'employee_id': {
                      'id': 1,
                      'get_full_name': 'Harshmeet Singh',
                    },
                    'manager_id': {'id': 2, 'get_full_name': 'Kartik Sharma'},
                    'question_template_id': {
                      'id': 3,
                      'question_template': 'Quarterly Engineering Review',
                    },
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/pms/meetings/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 21,
                    'title': 'Weekly Engineering 1-on-1',
                    'date': DateTime.now()
                        .add(const Duration(days: 2, hours: 11))
                        .toUtc()
                        .toIso8601String(),
                    'manager': [
                      {'id': 2, 'get_full_name': 'Kartik Sharma'},
                    ],
                    'employee_id': [
                      {'id': 1, 'get_full_name': 'Harshmeet Singh'},
                    ],
                    'response':
                        'Focus on Update #3 Performance rollout & Play Store pilot feedback.',
                    'show_response': true,
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/payroll/payslip/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 42,
                    'start_date': '2026-12-01',
                    'end_date': '2026-12-31',
                    'net_pay': 86420,
                    'gross_pay': 95000,
                    'deduction': 8580,
                    'status': 'Confirmed',
                    'bank_account_check_number': 'XXXX4821',
                    'pay_head_data': {'paid_days': 21, 'unpaid_days': 0},
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/payroll/payslip/42') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'id': 42,
                'start_date': '2026-12-01',
                'end_date': '2026-12-31',
                'net_pay': 86420,
                'gross_pay': 95000,
                'deduction': 8580,
                'status': 'Confirmed',
                'bank_account_check_number': 'XXXX4821',
                'pay_head_data': {
                  'paid_days': 21,
                  'unpaid_days': 0,
                  'allowances': [
                    {'title': 'Basic Pay', 'amount': 65000},
                    {'title': 'HRA', 'amount': 30000},
                  ],
                  'deductions': [
                    {'title': 'TDS', 'amount': 8580},
                  ],
                },
              },
            ),
          );
          return;
        }
        if (options.path == '/payroll/payslip/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'results': [
                  {
                    'id': 42,
                    'start_date': '2026-12-01',
                    'end_date': '2026-12-31',
                    'net_pay': 86420,
                    'gross_pay': 95000,
                    'deduction': 8580,
                    'status': 'Confirmed',
                    'bank_account_check_number': 'XXXX4821',
                    'pay_head_data': {'paid_days': 21, 'unpaid_days': 0},
                  },
                ],
              },
            ),
          );
          return;
        }
        if (options.path == '/payroll/payslip/42') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: {
                'id': 42,
                'start_date': '2026-12-01',
                'end_date': '2026-12-31',
                'net_pay': 86420,
                'gross_pay': 95000,
                'deduction': 8580,
                'status': 'Confirmed',
                'bank_account_check_number': 'XXXX4821',
                'pay_head_data': {
                  'paid_days': 21,
                  'unpaid_days': 0,
                  'allowances': [
                    {'title': 'Basic Pay', 'amount': 65000},
                    {'title': 'HRA', 'amount': 30000},
                  ],
                  'deductions': [
                    {'title': 'TDS', 'amount': 8580},
                  ],
                },
              },
            ),
          );
          return;
        }
        handler.resolve(
          Response<Map<String, dynamic>>(
            requestOptions: options,
            statusCode: 200,
            data: const {},
          ),
        );
      },
    ),
  );
  return client;
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(
        File(f).readAsBytes().then((b) => ByteData.view(b.buffer)),
      );
    }
    await loader.load();
  }

  const fonts = 'Assets/fonts';
  await family('PlusJakartaSans', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      '$fonts/PlusJakartaSans-$w.ttf',
  ]);
  await family('JetBrainsMono', [
    for (final w in ['Regular', 'Medium', 'Bold'])
      '$fonts/JetBrainsMono-$w.ttf',
  ]);
  final sdk = File(Platform.resolvedExecutable).parent.parent.parent.parent;
  await family('MaterialIcons', [
    '${sdk.path}/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
}

void main() {
  testWidgets('Update #2 UI preview gallery', (tester) async {
    await tester.runAsync(_loadFonts);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    // iPhone 15-class logical size, rendered at 3x.
    tester.view
      ..physicalSize = const Size(1179, 2556)
      ..devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    final boundary = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: ProviderScope(
          overrides: [
            ...previewOverrides,
            apiClientProvider.overrideWithValue(_buildPreviewApiClient()),
            locationServiceProvider.overrideWithValue(
              const _PreviewLocationService(),
            ),
            canRequestFlexibleWfhProvider.overrideWith((ref) async => true),
          ],
          child: const HorillaApp(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));

    final out = Directory(_outputDir)..createSync(recursive: true);
    for (final (name, path, extra) in _shots) {
      GoRouter.of(
        tester.element(find.byType(Scaffold).first),
      ).go(path, extra: extra);
      // Settle by time because live clocks / radar pulse repeat continuously.
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Narrow Approvals to Attendance on approvals-attendance so both
      // Approve and Reject buttons on Attendance requests are visible.
      if (name == 'approvals-attendance') {
        final chip = find.text('Attendance · 1');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }

      // Tap the first request on leave-detail so the interactive Withdraw /
      // Request Cancellation bottom sheet is visible in the preview.
      if (name == 'leave-detail') {
        final wedding = find.text('Casual');
        final range = find.textContaining('2 days');
        final target = range.evaluate().isNotEmpty ? range : wedding;
        if (target.evaluate().isNotEmpty) {
          await tester.ensureVisible(target.first);
          await tester.tap(target.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }

      // Select a sample multi-day range on leave-apply to showcase the
      // connected range pill band, Pay preference card, and summary card.
      if (name == 'leave-apply') {
        final casual = find.text('Casual');
        if (casual.evaluate().isNotEmpty) {
          await tester.tap(casual.first);
          await tester.pump(const Duration(milliseconds: 100));
        }
        final d15 = find.text('15');
        final d18 = find.text('18');
        if (d15.evaluate().isNotEmpty && d18.evaluate().isNotEmpty) {
          await tester.ensureVisible(d15.first);
          await tester.tap(d15.first);
          await tester.pump(const Duration(milliseconds: 100));
          await tester.tap(d18.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }

      if (name == 'home-on-leave-today') {
        final onLeave = find.text('On leave today');
        if (onLeave.evaluate().isNotEmpty) {
          await tester.ensureVisible(onLeave.first);
          await tester.tap(onLeave.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }

      if (name == 'performance-daily-work') {
        final chip = find.textContaining('Daily Work (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-report-cards') {
        final daily = find.textContaining('Daily Work (');
        if (daily.evaluate().isNotEmpty) {
          await tester.tap(daily.first);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        final cards = find.text('Report cards');
        if (cards.evaluate().isNotEmpty) {
          await tester.ensureVisible(cards.first);
          await tester.tap(cards.first);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-kr-detail') {
        final target = find.text('Ship Mobile Update #3 (OKRs & Feedback)');
        if (target.evaluate().isNotEmpty) {
          await tester.ensureVisible(target.first);
          await tester.tap(target.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-feedback') {
        final chip = find.textContaining('Feedback (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-meetings') {
        final chip = find.textContaining('Meetings (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      if (name == 'home-on-leave-today') {
        final onLeave = find.text('On leave today');
        if (onLeave.evaluate().isNotEmpty) {
          await tester.ensureVisible(onLeave.first);
          await tester.tap(onLeave.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }

      if (name == 'performance-daily-work') {
        final chip = find.textContaining('Daily Work (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-report-cards') {
        final daily = find.textContaining('Daily Work (');
        if (daily.evaluate().isNotEmpty) {
          await tester.tap(daily.first);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        final cards = find.text('Report cards');
        if (cards.evaluate().isNotEmpty) {
          await tester.ensureVisible(cards.first);
          await tester.tap(cards.first);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-kr-detail') {
        final target = find.text('Ship Mobile Update #3 (OKRs & Feedback)');
        if (target.evaluate().isNotEmpty) {
          await tester.ensureVisible(target.first);
          await tester.tap(target.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-feedback') {
        final chip = find.textContaining('Feedback (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-meetings') {
        final chip = find.textContaining('Meetings (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      await tester.runAsync(() async {
        final image = await render.toImage(pixelRatio: 3);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        File(
          '${out.path}${Platform.pathSeparator}$name.png',
        ).writeAsBytesSync(png!.buffer.asUint8List());
      });
      if (name == 'leave-detail') {
        Navigator.of(tester.element(find.byType(Scaffold).first)).maybePop();
        await tester.pump(const Duration(milliseconds: 300));
      }
      if (name == 'home-on-leave-today') {
        final sheetLabel = find.text('Colleagues with approved leave today.');
        if (sheetLabel.evaluate().isNotEmpty) {
          Navigator.of(tester.element(sheetLabel.first)).pop();
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-daily-work') {
        final chip = find.textContaining('Daily Work (');
        if (chip.evaluate().isNotEmpty) {
          await tester.tap(chip.first);
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-report-cards') {
        final daily = find.textContaining('Daily Work (');
        if (daily.evaluate().isNotEmpty) {
          await tester.tap(daily.first);
          for (var i = 0; i < 4; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
        final cards = find.text('Report cards');
        if (cards.evaluate().isNotEmpty) {
          await tester.ensureVisible(cards.first);
          await tester.tap(cards.first);
          for (var i = 0; i < 8; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
      if (name == 'performance-kr-detail') {
        final krLabel = find.text('KEY RESULTS');
        if (krLabel.evaluate().isNotEmpty) {
          Navigator.of(tester.element(krLabel.first)).pop();
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
        }
      }
    }
    // Render a standalone preview of the enlarged 3:4 portrait biometric
    // face-check frame without touching the device camera plugin.
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            backgroundColor: AppColors.ink,
            body: Column(
              children: [
                AppTopBar(
                  title: 'Confirm your face',
                  onDark: true,
                  onBack: () {},
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpace.x16,
                      AppSpace.x8,
                      AppSpace.x16,
                      AppSpace.x20,
                    ),
                    child: Column(
                      children: [
                        const Expanded(
                          child: Center(
                            child: BiometricFrame(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFF43484E),
                                      Color(0xFF2B2F34),
                                    ],
                                  ),
                                ),
                                child: Center(
                                  child: Icon(
                                    Icons.person_outline,
                                    size: 140,
                                    color: Color(0x55FFFFFF),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSpace.x16),
                        Text(
                          'Take a clear photo with only your face in the frame.',
                          textAlign: TextAlign.center,
                          style: AppText.body.copyWith(
                            color: AppColors.onDark2,
                          ),
                        ),
                        const SizedBox(height: AppSpace.x16),
                        SafeArea(
                          top: false,
                          child: AppButton(
                            label: 'Take Photo',
                            tone: AppButtonTone.onDark,
                            onPressed: () {},
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final faceRender =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final image = await faceRender.toImage(pixelRatio: 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(
        '${out.path}${Platform.pathSeparator}face-check.png',
      ).writeAsBytesSync(png!.buffer.asUint8List());
    });
    debugDefaultTargetPlatformOverride = null;
  });
}
