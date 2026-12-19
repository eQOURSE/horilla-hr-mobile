import 'dart:io';

import 'package:dio/dio.dart';
import 'package:eqourse_work/core/auth/session.dart';
import 'package:eqourse_work/features/auth/data/auth_models.dart';
import 'package:eqourse_work/features/leave/data/leave_api.dart';
import 'package:eqourse_work/features/leave/data/leave_models.dart';
import 'package:eqourse_work/features/leave/ui/leave_apply_screen.dart';
import 'package:eqourse_work/features/requests/data/request_models.dart';
import 'package:eqourse_work/features/requests/data/requests_api.dart';
import 'package:eqourse_work/features/requests/ui/reimburse_screen.dart';
import 'package:eqourse_work/shared/utils/attachment_picker.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _FakeAttachmentPicker extends AttachmentPicker {
  _FakeAttachmentPicker(this.fileToReturn);

  final PickedAttachment fileToReturn;
  int pickCalls = 0;

  @override
  Future<PickedAttachment?> pickFile({bool allowPdf = true}) async {
    pickCalls++;
    return fileToReturn;
  }

  @override
  Future<PickedAttachment?> capturePhoto() async => fileToReturn;
}

class _StubLeaveApi extends LeaveApi {
  _StubLeaveApi() : super(Dio());

  LeaveApplication? submitted;

  @override
  Future<int?> apply(LeaveApplication application, int employeeId) async {
    submitted = application;
    return 99;
  }
}

class _StubRequestsApi extends RequestsApi {
  _StubRequestsApi() : super(Dio());

  ReimbursementDraft? submitted;

  @override
  Future<void> submitReimbursement(
    ReimbursementDraft draft,
    int employeeId,
  ) async {
    submitted = draft;
  }
}

class _FakeSession extends SessionController {
  _FakeSession(this._session);
  final Session _session;
  @override
  Session? build() => _session;
}

void main() {
  final testSession = Session(
    host: 'https://work.eqourse.com',
    isCleartext: false,
    geoFencingEnabled: false,
    faceDetectionEnabled: false,
    user: const SignedInUser(id: 7, fullName: 'Bhavesh Kumar'),
    capabilities: const Capabilities(
      role: 'employee',
      permissions: {},
      features: {'leave': true},
      currencySymbol: '₹',
    ),
  );

  group('LeaveType require_attachment & LeaveApplyScreen', () {
    test('LeaveType.fromJson parses require_attachment flag', () {
      expect(
        LeaveType.fromJson({
          'id': 1,
          'name': 'Sick Leave',
          'require_attachment': 'yes',
        })?.requireAttachment,
        isTrue,
      );
      expect(
        LeaveType.fromJson({
          'id': 2,
          'name': 'Casual Leave',
          'require_attachment': 'no',
        })?.requireAttachment,
        isFalse,
      );
    });

    testWidgets(
      'enforces required attachment before submitting and attaches picked file',
      (tester) async {
        final tempFile = File('${Directory.systemTemp.path}/med_note.pdf')
          ..writeAsBytesSync([1, 2, 3, 4]);
        addTearDown(() {
          if (tempFile.existsSync()) tempFile.deleteSync();
        });

        final leaveApi = _StubLeaveApi();
        final picker = _FakeAttachmentPicker(
          PickedAttachment(
            path: tempFile.path,
            name: 'med_note.pdf',
            sizeBytes: 24576,
            mimeType: 'application/pdf',
          ),
        );
        final overview = LeaveOverview(
          balances: const [
            LeaveBalance(
              id: 1,
              type: LeaveType(
                id: 10,
                name: 'Sick Leave',
                requireAttachment: true,
              ),
              availableDays: 5,
              carryforwardDays: 0,
            ),
          ],
          requests: const [],
          holidays: const [],
        );

        final router = GoRouter(
          initialLocation: '/apply',
          routes: [
            GoRoute(
              path: '/apply',
              builder: (context, state) =>
                  const ToastHost(child: LeaveApplyScreen()),
            ),
            GoRoute(
              path: '/time/leave',
              builder: (context, state) => const Scaffold(body: Text('Leave')),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sessionProvider.overrideWith(() => _FakeSession(testSession)),
              leaveOverviewProvider.overrideWith((ref) async => overview),
              leaveBalancesProvider.overrideWith(
                (ref) async => overview.balances,
              ),
              leaveApiProvider.overrideWithValue(leaveApi),
              attachmentPickerProvider.overrideWithValue(picker),
            ],
            child: MaterialApp.router(routerConfig: router),
          ),
        );
        await tester.pumpAndSettle();

        final listFinder = find.byType(ListView).first;
        // Pick day 15 first while the calendar is in view.
        await tester.ensureVisible(find.text('15').first);
        await tester.tap(find.text('15').first);
        await tester.pumpAndSettle();

        await tester.drag(listFinder, const Offset(0, -450));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Down with fever');

        await tester.drag(listFinder, const Offset(0, -350));
        await tester.pumpAndSettle();
        expect(find.text('REQUIRED'), findsOneWidget);

        await tester.ensureVisible(find.text('Submit request'));
        await tester.tap(find.text('Submit request'));
        await tester.pumpAndSettle();

        expect(
          find.text('Attach a supporting document for this leave type.'),
          findsOneWidget,
        );
        expect(leaveApi.submitted, isNull);

        // Pick the PDF and submit.
        await tester.ensureVisible(find.text('Choose file'));
        await tester.tap(find.text('Choose file'));
        await tester.pumpAndSettle();
        expect(find.text('med_note.pdf'), findsOneWidget);
        expect(find.text('24 KB'), findsOneWidget);

        await tester.ensureVisible(find.text('Submit request'));
        await tester.tap(find.text('Submit request'));
        await tester.pumpAndSettle();

        expect(leaveApi.submitted?.attachmentPath, tempFile.path);
      },
    );
  });

  group('ReimburseScreen receipt attachment', () {
    testWidgets('attaches receipt and submits cleanly at 1.5x text scale', (
      tester,
    ) async {
      final requestsApi = _StubRequestsApi();
      final picker = _FakeAttachmentPicker(
        const PickedAttachment(
          path: '/tmp/taxi_receipt.jpg',
          name: 'taxi_receipt.jpg',
          sizeBytes: 512000,
          mimeType: 'image/jpeg',
        ),
      );

      final router = GoRouter(
        initialLocation: '/reimburse',
        routes: [
          GoRoute(
            path: '/reimburse',
            builder: (context, state) => const ToastHost(
              child: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: ReimburseScreen(),
              ),
            ),
          ),
          GoRoute(
            path: '/requests',
            builder: (context, state) => const Scaffold(body: Text('Requests')),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            sessionProvider.overrideWith(() => _FakeSession(testSession)),
            requestsApiProvider.overrideWithValue(requestsApi),
            attachmentPickerProvider.overrideWithValue(picker),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).at(0), 'Client cab');
      await tester.enterText(find.byType(TextField).at(1), '450');
      await tester.ensureVisible(find.text('Choose file / PDF'));
      await tester.tap(find.text('Choose file / PDF'));
      await tester.pumpAndSettle();

      expect(find.text('taxi_receipt.jpg'), findsOneWidget);
      expect(find.text('500 KB'), findsOneWidget);

      await tester.ensureVisible(find.text('Submit claim'));
      await tester.tap(find.text('Submit claim'));
      await tester.pumpAndSettle();

      expect(requestsApi.submitted?.title, 'Client cab');
      expect(requestsApi.submitted?.amount, 450);
      expect(requestsApi.submitted?.attachmentPath, '/tmp/taxi_receipt.jpg');
      expect(tester.takeException(), isNull);
    });
  });
}
