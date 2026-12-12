import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/hold_to_confirm_button.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../../home/data/home_models.dart';
import '../../home/ui/live_clock.dart';
import '../data/punch_controller.dart';
import 'punch_photo_capture_screen.dart';

/// Screen 3 of the handoff: confirm a punch.
///
/// No map tiles. The handoff draws a radar header "for the real map SDK",
/// carrying a live position, accuracy halo and distance from the fence.
///
/// Check-out is hold-to-confirm; check-in is a plain tap. A punch is written
/// to the server the moment it fires and there is no endpoint to take one
/// back, so the accidental-touch guard sits in front of the one that ends a
/// working day rather than behind it as an Undo.
class PunchScreen extends ConsumerStatefulWidget {
  const PunchScreen({
    super.key,
    required this.isClockingIn,
    required this.geofence,
    this.today = TodayTotals.zero,
    this.clockInTime,
    this.attendancePaused = false,
  });

  final bool isClockingIn;
  final GeofenceState geofence;
  final TodayTotals today;
  final String? clockInTime;
  final bool attendancePaused;

  @override
  ConsumerState<PunchScreen> createState() => _PunchScreenState();
}

class _PunchScreenState extends ConsumerState<PunchScreen> {
  PunchPreparation? _preparation;
  bool _submitting = false;
  String? _error;

  /// Set the instant the server confirms the punch, cleared only by leaving
  /// the screen. While it holds, the screen shows an unmistakable success
  /// state instead of popping immediately -- an instant, silent return to
  /// Home is easy to read as "the hold didn't register," and holding again
  /// then gets a real, correct "already checked out" from the server. This
  /// is that bug, fixed at the one place it can be: make success visible
  /// before the screen changes, not after.
  String? _confirmedAt;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() {
      _preparation = null;
      _error = null;
    });

    final preparation = await ref
        .read(punchControllerProvider)
        .prepare(isClockingIn: widget.isClockingIn, geofence: widget.geofence);
    if (mounted) setState(() => _preparation = preparation);
  }

  Future<void> _onHoldConfirmed() async {
    unawaited(HapticFeedback.mediumImpact());
    await _confirmThenSubmit();
  }

  Future<void> _confirmThenSubmit() async {
    final photo = await context.push<PunchPhotoCaptureResult>(
      '/punch/face-check',
    );
    if (photo == null || !mounted) return;
    final preparation = _preparation;
    if (preparation == null) return;
    setState(
      () => _preparation = PunchPreparation(
        isClockingIn: preparation.isClockingIn,
        coordinates: preparation.coordinates,
        fence: preparation.fence,
        locationFailure: preparation.locationFailure,
        faceImage: photo.jpegBytes,
        faceCapturedAt: photo.capturedAt,
        maximumAccuracy: preparation.maximumAccuracy,
      ),
    );
    await _submit();
  }

  Future<void> _submit() async {
    final preparation = _preparation;
    // _confirmedAt: the punch already landed. A late second call from the
    // same hold must not surface "Already clocked-out" over the success.
    if (preparation == null ||
        !preparation.canSubmit ||
        _submitting ||
        _confirmedAt != null) {
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final warning = await ref
          .read(punchControllerProvider)
          .submit(preparation);
      if (!mounted) return;
      final at = DateFormat('HH:mm').format(DateTime.now());
      setState(() => _confirmedAt = at);
      if (warning != null) {
        await _showCheckoutWarningSheet(warning);
        if (mounted) context.pop(true);
        return;
      }
      ref
          .read(toastProvider.notifier)
          .show(
            widget.isClockingIn ? 'Checked in at $at' : 'Checked out at $at',
          );
      // A beat to actually see it, not a threshold tuned against anything --
      // long enough to register as a deliberate pause, short enough that it
      // never feels like the app is stuck.
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) context.pop(true);
      return;
    } on ApiFailure catch (failure) {
      // Stays on screen, in words, until acted on: the punch did not
      // register, and a toast that scrolls away is how people go home
      // believing it did. A success that already landed wins over a late
      // "already clocked out" from a second call on the same hold.
      if (mounted && _confirmedAt == null) {
        setState(() => _error = failure.message);
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _showCheckoutWarningSheet(String warning) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.hero),
          ),
          border: Border(top: BorderSide(color: AppColors.onDarkLine)),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpace.x20,
          AppSpace.x14,
          AppSpace.x20,
          MediaQuery.paddingOf(sheetContext).bottom + AppSpace.x20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.onDarkLine,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.x18),
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: const BoxDecoration(
                    color: AppColors.warningBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.schedule_outlined,
                    size: 18,
                    color: AppColors.warningInk,
                  ),
                ),
                const SizedBox(width: AppSpace.x12),
                Expanded(
                  child: Text(
                    'Checkout saved',
                    style: AppText.cardTitle.copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.surface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x12),
            Text(
              warning,
              style: AppText.body.copyWith(color: AppColors.onDark2),
            ),
            const SizedBox(height: AppSpace.x20),
            AppButton(
              label: 'OK',
              tone: AppButtonTone.onDark,
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final preparation = _preparation;
    final verb = widget.isClockingIn ? 'Check in' : 'Check out';
    final ready =
        (preparation?.canSubmit ?? false) &&
        !_submitting &&
        !widget.attendancePaused;
    final worked = widget.today.workedSeconds;
    final confirmedAt = _confirmedAt;

    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Column(
        children: [
          AppTopBar(title: verb, onDark: true, onBack: () => context.pop()),
          if (confirmedAt != null)
            Expanded(
              child: _ConfirmedView(
                isClockingIn: widget.isClockingIn,
                at: confirmedAt,
              ),
            )
          else
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpace.x20,
                  AppSpace.x10,
                  AppSpace.x20,
                  MediaQuery.paddingOf(context).bottom + AppSpace.x20,
                ),
                children: [
                  if (widget.attendancePaused) ...[
                    const _Banner(
                      text:
                          'Attendance is paused for your account. Check with '
                          'HR before recording a punch.',
                      background: AppColors.warningBg,
                      ink: AppColors.warningInk,
                      icon: Icons.pause_circle_outline,
                    ),
                    const SizedBox(height: AppSpace.x12),
                  ],

                  _LocationPanel(
                    geofence: widget.geofence,
                    preparation: preparation,
                    onRetryGps: _prepare,
                  ),

                  if (preparation?.blockedReason != null) ...[
                    const SizedBox(height: AppSpace.x12),
                    _Banner(
                      text: preparation!.blockedReason!,
                      background: preparation.isAdvisoryOnly
                          ? AppColors.infoBg
                          : AppColors.warningBg,
                      ink: preparation.isAdvisoryOnly
                          ? AppColors.infoInk
                          : AppColors.warningInk,
                      icon: preparation.isAdvisoryOnly
                          ? Icons.info_outline
                          : Icons.warning_amber_rounded,
                    ),
                  ],

                  const SizedBox(height: AppSpace.x14),
                  _Summary(
                    rows: [
                      if (!widget.isClockingIn)
                        ('Checked in', widget.clockInTime ?? '—'),
                      if (!widget.isClockingIn)
                        ('Worked so far', formatHm(worked)),
                      (
                        'Break',
                        formatShort(
                          TodayTotals.secondsOf(widget.today.breakTime) ?? 0,
                        ),
                      ),
                      ('Location check', _fenceLabel(preparation)),
                    ],
                  ),

                  const SizedBox(height: AppSpace.x16),
                  Text(
                    widget.isClockingIn
                        ? 'Your punch is recorded by the server, which checks '
                              'your location again when it arrives.'
                        : 'Punching out records ${formatHm(worked)} against your '
                              'hour account. Biometric device records reconcile '
                              'with it later.',
                    style: AppText.body.copyWith(
                      fontSize: 12.5,
                      color: AppColors.onDark2,
                    ),
                  ),

                  if (_error != null) ...[
                    const SizedBox(height: AppSpace.x14),
                    _Banner(
                      text: "Your punch did not register. ${_error!}",
                      background: AppColors.dangerBg,
                      ink: AppColors.danger,
                      icon: Icons.error_outline,
                    ),
                  ],

                  const SizedBox(height: AppSpace.x20),
                  if (widget.isClockingIn)
                    AppButton(
                      label: _submitting ? 'Recording…' : 'Check in',
                      tone: AppButtonTone.onDark,
                      onPressed: ready ? _confirmThenSubmit : null,
                    )
                  else ...[
                    HoldToConfirmButton(
                      label: _submitting ? 'Recording…' : 'Hold to check out',
                      holdingLabel: 'Keep holding…',
                      enabled: ready,
                      onConfirmed: _onHoldConfirmed,
                    ),
                    const SizedBox(height: AppSpace.x12),
                    Text(
                      'Press and hold for a second — prevents accidental '
                      'punches',
                      textAlign: TextAlign.center,
                      style: AppText.meta.copyWith(color: AppColors.onDark2),
                    ),
                  ],
                  const SizedBox(height: AppSpace.x4),
                  Center(
                    child: Semantics(
                      button: true,
                      label: 'Not now',
                      excludeSemantics: true,
                      child: Pressable(
                        onTap: () => context.pop(),
                        child: SizedBox(
                          height: kMinHitTarget,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpace.x16,
                              ),
                              child: Text(
                                'Not now',
                                style: AppText.body.copyWith(
                                  fontSize: 14,
                                  color: AppColors.onDark2,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _fenceLabel(PunchPreparation? preparation) {
    if (preparation == null) return 'Checking…';
    if (!widget.geofence.enabled) return 'Not required';
    final fence = preparation.fence;
    if (fence == null) return 'Location needed';
    return fence.isInside ? 'Inside the fence' : 'Outside the fence';
  }
}

/// Replaces the whole screen the instant the server confirms the punch.
///
/// The bug this exists for: an instant, silent pop back to Home after a
/// completed hold reads as "nothing happened," and holding again then gets a
/// correct -- but confusing -- "already checked out" from the server, because
/// by then it genuinely is. A large checkmark and the exact time is not
/// something a screen reader or a glance can misread as a no-op, and there is
/// no button left on screen to press again.
class _ConfirmedView extends StatefulWidget {
  const _ConfirmedView({required this.isClockingIn, required this.at});

  final bool isClockingIn;
  final String at;

  @override
  State<_ConfirmedView> createState() => _ConfirmedViewState();
}

class _ConfirmedViewState extends State<_ConfirmedView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.value = 1;
    } else if (_controller.status == AnimationStatus.dismissed) {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.isClockingIn ? 'Checked in' : 'Checked out';
    final scale = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.72, curve: Curves.easeOutBack),
    );
    final check = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.28, 1.0, curve: Curves.easeOutCubic),
    );

    return Semantics(
      liveRegion: true,
      label: '$label at ${widget.at}',
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ScaleTransition(
              scale: scale,
              child: Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: AppColors.successDot,
                  shape: BoxShape.circle,
                ),
                child: AnimatedBuilder(
                  animation: check,
                  builder: (context, _) => CustomPaint(
                    painter: _CheckPainter(progress: check.value),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.x20),
            Text(
              label,
              style: AppText.cardTitle.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppColors.surface,
              ),
            ),
            const SizedBox(height: AppSpace.x6),
            Text(
              'at ${widget.at}',
              style: AppText.mono.copyWith(
                fontSize: 14,
                color: AppColors.onDark2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final full = Path()
      ..moveTo(size.width * 0.29, size.height * 0.51)
      ..lineTo(size.width * 0.44, size.height * 0.66)
      ..lineTo(size.width * 0.72, size.height * 0.36);

    final drawn = Path();
    for (final metric in full.computeMetrics()) {
      drawn.addPath(
        metric.extractPath(0, metric.length * progress.clamp(0.0, 1.0)),
        Offset.zero,
      );
    }

    canvas.drawPath(
      drawn,
      Paint()
        ..color = AppColors.ink
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter old) => old.progress != progress;
}

/// Geofence Radar header carrying live GPS fix, accuracy halo, and inline
/// Retry GPS control when location fails or accuracy exceeds the limit.
class _LocationPanel extends StatelessWidget {
  const _LocationPanel({
    required this.geofence,
    required this.preparation,
    required this.onRetryGps,
  });

  final GeofenceState geofence;
  final PunchPreparation? preparation;
  final VoidCallback onRetryGps;

  @override
  Widget build(BuildContext context) {
    final p = preparation;
    final fence = p?.fence;
    final ok = p?.canSubmit ?? false;
    final needsRetry = p != null && p.needsLocationRetry;

    final String headline;
    if (p == null) {
      headline = 'Checking your location…';
    } else if (fence != null) {
      headline = fence.description;
    } else if (p.blockedReason == null) {
      headline = 'No location check required here';
    } else {
      headline = 'Location needed';
    }

    return Semantics(
      label: headline,
      excludeSemantics: true,
      child: Container(
        // A minimum, not a fixed height: at 2x text the coordinates and the
        // distance line need more than 168pt.
        constraints: const BoxConstraints(minHeight: 168),
        width: double.infinity,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.onDarkLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: CustomPaint(
          painter: _GeofenceRadarPainter(geofence: geofence, preparation: p),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.x16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _PulseDot(
                    color: p == null
                        ? AppColors.onDark2
                        : ok
                        ? AppColors.successDot
                        : AppColors.warning,
                  ),
                  if (p?.coordinates != null) ...[
                    const SizedBox(height: AppSpace.x10),
                    Text(
                      '${_deg(p!.coordinates!.latitude, 'N', 'S')}, '
                      '${_deg(p.coordinates!.longitude, 'E', 'W')}',
                      style: AppText.mono.copyWith(
                        fontSize: 11,
                        color: AppColors.onDark2,
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSpace.x6),
                  Text(
                    headline,
                    textAlign: TextAlign.center,
                    style: AppText.cardTitle.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.surface,
                    ),
                  ),
                  if (needsRetry) ...[
                    const SizedBox(height: AppSpace.x10),
                    Semantics(
                      button: true,
                      label: 'Retry GPS',
                      excludeSemantics: true,
                      child: Pressable(
                        onTap: onRetryGps,
                        child: Container(
                          constraints: const BoxConstraints(
                            minHeight: kMinHitTarget,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpace.x14,
                            vertical: AppSpace.x8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.onDarkTile,
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            border: Border.all(color: AppColors.onDarkLine),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.my_location,
                                size: 15,
                                color: AppColors.surface,
                              ),
                              const SizedBox(width: AppSpace.x6),
                              Text(
                                'Retry GPS',
                                style: AppText.cardTitle.copyWith(
                                  fontSize: 12.5,
                                  color: AppColors.surface,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _deg(double value, String positive, String negative) =>
      '${value.abs().toStringAsFixed(4)}° ${value >= 0 ? positive : negative}';
}

class _GeofenceRadarPainter extends CustomPainter {
  const _GeofenceRadarPainter({
    required this.geofence,
    required this.preparation,
  });

  final GeofenceState geofence;
  final PunchPreparation? preparation;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF232323),
    );

    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide * 0.44;
    final ringPaint = Paint()
      ..color = AppColors.onDarkLine
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final factor in const [0.38, 0.68, 0.98]) {
      canvas.drawCircle(center, maxRadius * factor, ringPaint);
    }

    final axisPaint = Paint()
      ..color = AppColors.onDarkLine.withValues(alpha: 0.45)
      ..strokeWidth = 1;
    canvas.drawLine(
      Offset(center.dx - maxRadius, center.dy),
      Offset(center.dx + maxRadius, center.dy),
      axisPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - maxRadius),
      Offset(center.dx, center.dy + maxRadius),
      axisPaint,
    );

    final p = preparation;
    final coords = p?.coordinates;
    if (p == null || coords == null) return;

    final fence = p.fence;
    final ok = p.canSubmit;
    final inside = fence?.isInside ?? true;
    final accent = ok && inside ? AppColors.successDot : AppColors.warning;

    if (geofence.enabled && fence != null) {
      canvas.drawCircle(
        center,
        maxRadius * 0.68,
        Paint()
          ..color = accent.withValues(alpha: 0.32)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    Offset dotOffset = center;
    if (fence != null &&
        fence.radius > 0 &&
        geofence.latitude != null &&
        geofence.longitude != null) {
      final ratio = (fence.distanceFromCentre / fence.radius).clamp(0.0, 1.35);
      final dLat = coords.latitude - geofence.latitude!;
      final dLon = coords.longitude - geofence.longitude!;
      final angle = (dLat == 0 && dLon == 0)
          ? -math.pi / 4
          : math.atan2(-dLat, dLon);
      final dist = maxRadius * 0.68 * ratio;
      dotOffset =
          center + Offset(math.cos(angle) * dist, math.sin(angle) * dist);
    }

    final acc = coords.accuracy;
    if (acc != null && acc.isFinite && acc > 0) {
      final haloRadius = 8 + (acc / p.maximumAccuracy).clamp(0.1, 1.6) * 16.0;
      canvas.drawCircle(
        dotOffset,
        haloRadius,
        Paint()..color = accent.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        dotOffset,
        haloRadius,
        Paint()
          ..color = accent.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    canvas.drawCircle(dotOffset, 4.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(_GeofenceRadarPainter old) =>
      old.geofence.enabled != geofence.enabled ||
      old.preparation != preparation;
}

class _PulseDot extends StatefulWidget {
  const _PulseDot({required this.color});

  final Color color;

  @override
  State<_PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<_PulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Honour "reduce motion": the dot still says where you are, it just
    // stops breathing.
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    return SizedBox(
      width: 30,
      height: 30,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: 14 + 16 * _c.value,
              height: 14 + 16 * _c.value,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: 0.35 * (1 - _c.value)),
              ),
            ),
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFF333333),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                border: i == rows.length - 1
                    ? null
                    : const Border(
                        bottom: BorderSide(color: AppColors.onDarkLine),
                      ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: AppText.body.copyWith(color: AppColors.onDark2),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x12),
                  Flexible(
                    // Align, or the value sits at the start of its half of the row:
                    // an Expanded label and a Flexible value split the width evenly.
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: Text(
                        rows[i].$2,
                        textAlign: TextAlign.end,
                        style: AppText.mono.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.surface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.text,
    required this.background,
    required this.ink,
    this.icon,
  });

  final String text;
  final Color background;
  final Color ink;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpace.x12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadii.tile),
        ),
        child: icon == null
            ? Text(text, style: AppText.body.copyWith(color: ink))
            : Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(icon, size: 18, color: ink),
                  ),
                  const SizedBox(width: AppSpace.x10),
                  Expanded(
                    child: Text(text, style: AppText.body.copyWith(color: ink)),
                  ),
                ],
              ),
      ),
    );
  }
}

/// What the punch screen needs from wherever it was opened.
///
/// Carried as route `extra` rather than re-fetched: home already knows all of
/// it, and a second fetch would let the two screens disagree about which way
/// the punch goes -- offering "Check in" to someone already clocked in.
class PunchArgs {
  const PunchArgs({
    required this.isClockingIn,
    required this.geofence,
    this.today = TodayTotals.zero,
    this.clockInTime,
    this.attendancePaused = false,
  });

  final bool isClockingIn;
  final GeofenceState geofence;
  final TodayTotals today;
  final String? clockInTime;
  final bool attendancePaused;
}
