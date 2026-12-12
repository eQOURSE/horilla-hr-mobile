/// Verifies BiometricFrame uses a spacious 3:4 portrait framing without overflow.
library;

import 'package:eqourse_work/shared/widgets/biometric_frame.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('BiometricFrame renders natural 3:4 portrait aspect ratio', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          backgroundColor: Color(0xFF1C1C1C),
          body: Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: BiometricFrame(
                child: ColoredBox(color: Color(0xFF2B2B2B)),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final size = tester.getSize(find.byType(BiometricFrame));
    expect(size.width / size.height, closeTo(0.75, 0.02));
  });
}
