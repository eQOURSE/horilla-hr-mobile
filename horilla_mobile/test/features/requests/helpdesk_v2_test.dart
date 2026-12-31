import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/api_failure.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/employee/data/employee_api.dart';
import 'package:eqourse_work/features/employee/data/employee_models.dart';
import 'package:eqourse_work/features/requests/data/helpdesk_api.dart';
import 'package:eqourse_work/features/requests/data/helpdesk_models.dart';
import 'package:eqourse_work/features/requests/ui/helpdesk_screen.dart';
import 'package:eqourse_work/features/requests/ui/ticket_detail_screen.dart';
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

class _FakeHelpdeskApi extends HelpdeskApi {
  _FakeHelpdeskApi(this.inbox, {this.detail}) : super(Dio());

  final SupportInbox inbox;
  TicketDetailData? detail;

  final List<Map<String, dynamic>> createdPayloads = [];
  final List<(int, String)> statusUpdates = [];
  final List<(int, String)> sentReplies = [];

  @override
  Future<SupportInbox> fetchSupport({String? query, String? status}) async =>
      inbox;

  @override
  Future<SupportTicket?> createTicket({
    required String category,
    required String title,
    required String description,
    String priority = 'normal',
    DateTime? dueDate,
    List<int> assigneeIds = const [],
  }) async {
    createdPayloads.add({
      'category': category,
      'title': title,
      'description': description,
      'priority': priority,
      'due_date': dueDate?.toIso8601String(),
      'assignees': assigneeIds,
    });
    return SupportTicket(
      id: 999,
      title: title,
      description: description,
      category: inbox.categories[category] ?? category,
      categoryKey: category,
      priority: priority,
      priorityLabel: inbox.priorities[priority] ?? 'Normal',
      dueDate: dueDate,
      status: 'new',
      statusLabel: 'New',
      employeeName: 'You',
      assigneeName: 'Kartik Sharma',
      assignees: const [],
      isAssignee: false,
      myStatus: 'new',
      replyCount: 0,
    );
  }

  @override
  Future<SupportTicket?> updateStatus(int ticketId, String status) async {
    statusUpdates.add((ticketId, status));
    return null;
  }

  @override
  Future<TicketDetailData> fetchDetail(
    int ticketId, {
    SupportTicket? fallback,
  }) async {
    if (detail != null) return detail!;
    throw const ApiNotFound();
  }

  @override
  Future<List<TicketReply>> sendReply(int ticketId, String message) async {
    sentReplies.add((ticketId, message));
    final existing = detail;
    if (existing != null) {
      final updated = [
        ...existing.replies,
        TicketReply(
          id: existing.replies.length + 1,
          authorName: 'You',
          isMine: true,
          message: message,
          createdAt: DateTime(2026, 12, 19, 10, 30),
        ),
      ];
      detail = TicketDetailData(
        ticket: existing.ticket,
        replies: updated,
        isAssignee: existing.isAssignee,
        personalStatus: existing.personalStatus,
      );
      return updated;
    }
    return const [];
  }
}

SupportInbox _sampleInbox({bool canViewCompany = false}) =>
    SupportInbox.fromJson({
      'categories': {
        'attendance': 'Attendance or app',
        'other': 'Other support',
      },
      'priorities': {'normal': 'Normal', 'high': 'High', 'urgent': 'Urgent'},
      'statuses': {
        'new': 'New',
        'in_progress': 'In progress',
        'resolved': 'Resolved',
      },
      'colleagues': [
        {'id': 11, 'name': 'Kartik Sharma'},
        {'id': 12, 'name': 'Harshmeet Singh'},
      ],
      'can_view_company': canViewCompany,
      'assigned': [
        {
          'id': 41,
          'title': 'Check shift punch anomaly',
          'description': 'Morning check-in did not sync.',
          'category': 'Attendance or app',
          'priority': 'urgent',
          'priority_label': 'Urgent',
          'due_date': '2026-12-25',
          'status': 'new',
          'status_label': 'New',
          'my_status': 'new',
          'is_assignee': true,
          'employee_name': 'Arun Menon',
          'assignee_name': 'Kartik Sharma',
          'assignees': [
            {
              'id': 11,
              'name': 'Kartik Sharma',
              'status': 'new',
              'status_label': 'New',
            },
            {
              'id': 12,
              'name': 'Harshmeet Singh',
              'status': 'resolved',
              'status_label': 'Resolved',
            },
          ],
          'reply_count': 2,
        },
      ],
      'tickets': [
        {
          'id': 52,
          'title': 'Payroll tax declaration update',
          'description': 'Update 80C amount for December.',
          'category': 'Other support',
          'priority': 'high',
          'priority_label': 'High',
          'status': 'resolved',
          'status_label': 'Resolved',
          'my_status': 'resolved',
          'is_assignee': false,
          'employee_name': 'You',
          'assignee_name': 'Anuj HR',
          'reply_count': 1,
        },
      ],
      'company_tickets': canViewCompany
          ? [
              {
                'id': 63,
                'title': 'Office Wi-Fi guest token',
                'description': 'Need guest credential for client visit.',
                'category': 'Other support',
                'priority': 'normal',
                'priority_label': 'Normal',
                'status': 'new',
                'status_label': 'New',
                'employee_name': 'Riya Patel',
                'assignee_name': 'Anuj HR',
                'reply_count': 0,
              },
            ]
          : [],
    });

void main() {
  group('Helpdesk models & API', () {
    test('tolerates legacy server payloads without v2 keys', () {
      final inbox = SupportInbox.fromJson({
        'categories': {'other': 'Other support'},
        'assigned': const [],
        'tickets': [
          {
            'id': 7,
            'title': 'Legacy ticket',
            'description': 'Old payload',
            'category': 'Other support',
            'status': 'new',
            'status_label': 'New',
            'employee_name': 'Asha',
            'assignee_name': 'Anuj',
          },
        ],
      });

      expect(inbox.priorities.keys, ['normal', 'high', 'urgent']);
      expect(inbox.colleagues, isEmpty);
      expect(inbox.canViewCompany, isFalse);
      expect(inbox.tickets.single.priority, 'normal');
      expect(inbox.tickets.single.matches('#7', null), isTrue);
      expect(inbox.tickets.single.matches('legacy', 'new'), isTrue);
      expect(inbox.tickets.single.matches('legacy', 'resolved'), isFalse);
    });

    test(
      'createTicket sends priority, formatted due_date, and assignees',
      () async {
        RequestOptions? sent;
        final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
          ..httpClientAdapter = _StubAdapter({
            'POST /helpdesk/support/': (
              201,
              {'id': 88, 'title': 'T', 'description': 'D', 'status': 'new'},
            ),
          }, onRequest: (o) => sent = o);

        await HelpdeskApi(dio).createTicket(
          category: 'other',
          title: 'Monitor stand',
          description: 'Requesting riser',
          priority: 'high',
          dueDate: DateTime(2026, 12, 30),
          assigneeIds: [11, 12],
        );

        expect(sent?.data, {
          'category': 'other',
          'title': 'Monitor stand',
          'description': 'Requesting riser',
          'priority': 'high',
          'due_date': '2026-12-30',
          'assignees': [11, 12],
        });
      },
    );

    test(
      'fetchDetail degrades gracefully on 404 when fallback ticket exists',
      () async {
        final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
          ..httpClientAdapter = _StubAdapter(const {})
          ..interceptors.add(ErrorInterceptor());

        final fallback = _sampleInbox().assigned.single;
        final detail = await HelpdeskApi(
          dio,
        ).fetchDetail(41, fallback: fallback);
        expect(detail.threadUnsupported, isTrue);
        expect(detail.ticket.id, 41);
        expect(detail.replies, isEmpty);
      },
    );
  });

  group('HelpdeskScreen & TicketDetailScreen', () {
    testWidgets('filters by queue, status, search and triggers quick status', (
      tester,
    ) async {
      final api = _FakeHelpdeskApi(_sampleInbox(canViewCompany: true));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [helpdeskApiProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ToastHost(child: HelpdeskScreen())),
        ),
      );
      await tester.pumpAndSettle();

      // Default opens on Assigned to me because ticket #41 is open.
      expect(find.text('Check shift punch anomaly'), findsOneWidget);
      expect(find.text('Urgent priority'), findsOneWidget);
      expect(find.text('2 replies'), findsOneWidget);
      expect(find.text('Company (1)'), findsOneWidget);

      // Quick inline Start work action updates status.
      await tester.tap(find.text('Start work'));
      await tester.pumpAndSettle();
      expect(api.statusUpdates, [(41, 'in_progress')]);

      // Switch to My tickets and Company tickets.
      await tester.tap(find.text('My tickets (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Payroll tax declaration update'), findsOneWidget);

      await tester.tap(find.text('Company (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Office Wi-Fi guest token'), findsOneWidget);

      // Search filters results.
      await tester.enterText(find.byType(TextField), '#9999');
      await tester.pumpAndSettle();
      expect(
        find.text('No tickets match your current search or status filter.'),
        findsOneWidget,
      );
    });

    testWidgets('hides Company queue when user lacks permission', (
      tester,
    ) async {
      final api = _FakeHelpdeskApi(_sampleInbox(canViewCompany: false));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [helpdeskApiProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ToastHost(child: HelpdeskScreen())),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('Company ('), findsNothing);
    });

    testWidgets('Raise a ticket sheet submits category, priority & assignees', (
      tester,
    ) async {
      final api = _FakeHelpdeskApi(_sampleInbox());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [helpdeskApiProvider.overrideWithValue(api)],
          child: const MaterialApp(home: ToastHost(child: HelpdeskScreen())),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Raise'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Choose a category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other support'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Urgent'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Default support contact'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kartik Sharma').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Done (1 selected)'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Short summary of the issue'),
        'Need laptop charger',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Include steps, device, or dates…'),
        '65W USB-C charger stopped working.',
      );

      await tester.ensureVisible(find.text('Submit ticket'));
      await tester.tap(find.text('Submit ticket'));
      await tester.pumpAndSettle();

      expect(api.createdPayloads.length, 1);
      expect(api.createdPayloads.single['category'], 'other');
      expect(api.createdPayloads.single['priority'], 'urgent');
      expect(api.createdPayloads.single['assignees'], [11]);
      expect(api.createdPayloads.single['title'], 'Need laptop charger');
    });

    testWidgets('TicketDetailScreen displays thread, progress & sends reply', (
      tester,
    ) async {
      final ticket = _sampleInbox().assigned.single;
      final api = _FakeHelpdeskApi(
        _sampleInbox(),
        detail: TicketDetailData(
          ticket: ticket,
          replies: [
            TicketReply(
              id: 1,
              authorName: 'Arun Menon',
              isMine: false,
              message: 'Attached my morning selfie screenshot.',
              createdAt: DateTime(2026, 12, 19, 9, 15),
            ),
          ],
          isAssignee: true,
          personalStatus: 'new',
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [helpdeskApiProvider.overrideWithValue(api)],
          child: MaterialApp(
            home: ToastHost(
              child: TicketDetailScreen(ticketId: 41, initialTicket: ticket),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ticket #41'), findsOneWidget);
      expect(find.text('CONVERSATION (1)'), findsOneWidget);
      expect(
        find.text('Attached my morning selfie screenshot.'),
        findsOneWidget,
      );
      expect(find.text('Kartik Sharma'), findsOneWidget);
      expect(find.text('Harshmeet Singh'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'Write a reply…'),
        'Verified your shift log, marking complete.',
      );
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send reply'));
      await tester.pumpAndSettle();

      expect(api.sentReplies, [
        (41, 'Verified your shift log, marking complete.'),
      ]);
      expect(find.text('CONVERSATION (2)'), findsOneWidget);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(
        find.text('Verified your shift log, marking complete.'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Raise a ticket shows Assign to via directory fallback and supports multiple assignees',
      (tester) async {
        final emptyColleaguesInbox = SupportInbox(
          categories: _sampleInbox().categories,
          priorities: _sampleInbox().priorities,
          statuses: _sampleInbox().statuses,
          colleagues: const [],
          canViewCompany: false,
          tickets: _sampleInbox().tickets,
          assigned: _sampleInbox().assigned,
          companyTickets: const [],
        );
        final api = _FakeHelpdeskApi(emptyColleaguesInbox);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              helpdeskApiProvider.overrideWithValue(api),
              directoryProvider.overrideWith(
                (ref) async => const [
                  DirectoryEntry(
                    id: 11,
                    firstName: 'Kartik',
                    lastName: 'Sharma',
                  ),
                  DirectoryEntry(
                    id: 12,
                    firstName: 'Harshmeet',
                    lastName: 'Singh',
                  ),
                ],
              ),
            ],
            child: const MaterialApp(home: ToastHost(child: HelpdeskScreen())),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('+ Raise'));
        await tester.pumpAndSettle();

        expect(
          find.text('ASSIGN TO (CHOOSE 1 OR MORE · OPTIONAL)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Choose a category'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Other support'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Default support contact'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kartik Sharma').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Harshmeet Singh').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Done (2 selected)'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextField, 'Short summary of the issue'),
          'Laptop onboarding kit',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Include steps, device, or dates…'),
          'Need monitor and dock',
        );
        await tester.ensureVisible(find.text('Submit ticket'));
        await tester.tap(find.text('Submit ticket'));
        await tester.pumpAndSettle();

        expect(api.createdPayloads.single['assignees'], [11, 12]);
      },
    );
  });
}
