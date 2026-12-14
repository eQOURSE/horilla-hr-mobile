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
  ('flexible-wfh', '/requests/flexible-wfh', null),
  ('approvals', '/team/approvals', null),
  ('approvals-attendance', '/team/approvals', null),
  ('me', '/me', null),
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
        if (path == '/helpdesk/support/') {
          handler.resolve(
            Response<Map<String, dynamic>>(
              requestOptions: options,
              statusCode: 200,
              data: const {
                'categories': {
                  'it': 'IT & Hardware',
                  'payroll': 'Payroll & Payslips',
                  'hr': 'HR & Policies',
                  'access': 'Access & Accounts',
                },
                'assigned': [
                  {
                    'id': 104,
                    'title': 'VPN certificate renewal for contractor',
                    'description':
                        'Client cert expires Monday morning; needs renewal on portal.',
                    'category': 'it',
                    'status': 'in_progress',
                    'status_label': 'In progress',
                    'employee_name': 'Arun Menon',
                  },
                ],
                'tickets': [
                  {
                    'id': 201,
                    'title': 'Reimbursement receipt upload failed on Wi-Fi',
                    'description':
                        'Uploading PDF receipts times out on guest Wi-Fi.',
                    'category': 'it',
                    'status': 'new',
                    'status_label': 'New',
                    'assignee_name': 'IT Desk',
                  },
                  {
                    'id': 198,
                    'title': 'September HRA tax exemption query',
                    'description':
                        'Confirming whether August rent receipts carry forward.',
                    'category': 'payroll',
                    'status': 'resolved',
                    'status_label': 'Resolved',
                    'assignee_name': 'Payroll Team',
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

      await tester.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          await precacheImage((e.widget as Image).image, e);
        }
      });
      await tester.pump();
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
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
