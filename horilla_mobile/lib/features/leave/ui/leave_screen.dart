import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/scope.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../../home/data/home_api.dart';
import '../data/leave_api.dart';
import '../data/leave_models.dart';

class LeaveScreen extends ConsumerWidget {
  const LeaveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(leaveOverviewProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Leave',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/time'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(leaveOverviewProvider.future),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(ref, overview),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(WidgetRef ref, AsyncValue<LeaveOverview> overview) {
    final data = overview.value;
    if (data != null) {
      return _LeaveBody(key: const ValueKey('data'), data: data);
    }

    final error = overview.error;
    if (error != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(leaveOverviewProvider),
      );
    }
    return const _LeaveSkeleton(key: ValueKey('skeleton'));
  }
}

class _LeaveBody extends StatelessWidget {
  const _LeaveBody({super.key, required this.data});

  final LeaveOverview data;

  @override
  Widget build(BuildContext context) {
    final carried = data.balances.fold<double>(
      0,
      (sum, b) => sum + b.carryforwardDays,
    );

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        if (data.balances.isEmpty)
          const _NoBalances()
        else
          _BalanceGrid(balances: data.balances),
        if (carried > 0) ...[
          const SizedBox(height: AppSpace.x10),
          Text(
            'Includes ${formatDays(carried)} carried-forward '
            '${carried == 1 ? 'day' : 'days'}, shown lighter on each ring.',
            style: AppText.meta,
          ),
        ],

        const SizedBox(height: AppSpace.x16),
        AppButton(
          label: 'Apply for leave',
          onPressed: () => context.push('/time/leave/apply'),
        ),
        const SizedBox(height: AppSpace.x12),
        AppCard(
          onTap: () => context.push('/time/leave/allocation'),
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Allocation request',
                      style: AppText.cardTitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text('Ask HR for extra days', style: AppText.meta),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.ink4),
            ],
          ),
        ),
        if (!Modules.compOff) ...[
          const SizedBox(height: AppSpace.x12),
          const _CompOffCard(),
        ],

        const SizedBox(height: AppSpace.x20),
        _Heading('My requests'),
        const SizedBox(height: AppSpace.x10),
        if (data.requests.isEmpty)
          const _EmptyRequests()
        else
          for (final request in data.requests) ...[
            _RequestCard(
              request: request,
              onTap: () => _showLeaveDetailSheet(context, request),
            ),
            const SizedBox(height: AppSpace.x10),
          ],

        if (data.holidays.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x10),
          const _Heading('Upcoming holidays'),
          const SizedBox(height: AppSpace.x10),
          _HolidaysCard(holidays: data.holidays),
        ],
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(
      text,
      style: AppText.cardTitle.copyWith(fontSize: 13.5, color: AppColors.ink2),
    ),
  );
}

/// Visible but non-interactive: `CompensatoryLeaveRequest` exists on the
/// server, but there is no REST route for it at all, so there is nothing
/// this card could actually call yet. Shown rather than hidden so the
/// feature is not a surprise once [Modules.compOff] flips on.
class _CompOffCard extends StatelessWidget {
  const _CompOffCard();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x16),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comp-off',
                  style: AppText.cardTitle.copyWith(
                    fontSize: 14,
                    color: AppColors.ink3,
                  ),
                ),
                const SizedBox(height: 2),
                Text('Encash extra hours worked', style: AppText.meta),
              ],
            ),
          ),
          Text('Coming soon', style: AppText.meta),
        ],
      ),
    );
  }
}

/// Colour per leave type, cycled in the handoff's order.
Color leaveTypeColor(int index) => const [
  AppColors.brandStrong,
  AppColors.info,
  AppColors.success,
  AppColors.warning,
][index % 4];

class _BalanceGrid extends StatelessWidget {
  const _BalanceGrid({required this.balances});

  final List<LeaveBalance> balances;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Three across; two once text is large enough that three cannot hold
        // a label.
        final scaled = MediaQuery.textScalerOf(context).scale(1);
        final columns = scaled > 1.4 ? 2 : 3;
        const gap = AppSpace.x10;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (var i = 0; i < balances.length; i++)
              SizedBox(
                width: width,
                child: _BalanceCard(
                  balance: balances[i],
                  color: leaveTypeColor(i),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard({required this.balance, required this.color});

  final LeaveBalance balance;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final total = balance.totalDays;
    final carried = balance.carryforwardDays;
    // The ring is the days you hold, split fresh / carried. It is not
    // "used of allocated": the server does not send the annual allocation,
    // and a ring pretending to know it would be a made-up number.
    final carriedShare = total <= 0 ? 0.0 : (carried / total).clamp(0.0, 1.0);

    return Semantics(
      // Its own node, so each balance is a separate screen-reader stop
      // rather than being merged with its neighbours.
      container: true,
      label:
          '${balance.type.name}: ${formatDays(total)} '
          '${total == 1 ? 'day' : 'days'} available'
          '${carried > 0 ? ', ${formatDays(carried)} carried forward' : ''}',
      excludeSemantics: true,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(10, 16, 10, 14),
        child: Column(
          children: [
            SizedBox(
              width: 64,
              height: 64,
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: 1),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 500),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) => CustomPaint(
                  painter: _DonutPainter(
                    color: total <= 0 ? AppColors.line : color,
                    carriedShare: carriedShare,
                    sweepProgress: progress,
                  ),
                  child: child,
                ),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        formatDays(total),
                        style: AppText.mono.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.x10),
            Text(
              _shortName(balance.type.name),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.cardTitle.copyWith(fontSize: 13),
            ),
            Text(
              carried > 0 ? '+${formatDays(carried)} carried' : 'days left',
              textAlign: TextAlign.center,
              style: AppText.mono.copyWith(fontSize: 10, color: AppColors.ink4),
            ),
          ],
        ),
      ),
    );
  }

  /// "Casual Leave" -> "Casual": the card already says it is leave.
  static String _shortName(String name) {
    final trimmed = name.replaceAll(
      RegExp(r'\s+leave$', caseSensitive: false),
      '',
    );
    return trimmed.isEmpty ? name : trimmed;
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.color,
    required this.carriedShare,
    required this.sweepProgress,
  });

  final Color color;
  final double carriedShare;
  final double sweepProgress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final arc = (Offset.zero & size).deflate(stroke / 2);
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = AppColors.bg2;
    canvas.drawArc(arc, 0, math.pi * 2, false, trackPaint);

    if (sweepProgress <= 0) return;

    const start = -math.pi / 2;
    final fullSweep = math.pi * 2 * sweepProgress;
    final freshSweep = fullSweep * (1 - carriedShare);
    final carriedSweep = fullSweep * carriedShare;

    if (carriedSweep > 0) {
      final carriedPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color.withValues(alpha: 0.35);
      canvas.drawArc(
        arc,
        start + freshSweep,
        carriedSweep,
        false,
        carriedPaint,
      );
    }

    if (freshSweep > 0) {
      final freshPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = color;
      canvas.drawArc(arc, start, freshSweep, false, freshPaint);
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.color != color ||
      old.carriedShare != carriedShare ||
      old.sweepProgress != sweepProgress;
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, this.onTap});

  final LeaveRequestSummary request;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final range =
        request.endDate == null ||
            request.endDate!.isAtSameMomentAs(request.startDate)
        ? DateFormat('d MMM').format(request.startDate)
        : '${DateFormat('d MMM').format(request.startDate)} – '
              '${DateFormat('d MMM').format(request.endDate!)}';

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpace.x16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: AppSpace.x8,
                  runSpacing: AppSpace.x4,
                  children: [
                    Text(
                      request.type?.name ?? 'Leave',
                      style: AppText.cardTitle.copyWith(fontSize: 14.5),
                    ),
                    if (request.paySplit != null)
                      _PaySplitPill(split: request.paySplit!)
                    else if (request.payPreference == 'unpaid')
                      const _MiniTag('Unpaid'),
                  ],
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  '$range · ${formatDays(request.requestedDays)} '
                  '${request.requestedDays == 1 ? 'day' : 'days'}',
                  style: AppText.body.copyWith(
                    fontSize: 12.5,
                    color: AppColors.ink2,
                  ),
                ),
                if (request.description != null) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text(
                    request.description!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.x8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              StatusChip(request.status.label, tone: _tone(request.status)),
              if (request.status == LeaveStatus.requested ||
                  request.status == LeaveStatus.approved) ...[
                const SizedBox(height: AppSpace.x6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.ink4,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  static StatusTone _tone(LeaveStatus status) => switch (status) {
    LeaveStatus.approved => StatusTone.success,
    LeaveStatus.rejected => StatusTone.danger,
    LeaveStatus.cancelled => StatusTone.neutral,
    // Still approved, still in force -- warning, not neutral, because
    // something is outstanding on it.
    LeaveStatus.cancelRequested => StatusTone.warning,
    LeaveStatus.requested => StatusTone.warning,
  };
}

class _PaySplitPill extends StatelessWidget {
  const _PaySplitPill({required this.split});

  final (double paid, double unpaid) split;

  @override
  Widget build(BuildContext context) {
    final (paid, unpaid) = split;
    final label = unpaid == 0
        ? '${formatDays(paid)}d paid'
        : paid == 0
        ? '${formatDays(unpaid)}d unpaid'
        : '${formatDays(paid)}d paid · ${formatDays(unpaid)}d unpaid';
    return _MiniTag(label);
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.x6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.line),
      ),
      child: Text(
        text,
        style: AppText.meta.copyWith(fontSize: 10.5, color: AppColors.ink3),
      ),
    );
  }
}

Future<void> _showLeaveDetailSheet(
  BuildContext context,
  LeaveRequestSummary request,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => UncontrolledProviderScope(
      container: ProviderScope.containerOf(context),
      child: _LeaveDetailSheet(request: request),
    ),
  );
}

class _LeaveDetailSheet extends ConsumerStatefulWidget {
  const _LeaveDetailSheet({required this.request});

  final LeaveRequestSummary request;

  @override
  ConsumerState<_LeaveDetailSheet> createState() => _LeaveDetailSheetState();
}

class _LeaveDetailSheetState extends ConsumerState<_LeaveDetailSheet> {
  final _reasonController = TextEditingController();
  bool _confirmCancel = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _withdraw() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(leaveApiProvider).withdraw(widget.request.id);
      ref.invalidate(leaveOverviewProvider);
      ref.invalidate(homeProvider);
      if (!mounted) return;
      ref
          .read(toastProvider.notifier)
          .show('Leave request withdrawn', tone: ToastTone.success);
      Navigator.of(context).pop();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _busy = false;
      });
    }
  }

  Future<void> _requestCancellation() async {
    HapticFeedback.mediumImpact();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(leaveApiProvider)
          .requestCancellation(
            widget.request.id,
            reason: _reasonController.text,
          );
      ref.invalidate(leaveOverviewProvider);
      ref.invalidate(homeProvider);
      if (!mounted) return;
      ref
          .read(toastProvider.notifier)
          .show(
            'Cancellation requested · waiting for approval',
            tone: ToastTone.success,
          );
      Navigator.of(context).pop();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        _error = failure.message;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final range = r.endDate == null || r.endDate!.isAtSameMomentAs(r.startDate)
        ? DateFormat('EEE, d MMM yyyy').format(r.startDate)
        : '${DateFormat('d MMM').format(r.startDate)} – '
              '${DateFormat('d MMM yyyy').format(r.endDate!)}';

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.card),
        ),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x12,
        AppSpace.screen,
        AppSpace.x20 + bottomInset,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.line,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.x16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        r.type?.name ?? 'Leave',
                        style: AppText.cardTitle.copyWith(fontSize: 18),
                      ),
                      const SizedBox(height: AppSpace.x4),
                      Text(
                        '$range · ${formatDays(r.requestedDays)} '
                        '${r.requestedDays == 1 ? 'day' : 'days'}',
                        style: AppText.body.copyWith(color: AppColors.ink2),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.x8),
                StatusChip(r.status.label, tone: _RequestCard._tone(r.status)),
              ],
            ),
            if (r.paySplit != null) ...[
              const SizedBox(height: AppSpace.x12),
              _DetailBanner(
                icon: Icons.account_balance_wallet_outlined,
                text:
                    'Pay split: ${formatDays(r.paySplit!.$1)} '
                    '${r.paySplit!.$1 == 1 ? 'day' : 'days'} paid · '
                    '${formatDays(r.paySplit!.$2)} '
                    '${r.paySplit!.$2 == 1 ? 'day' : 'days'} unpaid',
              ),
            ] else if (r.payPreference == 'unpaid') ...[
              const SizedBox(height: AppSpace.x12),
              const _DetailBanner(
                icon: Icons.money_off_csred_outlined,
                text: 'Requested as unpaid leave (balance untouched).',
              ),
            ],
            if (r.description != null) ...[
              const SizedBox(height: AppSpace.x14),
              const EyebrowLabel('Reason'),
              const SizedBox(height: AppSpace.x4),
              Text(r.description!, style: AppText.body),
            ],
            if (r.rejectReason != null) ...[
              const SizedBox(height: AppSpace.x14),
              const EyebrowLabel('Manager note'),
              const SizedBox(height: AppSpace.x4),
              Text(
                r.rejectReason!,
                style: AppText.body.copyWith(color: AppColors.danger),
              ),
            ],
            if (r.status == LeaveStatus.cancelRequested) ...[
              const SizedBox(height: AppSpace.x14),
              const _DetailBanner(
                icon: Icons.hourglass_top_rounded,
                text:
                    'Awaiting manager decision. Your leave stays approved '
                    'until reviewed.',
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: AppSpace.x12),
              Text(
                _error!,
                style: AppText.meta.copyWith(color: AppColors.danger),
              ),
            ],
            if (r.status == LeaveStatus.requested) ...[
              const SizedBox(height: AppSpace.x20),
              AppButton(
                label: _busy ? 'Withdrawing…' : 'Withdraw request',
                tone: AppButtonTone.outlinedDanger,
                onPressed: _busy ? null : _withdraw,
              ),
            ],
            if (r.status == LeaveStatus.approved) ...[
              const SizedBox(height: AppSpace.x20),
              if (!_confirmCancel)
                AppButton(
                  label: 'Request cancellation',
                  tone: AppButtonTone.outlinedDanger,
                  onPressed: _busy
                      ? null
                      : () => setState(() => _confirmCancel = true),
                )
              else ...[
                AppInsetField(
                  label: 'Cancellation reason (optional)',
                  hintText: 'Why are your plans changing?',
                  controller: _reasonController,
                ),
                const SizedBox(height: AppSpace.x8),
                Text(
                  'Your manager reviews this request. Until approved, your '
                  'leave stays booked.',
                  style: AppText.meta,
                ),
                const SizedBox(height: AppSpace.x14),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Keep leave',
                        tone: AppButtonTone.quiet,
                        onPressed: _busy
                            ? null
                            : () => setState(() => _confirmCancel = false),
                      ),
                    ),
                    const SizedBox(width: AppSpace.x10),
                    Expanded(
                      child: AppButton(
                        label: _busy ? 'Sending…' : 'Send request',
                        tone: AppButtonTone.danger,
                        onPressed: _busy ? null : _requestCancellation,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailBanner extends StatelessWidget {
  const _DetailBanner({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.x12),
      decoration: BoxDecoration(
        color: AppColors.bg,
        borderRadius: BorderRadius.circular(AppRadii.field),
        border: Border.all(color: AppColors.line2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: AppColors.ink3),
          const SizedBox(width: AppSpace.x8),
          Expanded(
            child: Text(
              text,
              style: AppText.meta.copyWith(color: AppColors.ink2),
            ),
          ),
        ],
      ),
    );
  }
}

class _HolidaysCard extends StatefulWidget {
  const _HolidaysCard({required this.holidays});

  final List<Holiday> holidays;

  @override
  State<_HolidaysCard> createState() => _HolidaysCardState();
}

class _HolidaysCardState extends State<_HolidaysCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final visible = _showAll
        ? widget.holidays
        : widget.holidays.take(5).toList();
    final hasOverflow = widget.holidays.length > 5;
    final remaining = widget.holidays.length - 5;

    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < visible.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.line2),
            _HolidayRow(holiday: visible[i]),
          ],
          if (hasOverflow) ...[
            const Divider(height: 1, color: AppColors.line2),
            Semantics(
              button: true,
              label: _showAll
                  ? 'Show fewer holidays'
                  : 'Show $remaining more holidays',
              excludeSemantics: true,
              child: Pressable(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _showAll = !_showAll);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: kMinHitTarget),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          _showAll ? 'Show fewer' : 'Show $remaining more',
                          style: AppText.meta.copyWith(
                            color: AppColors.brandStrong,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: AppSpace.x4),
                        Icon(
                          _showAll ? Icons.expand_less : Icons.expand_more,
                          size: 16,
                          color: AppColors.brandStrong,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _HolidayRow extends StatelessWidget {
  const _HolidayRow({required this.holiday});

  final Holiday holiday;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              holiday.name,
              style: AppText.cardTitle.copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            DateFormat('d MMM').format(holiday.startDate),
            style: AppText.mono.copyWith(fontSize: 12),
          ),
        ],
      ),
    );
  }
}

/// `2.0` reads as `2`, `8.5` stays `8.5`. Leave is counted in half-days, so a
/// trailing `.0` is noise on every whole number.
String formatDays(double days) {
  if (days == days.roundToDouble()) return days.toStringAsFixed(0);
  return days.toStringAsFixed(1);
}

class _NoBalances extends StatelessWidget {
  const _NoBalances();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const EyebrowLabel('No leave assigned'),
          const SizedBox(height: AppSpace.x8),
          Text(
            'No leave types have been assigned to you yet. Your HR team sets '
            'these up.',
            style: AppText.body,
          ),
        ],
      ),
    );
  }
}

class _EmptyRequests extends StatelessWidget {
  const _EmptyRequests();

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x20),
      child: Column(
        children: [
          const EmptyStateIllustration(kind: EmptyStateKind.emptyRequests),
          const SizedBox(height: AppSpace.x10),
          Text(
            'You have not requested any leave.',
            textAlign: TextAlign.center,
            style: AppText.body,
          ),
        ],
      ),
    );
  }
}

class _LeaveSkeleton extends StatelessWidget {
  const _LeaveSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 136),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 56),
        SizedBox(height: AppSpace.x20),
        AppCard.skeleton(height: 160),
      ],
    );
  }
}
