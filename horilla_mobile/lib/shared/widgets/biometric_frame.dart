import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// Shared portrait biometric face-guide overlay.
///
/// Uses a natural 3:4 portrait aspect ratio with a generous selfie oval and
/// corner brackets that turn [AppColors.successDot] once captured.
class BiometricFrame extends StatelessWidget {
  const BiometricFrame({
    super.key,
    required this.child,
    this.captured = false,
    this.borderRadius = AppRadii.card,
  });

  final Widget child;
  final bool captured;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 3 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            IgnorePointer(
              child: CustomPaint(
                painter: _BiometricFramePainter(captured: captured),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders [CameraPreview] at its natural sensor aspect ratio inside a
/// `BoxFit.cover` box so front cameras never stretch inside portrait frames.
class BiometricCameraPreview extends StatelessWidget {
  const BiometricCameraPreview({super.key, required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final rawRatio = controller.value.isInitialized
        ? controller.value.aspectRatio
        : 4 / 3;
    final isPortrait =
        MediaQuery.orientationOf(context) == Orientation.portrait;
    final previewRatio = rawRatio > 0
        ? (isPortrait && rawRatio > 1 ? 1 / rawRatio : rawRatio)
        : 3 / 4;
    const baseHeight = 1000.0;

    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(
        width: baseHeight * previewRatio,
        height: baseHeight,
        child: CameraPreview(controller),
      ),
    );
  }
}

class _BiometricFramePainter extends CustomPainter {
  const _BiometricFramePainter({required this.captured});

  final bool captured;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ovalRect = Rect.fromCenter(
      center: rect.center.translate(0, -size.height * 0.02),
      width: size.width * 0.72,
      height: size.height * 0.66,
    );

    final scrimPath = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(rect)
      ..addOval(ovalRect);

    canvas.drawPath(scrimPath, Paint()..color = const Color(0x441C1C1C));

    final guideColor = captured ? AppColors.successDot : Colors.white;

    canvas.drawOval(
      ovalRect,
      Paint()
        ..color = guideColor.withValues(alpha: captured ? 0.92 : 0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75,
    );

    final bracketBounds = ovalRect.inflate(size.shortestSide * 0.045);
    final arm = size.shortestSide * 0.095;
    final bracketPaint = Paint()
      ..color = guideColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final l = bracketBounds.left;
    final t = bracketBounds.top;
    final r = bracketBounds.right;
    final b = bracketBounds.bottom;

    final brackets = Path()
      // Top-left
      ..moveTo(l, t + arm)
      ..lineTo(l, t)
      ..lineTo(l + arm, t)
      // Top-right
      ..moveTo(r - arm, t)
      ..lineTo(r, t)
      ..lineTo(r, t + arm)
      // Bottom-left
      ..moveTo(l, b - arm)
      ..lineTo(l, b)
      ..lineTo(l + arm, b)
      // Bottom-right
      ..moveTo(r - arm, b)
      ..lineTo(r, b)
      ..lineTo(r, b - arm);

    canvas.drawPath(brackets, bracketPaint);
  }

  @override
  bool shouldRepaint(covariant _BiometricFramePainter oldDelegate) =>
      oldDelegate.captured != captured;
}
