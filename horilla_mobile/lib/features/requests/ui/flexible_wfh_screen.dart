import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/requests_api.dart';

final _flexibleRequests = FutureProvider.family<Map<String, dynamic>, bool>(
  (ref, shortBreak) =>
      ref.watch(requestsApiProvider).fetchFlexibleWFH(shortBreak: shortBreak),
);

class FlexibleWFHScreen extends ConsumerStatefulWidget {
  const FlexibleWFHScreen({super.key, this.shortBreak = false});

  final bool shortBreak;

  @override
  ConsumerState<FlexibleWFHScreen> createState() => _FlexibleWFHScreenState();
}

class _FlexibleWFHScreenState extends ConsumerState<FlexibleWFHScreen> {
  final _reasonController = TextEditingController();
  DateTime? _start;
  DateTime? _end;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reasonController.addListener(_onReasonChanged);
  }

  @override
  void dispose() {
    _reasonController
      ..removeListener(_onReasonChanged)
      ..dispose();
    super.dispose();
  }

  void _onReasonChanged() {
    if (mounted) setState(() {});
  }

  String _format(DateTime? value) => value == null
      ? 'Choose date and time'
      : DateFormat('d MMM, h:mm a').format(value);

  Future<void> _pick({required bool start}) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final rawInitial = (start ? _start : _end ?? _start) ?? now;
    final initial = rawInitial.isBefore(today) ? today : rawInitial;
    final day = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: now.add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final clock = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (clock == null || !mounted) return;
    final stamp = DateTime(
      day.year,
      day.month,
      day.day,
      clock.hour,
      clock.minute,
    );
    setState(() {
      if (start) {
        _start = stamp;
        if (_end != null && !_end!.isAfter(stamp)) {
          _end = null;
        }
      } else {
        _end = stamp;
      }
      _error = null;
    });
  }

  Future<void> _save(
    Future<void> Function() action, {
    required String successMessage,
    bool resetForm = false,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (!mounted) return;
      if (resetForm) {
        _reasonController.clear();
        setState(() {
          _start = null;
          _end = null;
        });
      }
      ref.invalidate(_flexibleRequests(widget.shortBreak));
      ref.invalidate(requestInboxProvider);
      ref
          .read(toastProvider.notifier)
          .show(successMessage, tone: ToastTone.success);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
      ref
          .read(toastProvider.notifier)
          .show(failure.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Map<String, dynamic>> _rows(Object? value) => value is List
      ? value.whereType<Map<String, dynamic>>().toList()
      : const [];

  String _window(Map<String, dynamic> row) {
    final start = DateTime.tryParse(
      row['starts_at']?.toString() ?? '',
    )?.toLocal();
    final end = DateTime.tryParse(row['ends_at']?.toString() ?? '')?.toLocal();
    return '${_format(start)} – ${_format(end)}';
  }

  StatusTone _statusTone(String status) => switch (status.toLowerCase()) {
    'approved' => StatusTone.success,
    'rejected' => StatusTone.danger,
    'cancelled' || 'canceled' => StatusTone.neutral,
    _ => StatusTone.warning,
  };

  Widget _content(Map<String, dynamic> data) {
    final api = ref.read(requestsApiProvider);
    final canRequest = widget.shortBreak || data['can_request'] == true;
    final canReview = data['can_review'] == true;
    final start = _start;
    final end = _end;
    final reason = _reasonController.text.trim();
    final own = _rows(data['requests']);
    final pending = _rows(data['pending_reviews']);

    final canSubmit =
        !_busy &&
        start != null &&
        end != null &&
        end.isAfter(start) &&
        (!widget.shortBreak || reason.isNotEmpty);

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
        if (!canRequest && !canReview)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Column(
              children: [
                const EmptyStateIllustration(
                  kind: EmptyStateKind.emptyRequests,
                ),
                const SizedBox(height: AppSpace.x12),
                Text(
                  'Flexible hours are available to permanent WFH employees.',
                  textAlign: TextAlign.center,
                  style: AppText.body,
                ),
              ],
            ),
          ),
        if (canRequest) ...[
          Text(
            widget.shortBreak
                ? 'Request a break outside lunch. Check out when you leave and check in when you return.'
                : 'Choose the start and end times. For an overnight session, choose the next date for the end.',
            style: AppText.meta,
          ),
          const SizedBox(height: AppSpace.x12),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _PickerRow(
                  label: 'Start',
                  value: _format(start),
                  placeholder: start == null,
                  onTap: _busy ? null : () => _pick(start: true),
                ),
                const Divider(height: 1, color: AppColors.line2),
                _PickerRow(
                  label: 'End',
                  value: _format(end),
                  placeholder: end == null,
                  onTap: _busy ? null : () => _pick(start: false),
                ),
              ],
            ),
          ),
          if (widget.shortBreak) ...[
            const SizedBox(height: AppSpace.x12),
            AppInsetField(
              label: 'Reason',
              controller: _reasonController,
              hintText: 'Errand, appointment, quick call…',
            ),
          ],
          const SizedBox(height: AppSpace.x16),
          AppButton(
            label: _busy
                ? 'Submitting…'
                : widget.shortBreak
                ? 'Request short break'
                : 'Request flexible hours',
            onPressed: canSubmit
                ? () => _save(
                    () => api.requestFlexibleWFH(
                      start,
                      end,
                      breakReason: widget.shortBreak ? reason : null,
                    ),
                    successMessage: widget.shortBreak
                        ? 'Short break requested'
                        : 'Flexible hours requested',
                    resetForm: true,
                  )
                : null,
          ),
          const SizedBox(height: AppSpace.x20),
          const EyebrowLabel('My requests'),
          const SizedBox(height: AppSpace.x10),
          if (own.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x20),
              child: Column(
                children: [
                  const EmptyStateIllustration(
                    kind: EmptyStateKind.emptyRequests,
                  ),
                  const SizedBox(height: AppSpace.x10),
                  Text('No requests yet.', style: AppText.body),
                ],
              ),
            )
          else
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < own.length; i++) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.line2),
                    _OwnRequestRow(
                      window: _window(own[i]),
                      status: '${own[i]['status'] ?? 'pending'}',
                      reason: widget.shortBreak
                          ? own[i]['reason']?.toString()
                          : null,
                      tone: _statusTone('${own[i]['status'] ?? ''}'),
                    ),
                  ],
                ],
              ),
            ),
        ],
        if (canReview) ...[
          const SizedBox(height: AppSpace.x20),
          const EyebrowLabel('Pending requests'),
          const SizedBox(height: AppSpace.x10),
          if (pending.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x20),
              child: Column(
                children: [
                  const EmptyStateIllustration(
                    kind: EmptyStateKind.allCaughtUp,
                  ),
                  const SizedBox(height: AppSpace.x10),
                  Text('No pending requests.', style: AppText.body),
                ],
              ),
            )
          else
            for (final row in pending)
              if (row['id'] is int) ...[
                _PendingReviewCard(
                  row: row,
                  window: _window(row),
                  showReason: widget.shortBreak,
                  busy: _busy,
                  onReject: () => _save(
                    () => api.reviewFlexibleWFH(
                      row['id'] as int,
                      'reject',
                      shortBreak: widget.shortBreak,
                    ),
                    successMessage: 'Request rejected',
                  ),
                  onApprove: () => _save(
                    () => api.reviewFlexibleWFH(
                      row['id'] as int,
                      'approve',
                      shortBreak: widget.shortBreak,
                    ),
                    successMessage: 'Request approved',
                  ),
                ),
                const SizedBox(height: AppSpace.x12),
              ],
        ],
      ],
    );
  }

  Widget _body(AsyncValue<Map<String, dynamic>> asyncData) {
    final data = asyncData.value;
    if (data != null) return _content(data);

    final error = asyncData.error;
    if (error != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(_flexibleRequests(widget.shortBreak)),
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
        AppCard.skeleton(height: 120),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 52),
        SizedBox(height: AppSpace.x20),
        AppCard.skeleton(height: 120),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final requests = ref.watch(_flexibleRequests(widget.shortBreak));
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: widget.shortBreak
                ? 'Short Break Requests'
                : 'Flexible WFH hours',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(_flexibleRequests(widget.shortBreak).future),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(requests),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerRow extends StatelessWidget {
  const _PickerRow({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool placeholder;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$label: $value',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x16,
              vertical: AppSpace.x12,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      EyebrowLabel(label),
                      const SizedBox(height: AppSpace.x4),
                      Text(
                        value,
                        style: AppText.cardTitle.copyWith(
                          fontSize: 14,
                          color: placeholder
                              ? AppColors.ink3
                              : AppColors.brandStrong,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 18,
                  color: AppColors.ink4,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnRequestRow extends StatelessWidget {
  const _OwnRequestRow({
    required this.window,
    required this.status,
    required this.tone,
    this.reason,
  });

  final String window;
  final String status;
  final StatusTone tone;
  final String? reason;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x16,
        vertical: AppSpace.x12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(window, style: AppText.cardTitle.copyWith(fontSize: 14)),
                if (reason != null && reason!.trim().isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text(reason!, style: AppText.meta),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.x8),
          StatusChip(status, tone: tone),
        ],
      ),
    );
  }
}

class _PendingReviewCard extends StatelessWidget {
  const _PendingReviewCard({
    required this.row,
    required this.window,
    required this.showReason,
    required this.busy,
    required this.onReject,
    required this.onApprove,
  });

  final Map<String, dynamic> row;
  final String window;
  final bool showReason;
  final bool busy;
  final VoidCallback onReject;
  final VoidCallback onApprove;

  @override
  Widget build(BuildContext context) {
    final name = '${row['employee_name'] ?? 'Employee'}';
    final reason = '${row['reason'] ?? ''}'.trim();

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
                      style: AppText.cardTitle.copyWith(fontSize: 14),
                    ),
                    Text(window, style: AppText.meta),
                  ],
                ),
              ),
            ],
          ),
          if (showReason && reason.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.x10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.tile),
              ),
              child: Text(reason, style: AppText.body),
            ),
          ],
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
        ],
      ),
    );
  }
}
