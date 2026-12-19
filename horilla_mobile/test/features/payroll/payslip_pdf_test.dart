import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/api/api_failure.dart';
import 'package:eqourse_work/core/api/error_interceptor.dart';
import 'package:eqourse_work/features/payroll/data/payroll_api.dart';
import 'package:eqourse_work/features/payroll/data/payroll_models.dart';
import 'package:eqourse_work/features/payroll/ui/payslip_detail_screen.dart';
import 'package:eqourse_work/shared/utils/pdf_file_actions.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePdfFileActions extends PdfFileActions {
  int writeCalls = 0;
  int saveCalls = 0;
  int shareCalls = 0;
  int openCalls = 0;
  String? lastSavedFileName;
  String? lastShareSubject;
  bool shouldOpen = true;
  bool throwOnSave = false;

  @override
  Future<String> writeTempPdf({
    required Uint8List bytes,
    required String fileName,
  }) async {
    writeCalls++;
    return '/tmp/${sanitizePdfFileName(fileName)}';
  }

  @override
  Future<String> saveToDownloads({
    required String filePath,
    required String fileName,
  }) async {
    saveCalls++;
    if (throwOnSave) throw Exception('disk full');
    lastSavedFileName = sanitizePdfFileName(fileName);
    return 'Downloads/${lastSavedFileName!}';
  }

  @override
  Future<bool> openPdf({required String filePath}) async {
    openCalls++;
    return shouldOpen;
  }

  @override
  Future<void> sharePdf({
    required String filePath,
    required String subject,
  }) async {
    shareCalls++;
    lastShareSubject = subject;
  }
}

class _StubPayrollApi extends PayrollApi {
  _StubPayrollApi(super.dio, {required this.detail, this.pdfError});

  final PayslipDetail detail;
  final ApiFailure? pdfError;
  int pdfFetchCount = 0;

  @override
  Future<PayslipDetail> fetchPayslip(int id) async => detail;

  @override
  Future<Uint8List> fetchPayslipPdf(int id) async {
    pdfFetchCount++;
    if (pdfError != null) throw pdfError!;
    return Uint8List.fromList(utf8.encode('%PDF-1.4\n%test'));
  }
}

void main() {
  group('sanitizePdfFileName', () {
    test('normalizes unsafe characters and appends .pdf', () {
      expect(
        sanitizePdfFileName('  payslip / Dec 2026 #42  '),
        'payslip-Dec-2026-42.pdf',
      );
      expect(
        sanitizePdfFileName('payslip-2026-12-42.pdf'),
        'payslip-2026-12-42.pdf',
      );
      expect(sanitizePdfFileName('///'), 'payslip.pdf');
    });

    test('currencySymbolProvider defaults to Rupee sign when absent', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(currencySymbolProvider), '₹');
    });
  });

  group('PayrollApi.fetchPayslipPdf', () {
    Dio buildMockDio(ResponseBody Function(RequestOptions options) responder) {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            final rb = responder(options);
            handler.resolve(
              Response<dynamic>(
                requestOptions: options,
                statusCode: rb.statusCode,
                data: rb.data,
              ),
            );
          },
        ),
      );
      return dio;
    }

    test('returns bytes when server sends a valid %PDF payload', () async {
      final pdfBytes = utf8.encode('%PDF-1.4\n1 0 obj\n<<>>\nendobj');
      final dio = buildMockDio((options) {
        expect(options.path, '/payroll/payslip-download/42');
        expect(options.queryParameters['format'], 'pdf');
        expect(options.responseType, ResponseType.bytes);
        return ResponseBody(200, pdfBytes);
      });

      final result = await PayrollApi(dio).fetchPayslipPdf(42);
      expect(result, Uint8List.fromList(pdfBytes));
    });

    test('rejects HTML or non-PDF payload with ApiServer', () async {
      final dio = buildMockDio(
        (_) => ResponseBody(200, utf8.encode('<html>not a pdf</html>')),
      );

      await expectLater(
        PayrollApi(dio).fetchPayslipPdf(42),
        throwsA(isA<ApiServer>()),
      );
    });

    test('surfaces server detail message from 503 byte response', () async {
      final dio = Dio();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.badResponse,
                response: Response<List<int>>(
                  requestOptions: options,
                  statusCode: 503,
                  data: utf8.encode(
                    jsonEncode({
                      'detail':
                          'PDF generation not available on server. Install pdfkit/wkhtmltopdf.',
                    }),
                  ),
                ),
              ),
            );
          },
        ),
      );
      dio.interceptors.add(ErrorInterceptor());

      await expectLater(
        PayrollApi(dio).fetchPayslipPdf(42),
        throwsA(
          isA<ApiServer>().having(
            (e) => e.message,
            'message',
            contains('PDF generation not available on server'),
          ),
        ),
      );
    });
  });

  group('PayslipDetailScreen PDF actions', () {
    final sampleDetail = PayslipDetail(
      summary: PayslipSummary(
        id: 42,
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
        netPay: 86420,
        grossPay: 95000,
        deduction: 8580,
        paidDays: 21,
        unpaidDays: 0,
        bankLast4: '4821',
      ),
      earnings: const [
        PayComponent(title: 'Basic Pay', amount: 65000),
        PayComponent(title: 'HRA', amount: 30000),
      ],
      deductions: const [PayComponent(title: 'TDS', amount: 8580)],
    );

    Widget buildScreen({
      required _StubPayrollApi api,
      required _FakePdfFileActions fileActions,
      double textScale = 1.0,
    }) {
      return ProviderScope(
        overrides: [
          payrollApiProvider.overrideWithValue(api),
          pdfFileActionsProvider.overrideWithValue(fileActions),
          currencySymbolProvider.overrideWithValue('₹'),
        ],
        child: MaterialApp(
          home: ToastHost(
            child: MediaQuery(
              data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
              child: const PayslipDetailScreen(payslipId: 42),
            ),
          ),
        ),
      );
    }

    testWidgets('downloads, saves, opens, and reuses cached PDF on Share', (
      tester,
    ) async {
      final api = _StubPayrollApi(Dio(), detail: sampleDetail);
      final files = _FakePdfFileActions();

      await tester.pumpWidget(buildScreen(api: api, fileActions: files));
      await tester.pumpAndSettle();

      expect(find.text('Official payslip PDF'), findsOneWidget);
      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.text('Share PDF'), findsOneWidget);

      await tester.tap(find.text('Download PDF'));
      await tester.pumpAndSettle();

      expect(api.pdfFetchCount, 1);
      expect(files.writeCalls, 1);
      expect(files.saveCalls, 1);
      expect(files.lastSavedFileName, 'payslip-2026-12-42.pdf');
      expect(
        find.text('Saved to Downloads/payslip-2026-12-42.pdf'),
        findsOneWidget,
      );
      expect(find.text('Open'), findsOneWidget);

      // Tapping Open launches viewer without re-downloading.
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(files.openCalls, 1);
      expect(api.pdfFetchCount, 1);

      // Tapping Share PDF reuses the cached file without re-downloading.
      await tester.tap(find.text('Share PDF'));
      await tester.pumpAndSettle();
      expect(files.shareCalls, 1);
      expect(files.lastShareSubject, 'eQOURSE Work Payslip — December 2026');
      expect(api.pdfFetchCount, 1);
    });

    testWidgets('stacks Download and Share cleanly at 1.5x text scale', (
      tester,
    ) async {
      final api = _StubPayrollApi(Dio(), detail: sampleDetail);
      final files = _FakePdfFileActions();

      await tester.pumpWidget(
        buildScreen(api: api, fileActions: files, textScale: 1.5),
      );
      await tester.pumpAndSettle();

      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.text('Share PDF'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('shows error toast when PDF generation fails on server', (
      tester,
    ) async {
      final api = _StubPayrollApi(
        Dio(),
        detail: sampleDetail,
        pdfError: const ApiServer('PDF generation not available on server.'),
      );
      final files = _FakePdfFileActions();

      await tester.pumpWidget(buildScreen(api: api, fileActions: files));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Download PDF'));
      await tester.pumpAndSettle();

      expect(
        find.text('PDF generation not available on server.'),
        findsOneWidget,
      );
      expect(files.saveCalls, 0);
    });
  });
}

class ResponseBody {
  const ResponseBody(this.statusCode, this.data);
  final int statusCode;
  final List<int> data;
}
