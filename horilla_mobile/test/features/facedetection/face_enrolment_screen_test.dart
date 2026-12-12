/// Face enrolment discloses server storage and requires consent before the camera opens.
library;

import 'package:eqourse_work/core/theme/app_theme.dart';
import 'package:eqourse_work/features/facedetection/ui/face_enrolment_screen.dart';
import 'package:eqourse_work/l10n/app_localizations.dart';
import 'package:eqourse_work/shared/widgets/app_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: buildAppTheme(),
    localizationsDelegates: const [
      AppL10n.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: AppL10n.supportedLocales,
    home: child,
  ),
);

void main() {
  testWidgets(
    'shows server storage disclosure and requires consent before taking a photo',
    (tester) async {
      await tester.pumpWidget(_wrap(const FaceEnrolmentScreen()));

      expect(
        find.textContaining('uploaded over HTTPS and stored on the server'),
        findsOneWidget,
      );
      expect(find.text('Read Privacy Policy'), findsOneWidget);

      final checkboxBefore = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkboxBefore.value, isFalse);

      final buttonBefore = tester.widget<AppButton>(find.byType(AppButton));
      expect(buttonBefore.onPressed, isNull);
      expect(find.text('Take photo'), findsNothing);

      await tester.tap(find.byType(Checkbox));
      await tester.pump();

      final checkboxAfter = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(checkboxAfter.value, isTrue);

      final buttonAfter = tester.widget<AppButton>(find.byType(AppButton));
      expect(buttonAfter.onPressed, isNotNull);
    },
  );
}
