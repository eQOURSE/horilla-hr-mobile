import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/performance/data/performance_api.dart';
import 'package:eqourse_work/features/performance/data/performance_models.dart';
import 'package:eqourse_work/features/performance/ui/report_cards_section.dart';
import 'package:eqourse_work/shared/utils/pdf_file_actions.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.routes);

  final Map<String, (int, Object?)> routes;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final (status, body) =
        routes['${options.method} ${options.path}'] ?? (404, {});
    if (body is Uint8List) {
      return ResponseBody.fromBytes(
        body,
        status,
        headers: {
          Headers.contentTypeHeader: ['application/pdf'],
        },
      );
    }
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

class _FakeFileActions extends PdfFileActions {
  final List<String> writtenFiles = [];
  final List<String> sharedSubjects = [];

  @override
  Future<String> writeTempPdf({
    required Uint8List bytes,
    required String fileName,
  }) async {
    writtenFiles.add(fileName);
    return '/tmp/$fileName';
  }

  @override
  Future<String> saveToDownloads({
    required String filePath,
    required String fileName,
  }) async => 'Downloads/$fileName';

  @override
  Future<bool> openPdf({required String filePath}) async => true;

  @override
  Future<void> sharePdf({
    required String filePath,
    required String subject,
  }) async {
    sharedSubjects.add(subject);
  }
}

class _FakePerformanceApi extends PerformanceApi {
  _FakePerformanceApi(this.data) : super(Dio());

  final DailyWorkReportCardsData? data;
  final List<(String period, int? employeeId)> queries = [];
  final List<String> exportedFormats = [];

  @override
  Future<DailyWorkReportCardsData?> fetchDailyWorkReportCards({
    String period = 'latest',
    String? start,
    String? end,
    int? employeeId,
  }) async {
    queries.add((period, employeeId));
    return data;
  }

  @override
  Future<Uint8List> exportDailyWorkReportCard({
    String period = 'latest',
    String? start,
    String? end,
    int? employeeId,
    required String exportFormat,
  }) async {
    exportedFormats.add(exportFormat);
    return Uint8List.fromList(utf8.encode('%PDF-1.4 sample'));
  }
}

DailyWorkReportCardsData _sampleData() => DailyWorkReportCardsData.fromJson({
  'period': 'latest',
  'start': '2026-12-01',
  'end': '2026-12-30',
  'company_access': true,
  'group_label': 'My team',
  'subject': {'id': 1, 'name': 'Nisha Prakash'},
  'people': [
    {'id': 1, 'name': 'Nisha Prakash'},
    {'id': 2, 'name': 'Neha Gupta'},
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
          'feedback': 'Great delivery velocity.',
        },
      ],
      'tasks': [
        {
          'id': 1,
          'segment': 'eqourse',
          'segment_label': 'eQOURSE',
          'summary': 'Completed Report Cards API',
          'status': 'completed',
          'status_label': 'Completed',
          'effective_status': 'Completed',
        },
      ],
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
})!;

void main() {
  test(
    'PerformanceApi fetches report cards, tolerates 404, and exports bytes',
    () async {
      final dio = Dio(BaseOptions(baseUrl: 'https://hr.example.test/api/v1'))
        ..httpClientAdapter = _StubAdapter({
          'GET /pms/daily-work/report-cards/export/': (
            200,
            Uint8List.fromList([1, 2, 3, 4]),
          ),
        })
        ..interceptors.add(ErrorInterceptor());

      final api = PerformanceApi(dio);
      // 404 on report-cards returns null safely before server update deploys.
      expect(await api.fetchDailyWorkReportCards(), isNull);

      final bytes = await api.exportDailyWorkReportCard(
        exportFormat: 'employee-pdf',
      );
      expect(bytes, Uint8List.fromList([1, 2, 3, 4]));
    },
  );

  testWidgets(
    'ReportCardsSection renders KPIs, expands day, switches leaderboard & exports PDF',
    (tester) async {
      final fakeApi = _FakePerformanceApi(_sampleData());
      final fakeFiles = _FakeFileActions();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            performanceApiProvider.overrideWithValue(fakeApi),
            pdfFileActionsProvider.overrideWithValue(fakeFiles),
          ],
          child: const MaterialApp(
            home: ToastHost(
              child: Scaffold(
                body: SingleChildScrollView(child: ReportCardsSection()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('38/42'), findsOneWidget);
      expect(find.text('4.5 / 5'), findsOneWidget);

      // Switch period filter chip.
      await tester.tap(find.text('This week'));
      await tester.pumpAndSettle();
      expect(fakeApi.queries.last.$1, 'week');

      // Share PDF export.
      await tester.tap(find.text('Share PDF'));
      await tester.pumpAndSettle();
      expect(fakeApi.exportedFormats, ['employee-pdf']);
      expect(fakeFiles.writtenFiles.single, endsWith('.pdf'));
      expect(fakeFiles.sharedSubjects, hasLength(1));

      // Expand daily breakdown tile to see feedback and task.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tue, 29 Dec'));
      await tester.pumpAndSettle();
      expect(find.text('Great delivery velocity.'), findsOneWidget);
      expect(find.text('Completed Report Cards API'), findsOneWidget);

      // Tap leaderboard employee to switch filter employeeId.
      await tester.drag(
        find.byType(SingleChildScrollView).first,
        const Offset(0, -350),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Neha Gupta'));
      await tester.pumpAndSettle();
      expect(fakeApi.queries.last.$2, 2);
    },
  );

  testWidgets(
    'ReportCardsSection shows deploy notice when endpoint returns 404',
    (tester) async {
      final fakeApi = _FakePerformanceApi(null);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [performanceApiProvider.overrideWithValue(fakeApi)],
          child: const MaterialApp(
            home: ToastHost(
              child: Scaffold(
                body: SingleChildScrollView(child: ReportCardsSection()),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('once the server update finishes deploying'),
        findsOneWidget,
      );
    },
  );
}
