import 'package:eqourse_work/features/punch/ui/punch_photo_capture_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('camera failure gives a safe message and lets the user retry', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/camera');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var attempts = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'availableCameras');
      attempts++;
      if (attempts == 1) {
        throw PlatformException(
          code: 'unexpected',
          message: 'Internal Android exception',
        );
      }
      return <Map<String, Object>>[];
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: PunchPhotoCaptureScreen()));
    await tester.pumpAndSettle();

    expect(
      find.text('The camera could not open. Please try again.'),
      findsOneWidget,
    );
    expect(find.textContaining('Internal Android exception'), findsNothing);
    expect(find.text('Submit'), findsNothing);

    await tester.tap(find.text('Retry camera'));
    await tester.pumpAndSettle();
    expect(attempts, 2);
    expect(find.text('No camera is available on this device.'), findsOneWidget);
  });
}
