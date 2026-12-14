import 'package:flutter/material.dart';

import '../../core/theme/tokens.dart';

/// Supported minimal empty-state vector illustrations.
enum EmptyStateKind {
  allCaughtUp,
  emptyRequests,
  emptyActivity,
  noNotifications,
  noPayslips,
  noMatches,
}

/// Minimal 48pt single-stroke geometric illustration inside a soft tinted
/// squircle, matching [tokens.dart].
class EmptyStateIllustration extends StatelessWidget {
  const EmptyStateIllustration({super.key, required this.kind, this.size = 48});

  final EmptyStateKind kind;
  final double size;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final painter = CustomPaint(
      size: Size.square(size),
      painter: _EmptyStatePainter(kind),
    );

    if (reduceMotion) {
      return Semantics(excludeSemantics: true, child: painter);
    }

    return Semantics(
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.9, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: painter,
      ),
    );
  }
}

class _EmptyStatePainter extends CustomPainter {
  const _EmptyStatePainter(this.kind);

  final EmptyStateKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48.0;
    canvas.save();
    canvas.scale(scale, scale);

    final (fill, border, strokeColor) = switch (kind) {
      EmptyStateKind.allCaughtUp => (
        AppColors.successBg,
        AppColors.successBg,
        AppColors.success,
      ),
      EmptyStateKind.emptyRequests => (
        AppColors.bg2,
        AppColors.line2,
        AppColors.ink3,
      ),
      EmptyStateKind.emptyActivity => (
        AppColors.bg2,
        AppColors.line2,
        AppColors.ink3,
      ),
      EmptyStateKind.noNotifications => (
        AppColors.bg2,
        AppColors.line2,
        AppColors.ink3,
      ),
      EmptyStateKind.noPayslips => (
        AppColors.bg2,
        AppColors.line2,
        AppColors.ink3,
      ),
      EmptyStateKind.noMatches => (
        AppColors.bg2,
        AppColors.line2,
        AppColors.ink3,
      ),
    };

    final squircle = RRect.fromRectAndRadius(
      const Rect.fromLTWH(0, 0, 48, 48),
      const Radius.circular(14),
    );
    canvas.drawRRect(squircle, Paint()..color = fill);
    if (border != fill) {
      canvas.drawRRect(
        squircle,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    final stroke = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (kind) {
      case EmptyStateKind.allCaughtUp:
        canvas.drawCircle(const Offset(24, 24), 10, stroke);
        final check = Path()
          ..moveTo(19.5, 24.3)
          ..lineTo(22.6, 27.4)
          ..lineTo(28.8, 20.8);
        canvas.drawPath(check, stroke);
      case EmptyStateKind.emptyRequests:
        final tray = Path()
          ..moveTo(15, 25.5)
          ..lineTo(15, 31.5)
          ..quadraticBezierTo(15, 33.5, 17, 33.5)
          ..lineTo(31, 33.5)
          ..quadraticBezierTo(33, 33.5, 33, 31.5)
          ..lineTo(33, 25.5)
          ..lineTo(28, 25.5)
          ..lineTo(26.5, 28)
          ..lineTo(21.5, 28)
          ..lineTo(20, 25.5)
          ..close();
        canvas.drawPath(tray, stroke);
        final top = Path()
          ..moveTo(15.5, 25.5)
          ..lineTo(17.8, 16.5)
          ..quadraticBezierTo(18.2, 15, 19.7, 15)
          ..lineTo(28.3, 15)
          ..quadraticBezierTo(29.8, 15, 30.2, 16.5)
          ..lineTo(32.5, 25.5);
        canvas.drawPath(top, stroke);
      case EmptyStateKind.emptyActivity:
        canvas.drawCircle(const Offset(24, 24), 10, stroke);
        final hands = Path()
          ..moveTo(24, 18.5)
          ..lineTo(24, 24)
          ..lineTo(27.8, 26.2);
        canvas.drawPath(hands, stroke);
      case EmptyStateKind.noNotifications:
        final bell = Path()
          ..moveTo(18.2, 27.5)
          ..lineTo(18.2, 22)
          ..arcToPoint(
            const Offset(29.8, 22),
            radius: const Radius.circular(5.8),
          )
          ..lineTo(29.8, 27.5);
        canvas.drawPath(bell, stroke);
        canvas.drawLine(const Offset(16, 27.5), const Offset(32, 27.5), stroke);
        final clapper = Path()
          ..moveTo(21.8, 30.5)
          ..quadraticBezierTo(24, 32.5, 26.2, 30.5);
        canvas.drawPath(clapper, stroke);
      case EmptyStateKind.noPayslips:
        final doc = RRect.fromRectAndRadius(
          const Rect.fromLTWH(16.5, 14.5, 15, 19),
          const Radius.circular(3),
        );
        canvas.drawRRect(doc, stroke);
        canvas.drawLine(const Offset(20, 20), const Offset(28, 20), stroke);
        canvas.drawLine(const Offset(20, 24), const Offset(28, 24), stroke);
        canvas.drawLine(const Offset(20, 28), const Offset(24.5, 28), stroke);
      case EmptyStateKind.noMatches:
        canvas.drawCircle(const Offset(22, 22), 7, stroke);
        canvas.drawLine(
          const Offset(27.2, 27.2),
          const Offset(32.5, 32.5),
          stroke,
        );
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _EmptyStatePainter oldDelegate) =>
      oldDelegate.kind != kind;
}
