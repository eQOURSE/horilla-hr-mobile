import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/approvals/data/approval_models.dart';
import 'package:eqourse_work/features/approvals/data/approvals_api.dart';
import 'package:eqourse_work/features/approvals/data/approvals_controller.dart';
import 'package:eqourse_work/features/notifications/data/notifications_api.dart';
import 'package:eqourse_work/features/requests/data/request_models.dart';
import 'package:eqourse_work/features/requests/data/requests_api.dart';
import 'package:eqourse_work/features/requests/ui/day_off_work_screen.dart';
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

class _EmptyApprovals extends ApprovalsController {
  @override
  Future<ApprovalInbox> build() async => ApprovalInbox.empty;
}

class _FakeDayOffRequestsApi extends RequestsApi {
  _FakeDayOffRequestsApi(this.payload) : super(Dio());

  final Map<String, dynamic> payload;
  final List<Map<String, dynamic>> submitted = [];
  final List<(int, String)> decisions = [];

  @override
  Future<Map<String, dynamic>> fetchDayOffWork() async => payload;

  @override
  Future<void> requestDayOffWork({
    required DateTime day,
    required String portion,
    required String startsAt,
    required String endsAt,
    required String reason,
  }) async {
    submitted.add({
      'day': day,
      'portion': portion,
      'starts_at': startsAt,
      'ends_at': endsAt,
      'reason': reason,
    });
  }

  @override
  Future<void> reviewDayOffWork(int id, String decision) async {
    decisions.add((id, decision));
  }
}

void main() {
  test('DayOffWork models and notification routing parse cleanly', () {
    final approval = ApprovalItem.fromDayOffWork({
      'id': 7,
      'employee_id': 9,
      'employee_name': 'Neha Gupta',
      'day': '2026-12-27',
      'portion': 'half',
      'portion_label': 'Half day',
      'starts_at': '09:30',
      'ends_at': '13:30',
      'reason': 'Release sign-off',
      'status': 'pending',
    }, selfId: 1);

    expect(approval, isNotNull);
    expect(approval!.kind, ApprovalKind.dayOffWork);
    expect(approval.name, 'Neha Gupta');
    expect(approval.ask, contains('Half day'));
    expect(approval.ask, contains('09:30–13:30'));
    expect(approval.warning, contains('+1 Casual Leave'));

    // Self requests are excluded from manager approval items.
    expect(
      ApprovalItem.fromDayOffWork({
        'id': 8,
        'employee_id': 1,
        'day': '2026-12-27',
        'status': 'pending',
      }, selfId: 1),
      isNull,
    );

    final workReq = WorkRequest.fromDayOffWork({
      'id': 9,
      'day': '2026-12-20',
      'portion': 'full',
      'portion_label': 'Full day',
      'starts_at': '09:30',
      'ends_at': '18:30',
      'reason': 'Server migration',
      'status': 'approved',
      'leave_credited_at': '2026-12-20T19:00:00Z',
    });

    expect(workReq, isNotNull);
    expect(workReq!.kind, RequestKind.dayOffWork);
    expect(workReq.state, RequestState.approved);
    expect(workReq.detail, contains('+1 Casual Leave credited'));
    expect(workReq.detail, contains('Server migration'));

    final counts = PendingApprovals.fromJson({
      'total': 1,
      'by_kind': {'day_off_work': 1},
    });
    expect(counts?.byKind[ApprovalKind.dayOffWork], 1);

    expect(
      resolveNotificationRoute('/attendance/day-off-work/'),
      '/requests/day-off-work',
    );
  });

  test('ApprovalsApi fetches and decides day-off work', () async {
    final recordedPosts = <(String, Object?)>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
      ..httpClientAdapter = _StubAdapter(
        {
          'GET /attendance/day-off-work/': (
            200,
            {
              'pending_reviews': [
                {
                  'id': 61,
                  'employee_id': 12,
                  'employee_name': 'Karan Verma',
                  'day': '2026-12-27',
                  'portion': 'half',
                  'portion_label': 'Half day',
                  'starts_at': '09:30',
                  'ends_at': '13:30',
                  'reason': 'Weekend release check',
                  'status': 'pending',
                },
              ],
            },
          ),
          'POST /attendance/day-off-work/61/': (200, {'status': 'approved'}),
        },
        onRequest: (o) {
          if (o.method == 'POST') recordedPosts.add((o.path, o.data));
        },
      )
      ..interceptors.add(ErrorInterceptor());

    final api = ApprovalsApi(dio);
    final inbox = await api.fetchInbox(selfId: 1);
    final item = inbox.items.firstWhere(
      (e) => e.kind == ApprovalKind.dayOffWork,
    );
    expect(item.name, 'Karan Verma');

    await api.decide(item, approve: true);
    expect(recordedPosts, hasLength(1));
    expect(recordedPosts.single.$1, '/attendance/day-off-work/61/');
    expect(recordedPosts.single.$2, {'decision': 'approve'});
  });

  test(
    'RequestsApi.fetchInbox tolerates 404 from /attendance/day-off-work/',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _StubAdapter({
          'GET /base/shift-requests/': (200, {'results': []}),
          'GET /base/worktype-requests/': (200, {'results': []}),
          'GET /asset/asset-requests/': (200, {'results': []}),
          'GET /payroll/reimbusement/': (200, {'results': []}),
          'GET /attendance/short-breaks/': (
            200,
            {'requests': [], 'pending_reviews': []},
          ),
          'GET /attendance/flexible-wfh/': (
            200,
            {'requests': [], 'pending_reviews': []},
          ),
          'GET /attendance/office-wfh/': (404, {'detail': 'Not found'}),
          'GET /attendance/day-off-work/': (404, {'detail': 'Not found'}),
        })
        ..interceptors.add(ErrorInterceptor());

      final inbox = await RequestsApi(dio).fetchInbox(selfId: 1);
      expect(inbox.requests, isEmpty);
    },
  );

  testWidgets('DayOffWorkScreen submits request and approves team item', (
    tester,
  ) async {
    final fakeApi = _FakeDayOffRequestsApi({
      'can_review': true,
      'requests': [
        {
          'id': 1,
          'day': '2026-12-20',
          'portion': 'half',
          'portion_label': 'Half day',
          'starts_at': '09:30',
          'ends_at': '13:30',
          'reason': 'Release audit',
          'status': 'approved',
          'status_label': 'Approved',
          'leave_credited_at': '2026-12-20T14:00:00Z',
        },
      ],
      'pending_reviews': [
        {
          'id': 2,
          'employee_id': 9,
          'employee_name': 'Neha Gupta',
          'day': '2026-12-27',
          'portion': 'full',
          'portion_label': 'Full day',
          'starts_at': '09:30',
          'ends_at': '18:30',
          'reason': 'Sunday support coverage',
          'status': 'pending',
        },
      ],
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          requestsApiProvider.overrideWithValue(fakeApi),
          approvalsProvider.overrideWith(_EmptyApprovals.new),
        ],
        child: const MaterialApp(
          home: ToastHost(child: Scaffold(body: DayOffWorkScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+1 Casual Leave on completion'), findsOneWidget);

    await tester.tap(find.text('Full day'));
    await tester.pump();
    expect(find.text('9h planned'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Database backup check');
    await tester.pump();

    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit request'));
    await tester.pumpAndSettle();

    expect(fakeApi.submitted, hasLength(1));
    expect(fakeApi.submitted.single['portion'], 'full');
    expect(fakeApi.submitted.single['starts_at'], '09:30');
    expect(fakeApi.submitted.single['ends_at'], '18:30');
    expect(fakeApi.submitted.single['reason'], 'Database backup check');

    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('Neha Gupta'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();

    expect(fakeApi.decisions, [(2, 'approve')]);

    await tester.drag(find.byType(ListView), const Offset(0, -350));
    await tester.pumpAndSettle();
    expect(find.text('+1 CASUAL LEAVE CREDITED'), findsOneWidget);
  });
}
