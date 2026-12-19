/// Verifies bottom-tab navigation switches cleanly forward and back across all
/// branches without leaving higher-index tabs frozen on top of earlier ones.
library;

import 'package:eqourse_work/app.dart';
import 'package:eqourse_work/main_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'switching tabs forward and back (Home -> Requests -> Home) shows target screen',
    (tester) async {
      tester.view
        ..physicalSize = const Size(402 * 3, 874 * 3)
        ..devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        ProviderScope(overrides: previewOverrides, child: const HorillaApp()),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      // Starts on Home.
      expect(find.text('Quick actions').hitTestable(), findsOneWidget);

      // Home -> Requests (higher index branch).
      await tester.tap(find.bySemanticsLabel('Requests'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Helpdesk & IT support').hitTestable(), findsOneWidget);
      expect(find.text('Quick actions').hitTestable(), findsNothing);

      // Requests -> Home (back to lower index branch).
      await tester.tap(find.bySemanticsLabel('Home'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Quick actions').hitTestable(), findsOneWidget);
      expect(find.text('Helpdesk & IT support').hitTestable(), findsNothing);

      // Home -> Me -> Time -> Team -> Home round-trip.
      await tester.tap(find.bySemanticsLabel('Me'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Privacy Policy').hitTestable(), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Time'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('My attendance').hitTestable(), findsOneWidget);
      expect(find.text('Privacy Policy').hitTestable(), findsNothing);

      await tester.tap(find.bySemanticsLabel('Team'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('My team').hitTestable(), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Home'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Quick actions').hitTestable(), findsOneWidget);
      expect(find.text('My team').hitTestable(), findsNothing);
    },
  );
}
