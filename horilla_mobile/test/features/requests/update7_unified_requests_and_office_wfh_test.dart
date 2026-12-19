import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/core/auth/session.dart';
import 'package:eqourse_work/features/approvals/data/approval_models.dart';
import 'package:eqourse_work/features/approvals/data/approvals_api.dart';
import 'package:eqourse_work/features/approvals/data/approvals_controller.dart';
import 'package:eqourse_work/features/auth/data/auth_models.dart';
import 'package:eqourse_work/features/requests/data/request_models.dart';
import 'package:eqourse_work/features/requests/data/requests_api.dart';
import 'package:eqourse_work/features/requests/ui/office_wfh_screen.dart';
import 'package:eqourse_work/features/requests/ui/requests_screen.dart';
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

class _ManagerSession extends SessionController {
  @override
  Session? build() => const Session(
    host: 'https://hr.example.test',
    user: SignedInUser(id: 1, fullName: 'Bhavesh AI'),
    capabilities: Capabilities(
      role: 'manager',
      permissions: {'view_team': true},
      features: {},
    ),
    isCleartext: false,
    geoFencingEnabled: false,
    faceDetectionEnabled: false,
  );
}

class _EmptyApprovals extends ApprovalsController {
  @override
  Future<ApprovalInbox> build() async => ApprovalInbox.empty;
}

class _FakeRequestsApi extends RequestsApi {
  _FakeRequestsApi(this._inbox, {this.officeWfhPayload}) : super(Dio());

  final RequestInbox _inbox;
  final Map<String, dynamic>? officeWfhPayload;
  final List<Map<String, dynamic>> submittedOfficeWfh = [];
  final List<(int, String)> officeWfhDecisions = [];

  @override
  Future<RequestInbox> fetchInbox({int selfId = 0}) async => _inbox;

  @override
  Future<Map<String, dynamic>> fetchFlexibleWFH({
    bool shortBreak = false,
  }) async => const {'can_request': false};

  @override
  Future<Map<String, dynamic>> fetchOfficeWFH() async =>
      officeWfhPayload ?? const {'can_submit': true, 'can_review': false};

  @override
  Future<void> requestOfficeWFH({
    required DateTime start,
    required DateTime end,
    required String reason,
  }) async {
    submittedOfficeWfh.add({'start': start, 'end': end, 'reason': reason});
  }

  @override
  Future<void> reviewOfficeWFH(int id, String decision) async {
    officeWfhDecisions.add((id, decision));
  }
}

class _SpyApprovalsApi extends ApprovalsApi {
  _SpyApprovalsApi() : super(Dio());

  final List<(String, bool)> decided = [];

  @override
  Future<void> decide(ApprovalItem item, {required bool approve}) async {
    decided.add((item.key, approve));
  }
}

void main() {
  test(
    'ApprovalsApi pulls short-breaks, flexible-wfh, office-wfh & wfh-checkout',
    () async {
      final recordedPosts = <(String, Object?)>[];
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _StubAdapter(
          {
            'GET /attendance/short-breaks/': (
              200,
              {
                'pending_reviews': [
                  {
                    'id': 31,
                    'employee_id': 9,
                    'employee_name': 'Neha Gupta',
                    'starts_at': '2026-12-19T10:00:00Z',
                    'ends_at': '2026-12-19T10:30:00Z',
                    'status': 'pending',
                    'reason': 'Bank errand',
                  },
                ],
              },
            ),
            'GET /attendance/flexible-wfh/': (
              200,
              {
                'pending_reviews': [
                  {
                    'id': 41,
                    'employee_id': 10,
                    'employee_name': 'Riya Patel',
                    'starts_at': '2026-12-20T06:00:00Z',
                    'ends_at': '2026-12-20T14:00:00Z',
                    'status': 'pending',
                  },
                ],
              },
            ),
            'GET /attendance/wfh-checkout-reviews/': (
              200,
              {
                'results': [
                  {
                    'id': 51,
                    'employee_id': 11,
                    'employee': 'Arun Menon',
                    'date': '2026-12-19',
                    'checkout': '18:20',
                    'distance_meters': 310,
                    'pending': true,
                  },
                ],
              },
            ),
            'POST /attendance/short-breaks/31/': (200, {'status': 'approved'}),
            'POST /attendance/wfh-checkout-reviews/51/': (
              200,
              {'approved': false},
            ),
          },
          onRequest: (o) {
            if (o.method == 'POST') recordedPosts.add((o.path, o.data));
          },
        )
        ..interceptors.add(ErrorInterceptor());

      final api = ApprovalsApi(dio);
      final inbox = await api.fetchInbox(selfId: 1);
      expect(
        inbox.items.map((e) => e.kind),
        containsAll([
          ApprovalKind.shortBreak,
          ApprovalKind.flexibleWfh,
          ApprovalKind.wfhCheckout,
        ]),
      );
      final neha = inbox.items.firstWhere(
        (e) => e.kind == ApprovalKind.shortBreak,
      );
      expect(neha.name, 'Neha Gupta');
      expect(neha.reason, 'Bank errand');

      await api.decide(neha, approve: true);
      final checkout = inbox.items.firstWhere(
        (e) => e.kind == ApprovalKind.wfhCheckout,
      );
      await api.decide(checkout, approve: false);

      expect(recordedPosts.length, 2);
      expect(recordedPosts[0].$1, '/attendance/short-breaks/31/');
      expect(recordedPosts[0].$2, {'decision': 'approve'});
      expect(recordedPosts[1].$1, '/attendance/wfh-checkout-reviews/51/');
      expect(recordedPosts[1].$2, {'decision': 'half_day'});
    },
  );

  test(
    'RequestsApi merges Short Break & Flexible WFH own requests + pendingReviews',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _StubAdapter({
          'GET /attendance/short-breaks/': (
            200,
            {
              'requests': [
                {
                  'id': 77,
                  'starts_at': '2026-12-19T09:00:00Z',
                  'ends_at': '2026-12-19T09:20:00Z',
                  'status': 'pending',
                  'reason': 'Quick call',
                },
              ],
              'pending_reviews': [
                {
                  'id': 88,
                  'employee_name': 'Neha Gupta',
                  'starts_at': '2026-12-19T11:00:00Z',
                  'ends_at': '2026-12-19T11:30:00Z',
                  'status': 'pending',
                  'reason': 'Doctor visit',
                },
              ],
            },
          ),
        })
        ..interceptors.add(ErrorInterceptor());

      final inbox = await RequestsApi(dio).fetchInbox(selfId: 1);
      expect(inbox.requests.length, 1);
      expect(inbox.requests.single.kind, RequestKind.shortBreak);
      expect(inbox.pendingReviews.length, 1);
      expect(inbox.pendingReviews.single.name, 'Neha Gupta');
    },
  );

  testWidgets(
    'RequestsScreen shows Neha short break review even when own list is empty',
    (tester) async {
      final nehaReview = ApprovalItem(
        kind: ApprovalKind.shortBreak,
        id: 88,
        employeeId: 9,
        name: 'Neha Gupta',
        ask: '19 Dec, 4:30 PM–5:00 PM',
        reason: 'Doctor visit',
      );
      final reqApi = _FakeRequestsApi(
        RequestInbox(requests: const [], pendingReviews: [nehaReview]),
      );
      final appApi = _SpyApprovalsApi();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(_ManagerSession.new),
            requestsApiProvider.overrideWithValue(reqApi),
            approvalsApiProvider.overrideWithValue(appApi),
            approvalsProvider.overrideWith(_EmptyApprovals.new),
          ],
          child: const MaterialApp(home: ToastHost(child: RequestsScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Waiting for your review (1)'), findsOneWidget);
      expect(find.text('Neha Gupta'), findsOneWidget);
      expect(find.text('Doctor visit'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(appApi.decided, [('shortBreak-88', true)]);
    },
  );

  testWidgets('OfficeWfhScreen lets manager review pending WFH requests', (
    tester,
  ) async {
    final reqApi = _FakeRequestsApi(
      RequestInbox.empty,
      officeWfhPayload: {
        'can_submit': false,
        'can_review': true,
        'requests': const [],
        'pending_reviews': [
          {
            'id': 12,
            'employee_name': 'Neha Gupta',
            'requested_date': '2026-12-22',
            'requested_till': '2026-12-23',
            'description': 'Out of town',
            'status': 'pending',
          },
        ],
      },
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sessionProvider.overrideWith(_ManagerSession.new),
          requestsApiProvider.overrideWithValue(reqApi),
        ],
        child: const MaterialApp(home: ToastHost(child: OfficeWfhScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Neha Gupta'), findsOneWidget);
    expect(find.text('22 Dec 2026 – 23 Dec 2026'), findsOneWidget);

    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    expect(reqApi.officeWfhDecisions, [(12, 'approve')]);
  });
}
