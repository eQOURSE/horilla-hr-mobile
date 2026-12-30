import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/api_failure.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/approvals/data/approval_models.dart';
import 'package:eqourse_work/features/approvals/data/approvals_api.dart';
import 'package:eqourse_work/features/approvals/data/approvals_controller.dart';
import 'package:eqourse_work/features/approvals/ui/time_review_screen.dart';
import 'package:eqourse_work/features/notifications/data/notifications_api.dart';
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

class _FakeTimeReviewApi extends ApprovalsApi {
  _FakeTimeReviewApi(this.payload, {this.throwNotFound = false}) : super(Dio());

  final Map<String, dynamic> payload;
  final bool throwNotFound;
  final List<(int, String)> decisions = [];

  @override
  Future<Map<String, dynamic>> fetchWebTimeReviews() async {
    if (throwNotFound) {
      throw const ApiNotFound('Not found');
    }
    return payload;
  }

  @override
  Future<void> decideWebTimeReview(int id, String decision) async {
    decisions.add((id, decision));
  }
}

void main() {
  test('WebTimeReview models and notification routing parse cleanly', () {
    final early = ApprovalItem.fromWebTimeReview({
      'id': 11,
      'employee_id': 9,
      'employee_name': 'Neha Gupta',
      'date': '2026-12-28',
      'kind': 'early',
      'status': 'pending',
      'clock_in': '08:55',
      'clock_out': '18:10',
      'delta_label': '35m early · 08:55 vs 09:30',
    }, selfId: 1);

    expect(early, isNotNull);
    expect(early!.kind, ApprovalKind.earlyCheckIn);
    expect(early.ask, contains('08:55–18:10'));
    expect(early.reason, '35m early · 08:55 vs 09:30');

    final ot = ApprovalItem.fromWebTimeReview({
      'id': 12,
      'employee_id': 10,
      'employee_name': 'Arun Menon',
      'date': '2026-12-28',
      'kind': 'overtime',
      'status': 'pending',
      'clock_in': '09:30',
      'clock_out': '20:00',
      'delta_label': '+1h 15m OT · 20:00 vs 18:45',
    }, selfId: 1);

    expect(ot, isNotNull);
    expect(ot!.kind, ApprovalKind.overtimeReview);
    expect(ot.reason, '+1h 15m OT · 20:00 vs 18:45');

    // Already decided or self rows are excluded from pending approval queue.
    expect(
      ApprovalItem.fromWebTimeReview({
        'id': 13,
        'employee_id': 9,
        'kind': 'early',
        'status': 'approved',
      }, selfId: 1),
      isNull,
    );
    expect(
      ApprovalItem.fromWebTimeReview({
        'id': 14,
        'employee_id': 1,
        'kind': 'overtime',
        'status': 'pending',
      }, selfId: 1),
      isNull,
    );

    final pending = PendingApprovals.fromJson({
      'total': 3,
      'by_kind': {'early_checkin': 1, 'overtime_review': 2},
    });
    expect(pending?.byKind[ApprovalKind.earlyCheckIn], 1);
    expect(pending?.byKind[ApprovalKind.overtimeReview], 2);

    expect(
      resolveNotificationRoute('/attendance/time-review/'),
      '/team/time-review',
    );
    expect(
      resolveNotificationRoute('/attendance/web-time-review/'),
      '/team/time-review',
    );
  });

  test('ApprovalsApi fetches and decides web time reviews cleanly', () async {
    final posts = <(String, Object?)>[];
    final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
      ..httpClientAdapter = _StubAdapter(
        {
          'GET /attendance/web-time-review/': (
            200,
            {
              'pending_reviews': [
                {
                  'id': 71,
                  'employee_id': 9,
                  'employee_name': 'Neha Gupta',
                  'date': '2026-12-28',
                  'kind': 'early',
                  'status': 'pending',
                  'clock_in': '08:50',
                  'clock_out': '18:05',
                  'delta_label': '40m early · 08:50 vs 09:30',
                },
                {
                  'id': 72,
                  'employee_id': 10,
                  'employee_name': 'Arun Menon',
                  'date': '2026-12-28',
                  'kind': 'overtime',
                  'status': 'pending',
                  'clock_in': '09:32',
                  'clock_out': '20:15',
                  'delta_label': '+1h 30m OT · 20:15 vs 18:45',
                },
              ],
            },
          ),
          'POST /attendance/web-time-review/71/': (200, {'status': 'approved'}),
          'POST /attendance/web-time-review/72/': (200, {'status': 'rejected'}),
        },
        onRequest: (o) {
          if (o.method == 'POST') posts.add((o.path, o.data));
        },
      )
      ..interceptors.add(ErrorInterceptor());

    final api = ApprovalsApi(dio);
    final inbox = await api.fetchInbox(selfId: 1);
    final early = inbox.items.firstWhere(
      (e) => e.kind == ApprovalKind.earlyCheckIn,
    );
    final ot = inbox.items.firstWhere(
      (e) => e.kind == ApprovalKind.overtimeReview,
    );

    await api.decide(early, approve: true);
    await api.decide(ot, approve: false);

    expect(posts[0].$1, '/attendance/web-time-review/71/');
    expect(posts[0].$2, {'decision': 'approved'});
    expect(posts[1].$1, '/attendance/web-time-review/72/');
    expect(posts[1].$2, {'decision': 'rejected'});
  });

  testWidgets(
    'TimeReviewScreen shows shift vs logged deltas, filters, and approves/rejects',
    (tester) async {
      final api = _FakeTimeReviewApi({
        'can_review': true,
        'summary': {'pending': 2, 'early': 1, 'overtime': 1},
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
            'delta_label': '+1h 15m OT · 20:00 vs 18:45',
          },
        ],
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            approvalsApiProvider.overrideWithValue(api),
            approvalsProvider.overrideWith(_EmptyApprovals.new),
          ],
          child: const MaterialApp(
            home: ToastHost(child: Scaffold(body: TimeReviewScreen())),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Neha Gupta'), findsOneWidget);
      expect(find.text('35m early · 08:55 vs 09:30'), findsOneWidget);

      await tester.tap(find.text('Overtime · 1'));
      await tester.pumpAndSettle();
      expect(find.text('Arun Menon'), findsOneWidget);
      expect(find.text('Neha Gupta'), findsNothing);
      expect(find.text('+1h 15m OT · 20:00 vs 18:45'), findsOneWidget);

      await tester.tap(find.text('Approve'));
      await tester.pumpAndSettle();
      expect(api.decisions, [(72, 'approved')]);
    },
  );

  testWidgets('TimeReviewScreen tolerates 404 before server update deploys', (
    tester,
  ) async {
    final api = _FakeTimeReviewApi(const {}, throwNotFound: true);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          approvalsApiProvider.overrideWithValue(api),
          approvalsProvider.overrideWith(_EmptyApprovals.new),
        ],
        child: const MaterialApp(
          home: ToastHost(child: Scaffold(body: TimeReviewScreen())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('once the server update finishes deploying'),
      findsOneWidget,
    );
  });
}
