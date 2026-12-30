/// Dedicated Early Check-in & Overtime Review screen (`.eq-time-review` layout
/// adapted to v2 tokens): summary strip, kind/status filters, shift vs logged
/// delta pills, Approve / Reject actions, and reviewer audit history.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/toast.dart';
import '../../home/data/home_api.dart';
import '../data/approvals_api.dart';
import '../data/approvals_controller.dart';

final webTimeReviewsProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(approvalsApiProvider).fetchWebTimeReviews(),
);

enum _TimeReviewFilter {
  all('All'),
  pending('Pending'),
  early('Early in'),
  overtime('Overtime');

  const _TimeReviewFilter(this.label);

  final String label;
}

class TimeReviewScreen extends ConsumerStatefulWidget {
  const TimeReviewScreen({super.key});

  @override
  ConsumerState<TimeReviewScreen> createState() => _TimeReviewScreenState();
}

class _TimeReviewScreenState extends ConsumerState<TimeReviewScreen> {
  _TimeReviewFilter _filter = _TimeReviewFilter.all;
  bool _busy = false;
  String? _error;

  Future<void> _decide(int id, String decision) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(approvalsApiProvider).decideWebTimeReview(id, decision);
      if (!mounted) return;
      ref.invalidate(webTimeReviewsProvider);
      ref.invalidate(approvalsProvider);
      ref.invalidate(homeProvider);
      ref
          .read(toastProvider.notifier)
          .show(
            decision == 'approved'
                ? 'Time exception approved.'
                : 'Time exception rejected.',
            tone: ToastTone.success,
          );
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  StatusTone _statusTone(String status) => switch (status.toLowerCase()) {
    'approved' => StatusTone.success,
    'rejected' => StatusTone.danger,
    _ => StatusTone.warning,
  };

  List<Map<String, dynamic>> _applyFilter(List<Map<String, dynamic>> rows) {
    final filtered = switch (_filter) {
      _TimeReviewFilter.all => rows,
      _TimeReviewFilter.pending =>
        rows
            .where((r) => '${r['status'] ?? ''}'.toLowerCase() == 'pending')
            .toList(),
      _TimeReviewFilter.early =>
        rows
            .where((r) => '${r['kind'] ?? ''}'.toLowerCase() == 'early')
            .toList(),
      _TimeReviewFilter.overtime =>
        rows
            .where((r) => '${r['kind'] ?? ''}'.toLowerCase() == 'overtime')
            .toList(),
    };
    return [...filtered]..sort((a, b) {
      final aPending = '${a['status'] ?? ''}'.toLowerCase() == 'pending';
      final bPending = '${b['status'] ?? ''}'.toLowerCase() == 'pending';
      if (aPending != bPending) return aPending ? -1 : 1;
      return 0;
    });
  }

  String _formatDate(Object? raw) {
    if (raw is! String || raw.isEmpty) return '—';
    final d = DateTime.tryParse(raw);
    return d != null ? DateFormat('EEE, d MMM yyyy').format(d) : raw;
  }

  String _formatClock(Object? raw) {
    if (raw is! String || raw.trim().isEmpty) return '—';
    final parts = raw.trim().split(':');
    if (parts.length < 2) return raw;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return raw;
    return DateFormat('h:mm a').format(DateTime(2026, 1, 1, hour, minute));
  }

  String _formatReviewedAt(Object? raw) {
    if (raw is! String || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    return dt != null ? DateFormat('d MMM yyyy, h:mm a').format(dt) : '';
  }

  String _deltaPillText(Map<String, dynamic> row) {
    final explicit = '${row['delta_label'] ?? ''}'.trim();
    if (explicit.isNotEmpty) return explicit;
    final kind = '${row['kind'] ?? ''}'.toLowerCase();
    final shiftStart = '${row['shift_start'] ?? '09:30'}';
    final shiftEnd = '${row['shift_end'] ?? '18:45'}';
    if (kind == 'overtime') {
      final ot = '${row['overtime'] ?? ''}'.trim();
      return ot.isNotEmpty
          ? '+$ot OT · after $shiftEnd'
          : 'Checkout after $shiftEnd';
    }
    final mins = row['early_minutes'] is int ? row['early_minutes'] as int : 0;
    final clockIn = '${row['clock_in'] ?? ''}';
    if (mins > 0 && clockIn.isNotEmpty) {
      return '${mins}m early · $clockIn vs $shiftStart';
    }
    return 'Before $shiftStart shift start';
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(webTimeReviewsProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Early & overtime',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/team'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(webTimeReviewsProvider.future),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(asyncData),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<Map<String, dynamic>> asyncData) {
    final data = asyncData.value;
    if (data != null) return _content(data);

    final err = asyncData.error;
    if (err is ApiNotFound) {
      return ListView(
        key: const ValueKey('not-yet-deployed'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpace.screen,
          AppSpace.x6,
          AppSpace.screen,
          AppSpace.scrollBottom,
        ),
        children: [
          AppCard(
            background: AppColors.infoBg,
            borderColor: AppColors.infoBorder,
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Text(
              'Early check-in and overtime review will appear here once the server update finishes deploying.',
              style: AppText.body.copyWith(color: AppColors.infoInk),
            ),
          ),
        ],
      );
    }
    if (err != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: err is ApiFailure ? err : const ApiUnknown(),
        onRetry: () => ref.invalidate(webTimeReviewsProvider),
      );
    }

    return ListView(
      key: const ValueKey('skeleton'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 92),
        SizedBox(height: AppSpace.x14),
        AppCard.skeleton(height: 190),
        SizedBox(height: AppSpace.x12),
        AppCard.skeleton(height: 190),
      ],
    );
  }

  Widget _content(Map<String, dynamic> data) {
    final summary = data['summary'] is Map<String, dynamic>
        ? data['summary'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final reviews = (data['reviews'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final canReview = data['can_review'] != false || reviews.isNotEmpty;

    final pendingCount = summary['pending'] is int
        ? summary['pending'] as int
        : reviews
              .where((r) => '${r['status'] ?? ''}'.toLowerCase() == 'pending')
              .length;
    final earlyCount = summary['early'] is int
        ? summary['early'] as int
        : reviews
              .where(
                (r) =>
                    '${r['status'] ?? ''}'.toLowerCase() == 'pending' &&
                    '${r['kind'] ?? ''}'.toLowerCase() == 'early',
              )
              .length;
    final overtimeCount = summary['overtime'] is int
        ? summary['overtime'] as int
        : reviews
              .where(
                (r) =>
                    '${r['status'] ?? ''}'.toLowerCase() == 'pending' &&
                    '${r['kind'] ?? ''}'.toLowerCase() == 'overtime',
              )
              .length;

    final visible = _applyFilter(reviews);

    return ListView(
      key: const ValueKey('data'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        if (_error != null) ...[
          AppCard(
            background: AppColors.dangerBg,
            borderColor: AppColors.dangerBorder,
            padding: const EdgeInsets.all(AppSpace.x12),
            child: Text(
              _error!,
              style: AppText.body.copyWith(color: AppColors.danger),
            ),
          ),
          const SizedBox(height: AppSpace.x14),
        ],
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Waiting',
                  value: '$pendingCount',
                  valueColor: AppColors.warningInk,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Early in',
                  value: '$earlyCount',
                  valueColor: AppColors.infoInk,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Overtime',
                  value: '$overtimeCount',
                  valueColor: AppColors.brandStrong,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x14),
        Wrap(
          spacing: AppSpace.x8,
          runSpacing: AppSpace.x8,
          children: [
            for (final filter in _TimeReviewFilter.values)
              AppFilterChip(
                label: switch (filter) {
                  _TimeReviewFilter.all =>
                    '${filter.label} · ${reviews.length}',
                  _TimeReviewFilter.pending =>
                    '${filter.label} · $pendingCount',
                  _TimeReviewFilter.early => '${filter.label} · $earlyCount',
                  _TimeReviewFilter.overtime =>
                    '${filter.label} · $overtimeCount',
                },
                selected: _filter == filter,
                onTap: () => setState(() => _filter = filter),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.x16),
        if (!canReview)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Text(
              'Early check-in and overtime reviews appear here for reporting managers and HR reviewers.',
              style: AppText.body,
            ),
          )
        else if (visible.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Column(
              children: [
                const EmptyStateIllustration(kind: EmptyStateKind.allCaughtUp),
                const SizedBox(height: AppSpace.x12),
                Text('Nothing to review', style: AppText.cardTitle),
                const SizedBox(height: AppSpace.x4),
                Text(
                  'New early check-ins and overtime items will appear here.',
                  textAlign: TextAlign.center,
                  style: AppText.meta,
                ),
              ],
            ),
          )
        else
          for (final row in visible) ...[
            _TimeReviewCard(
              row: row,
              busy: _busy,
              dateText: _formatDate(row['date']),
              clockInText: _formatClock(row['clock_in']),
              clockOutText: _formatClock(row['clock_out']),
              deltaText: _deltaPillText(row),
              reviewedAtText: _formatReviewedAt(row['reviewed_at']),
              statusTone: _statusTone('${row['status'] ?? 'pending'}'),
              onApprove: row['id'] is! int
                  ? null
                  : () => _decide(row['id'] as int, 'approved'),
              onReject: row['id'] is! int
                  ? null
                  : () => _decide(row['id'] as int, 'rejected'),
            ),
            const SizedBox(height: AppSpace.x12),
          ],
      ],
    );
  }
}

class _TimeReviewCard extends StatelessWidget {
  const _TimeReviewCard({
    required this.row,
    required this.busy,
    required this.dateText,
    required this.clockInText,
    required this.clockOutText,
    required this.deltaText,
    required this.reviewedAtText,
    required this.statusTone,
    required this.onApprove,
    required this.onReject,
  });

  final Map<String, dynamic> row;
  final bool busy;
  final String dateText;
  final String clockInText;
  final String clockOutText;
  final String deltaText;
  final String reviewedAtText;
  final StatusTone statusTone;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;

  @override
  Widget build(BuildContext context) {
    final name = '${row['employee_name'] ?? 'Employee'}';
    final kind = '${row['kind'] ?? 'early'}'.toLowerCase();
    final isOvertime = kind == 'overtime';
    final status = '${row['status'] ?? 'pending'}'.toLowerCase();
    final statusLabel = '${row['status_label'] ?? status}';
    final shiftStart = '${row['shift_start'] ?? '09:30'}';
    final shiftEnd = '${row['shift_end'] ?? '18:45'}';
    final overtimeText = '${row['overtime'] ?? ''}'.trim();
    final reviewer = '${row['reviewed_by'] ?? ''}'.trim();

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              AppAvatar.toned(name: name, size: 36),
              const SizedBox(width: AppSpace.x10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.cardTitle.copyWith(fontSize: 14.5),
                    ),
                    Text(dateText, style: AppText.meta),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              StatusChip(statusLabel, tone: statusTone),
            ],
          ),
          const SizedBox(height: AppSpace.x12),
          Wrap(
            spacing: AppSpace.x8,
            runSpacing: AppSpace.x6,
            children: [
              _BadgePill(
                icon: isOvertime
                    ? Icons.schedule_outlined
                    : Icons.north_outlined,
                label:
                    '${row['kind_label'] ?? (isOvertime ? 'Overtime' : 'Early check-in')}',
                tone: isOvertime ? StatusTone.brand : StatusTone.info,
              ),
              _BadgePill(
                icon: Icons.compare_arrows_outlined,
                label: deltaText,
                tone: StatusTone.neutral,
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpace.x12),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(AppRadii.iconTile),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _TimeCell(eyebrow: 'CHECK-IN', value: clockInText),
                ),
                Expanded(
                  child: _TimeCell(eyebrow: 'CHECK-OUT', value: clockOutText),
                ),
                Expanded(
                  child: isOvertime && overtimeText.isNotEmpty
                      ? _TimeCell(eyebrow: 'OVERTIME', value: overtimeText)
                      : _TimeCell(
                          eyebrow: 'SHIFT',
                          value: '$shiftStart–$shiftEnd',
                        ),
                ),
              ],
            ),
          ),
          if (status == 'pending') ...[
            const SizedBox(height: AppSpace.x14),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: 'Approve',
                    compact: true,
                    onPressed: busy ? null : onApprove,
                  ),
                ),
                const SizedBox(width: AppSpace.x10),
                Expanded(
                  child: AppButton(
                    label: 'Reject',
                    compact: true,
                    tone: AppButtonTone.outlinedDanger,
                    onPressed: busy ? null : onReject,
                  ),
                ),
              ],
            ),
          ] else if (reviewedAtText.isNotEmpty || reviewer.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x10),
            Text(
              [
                'Reviewed',
                if (reviewedAtText.isNotEmpty) reviewedAtText,
                if (reviewer.isNotEmpty) 'by $reviewer',
              ].join(' '),
              style: AppText.meta,
            ),
          ],
        ],
      ),
    );
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
    required this.icon,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (tone) {
      StatusTone.brand => (AppColors.brandTint, AppColors.brandTintInk),
      StatusTone.info => (AppColors.infoBg, AppColors.infoInk),
      _ => (AppColors.bg2, AppColors.ink2),
    };
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x10,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13.5, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: AppText.meta.copyWith(
                color: fg,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeCell extends StatelessWidget {
  const _TimeCell({required this.eyebrow, required this.value});

  final String eyebrow;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EyebrowLabel(eyebrow),
        const SizedBox(height: AppSpace.x4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppText.cardTitle.copyWith(fontSize: 13.5),
        ),
      ],
    );
  }
}
