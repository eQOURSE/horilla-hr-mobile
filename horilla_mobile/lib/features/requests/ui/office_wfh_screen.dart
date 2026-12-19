/// Guided Office WFH request screen (date range, reason, history, and manager reviews).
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
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../../approvals/data/approvals_controller.dart';
import '../../home/data/home_api.dart';
import '../data/requests_api.dart';

final _officeWfhProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(requestsApiProvider).fetchOfficeWFH(),
);

class OfficeWfhScreen extends ConsumerStatefulWidget {
  const OfficeWfhScreen({super.key});

  @override
  ConsumerState<OfficeWfhScreen> createState() => _OfficeWfhScreenState();
}

class _OfficeWfhScreenState extends ConsumerState<OfficeWfhScreen> {
  final _reason = TextEditingController();
  DateTime? _start;
  DateTime? _end;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final minDate = isStart ? today : (_start ?? today);
    final initial = isStart
        ? (_start ?? today)
        : ((_end != null && !_end!.isBefore(minDate)) ? _end! : minDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: minDate,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _start = picked;
        if (_end == null || _end!.isBefore(picked)) {
          _end = picked;
        }
      } else {
        _end = picked;
      }
      _error = null;
    });
  }

  Future<void> _submit() async {
    final start = _start;
    final end = _end;
    final reason = _reason.text.trim();
    if (_busy || start == null || end == null || reason.isEmpty) return;

    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(requestsApiProvider)
          .requestOfficeWFH(start: start, end: end, reason: reason);
      if (!mounted) return;
      _reason.clear();
      setState(() {
        _start = null;
        _end = null;
      });
      ref.invalidate(_officeWfhProvider);
      ref.invalidate(requestInboxProvider);
      ref.invalidate(approvalsProvider);
      ref
          .read(toastProvider.notifier)
          .show('Work from home requested.', tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decide(int id, String decision) async {
    if (_busy) return;
    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(requestsApiProvider).reviewOfficeWFH(id, decision);
      if (!mounted) return;
      ref.invalidate(_officeWfhProvider);
      ref.invalidate(approvalsProvider);
      ref.invalidate(requestInboxProvider);
      ref.invalidate(homeProvider);
      ref
          .read(toastProvider.notifier)
          .show(
            decision == 'approve' ? 'Request approved.' : 'Request rejected.',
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

  String _formatDate(DateTime? d) =>
      d == null ? 'Choose date' : DateFormat('EEE, d MMM yyyy').format(d);

  String _rangeText(Map<String, dynamic> row) {
    final s = DateTime.tryParse('${row['requested_date']}');
    final e = DateTime.tryParse('${row['requested_till']}');
    final fmt = DateFormat('d MMM yyyy');
    if (s == null) return 'WFH Request';
    if (e == null ||
        (s.year == e.year && s.month == e.month && s.day == e.day)) {
      return fmt.format(s);
    }
    return '${fmt.format(s)} – ${fmt.format(e)}';
  }

  StatusTone _tone(String status) => switch (status.toLowerCase()) {
    'approved' => StatusTone.success,
    'rejected' || 'canceled' || 'cancelled' => StatusTone.danger,
    _ => StatusTone.warning,
  };

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(_officeWfhProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Work from home',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(_officeWfhProvider.future),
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
    if (err != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: err is ApiFailure ? err : const ApiUnknown(),
        onRetry: () => ref.invalidate(_officeWfhProvider),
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
        AppCard.skeleton(height: 220),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 110),
      ],
    );
  }

  Widget _content(Map<String, dynamic> data) {
    final canSubmit = data['can_submit'] != false;
    final canReview = data['can_review'] == true;
    final own = (data['requests'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final pending = (data['pending_reviews'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();

    final valid =
        !_busy &&
        _start != null &&
        _end != null &&
        !_end!.isBefore(_start!) &&
        _reason.text.trim().isNotEmpty;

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
        if (!canSubmit)
          AppCard(
            background: AppColors.infoBg,
            borderColor: AppColors.infoBorder,
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Text(
              'You are already on a Permanent WFH schedule, so separate WFH date requests are not needed.',
              style: AppText.body.copyWith(color: AppColors.infoInk),
            ),
          )
        else
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Request WFH dates',
                  style: AppText.cardTitle.copyWith(fontSize: 15.5),
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  'Submit temporary WFH days for manager/HR approval.',
                  style: AppText.meta,
                ),
                const SizedBox(height: AppSpace.x14),
                _DateTile(
                  eyebrow: 'FIRST DAY',
                  value: _formatDate(_start),
                  hasValue: _start != null,
                  onTap: _busy ? null : () => _pickDate(isStart: true),
                ),
                const SizedBox(height: AppSpace.x10),
                _DateTile(
                  eyebrow: 'LAST DAY',
                  value: _formatDate(_end),
                  hasValue: _end != null,
                  onTap: _busy ? null : () => _pickDate(isStart: false),
                ),
                const SizedBox(height: AppSpace.x10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x14,
                    vertical: AppSpace.x12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(AppRadii.field),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowLabel('Reason'),
                      const SizedBox(height: AppSpace.x6),
                      TextField(
                        controller: _reason,
                        enabled: !_busy,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: 250,
                        style: AppText.body.copyWith(color: AppColors.ink),
                        cursorColor: AppColors.brandStrong,
                        decoration: InputDecoration(
                          isDense: true,
                          counterText: '',
                          contentPadding: EdgeInsets.zero,
                          border: InputBorder.none,
                          hintText: 'Why do you need WFH for these dates?',
                          hintStyle: AppText.body.copyWith(
                            color: AppColors.ink4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x16),
                AppButton(
                  label: _busy ? 'Submitting…' : 'Submit request',
                  onPressed: valid ? _submit : null,
                ),
              ],
            ),
          ),
        if (canReview || pending.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x20),
          const EyebrowLabel('Waiting for your review'),
          const SizedBox(height: AppSpace.x10),
          if (pending.isEmpty)
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x16),
              child: Text(
                'No pending WFH requests right now.',
                style: AppText.meta,
              ),
            )
          else
            for (final row in pending) ...[
              AppCard(
                padding: const EdgeInsets.all(AppSpace.x16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${row['employee_name'] ?? 'Employee'}',
                            style: AppText.cardTitle.copyWith(fontSize: 15),
                          ),
                        ),
                        const StatusChip('Pending', tone: StatusTone.warning),
                      ],
                    ),
                    const SizedBox(height: AppSpace.x4),
                    Text(_rangeText(row), style: AppText.body),
                    if ('${row['description'] ?? ''}'.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x4),
                      Text('${row['description']}', style: AppText.meta),
                    ],
                    const SizedBox(height: AppSpace.x12),
                    Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: 'Approve',
                            compact: true,
                            onPressed: _busy || row['id'] is! int
                                ? null
                                : () => _decide(row['id'] as int, 'approve'),
                          ),
                        ),
                        const SizedBox(width: AppSpace.x8),
                        Expanded(
                          child: AppButton(
                            label: 'Reject',
                            compact: true,
                            tone: AppButtonTone.quiet,
                            onPressed: _busy || row['id'] is! int
                                ? null
                                : () => _decide(row['id'] as int, 'reject'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.x10),
            ],
        ],
        const SizedBox(height: AppSpace.x20),
        const EyebrowLabel('My WFH requests'),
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
                Text('No work from home requests yet.', style: AppText.body),
              ],
            ),
          )
        else
          for (final row in own) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _rangeText(row),
                          style: AppText.cardTitle.copyWith(fontSize: 14.5),
                        ),
                        if ('${row['description'] ?? ''}'
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(height: AppSpace.x4),
                          Text('${row['description']}', style: AppText.meta),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  StatusChip(
                    '${row['status'] ?? 'pending'}',
                    tone: _tone('${row['status'] ?? 'pending'}'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }
}

class _DateTile extends StatelessWidget {
  const _DateTile({
    required this.eyebrow,
    required this.value,
    required this.hasValue,
    required this.onTap,
  });

  final String eyebrow;
  final String value;
  final bool hasValue;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: '$eyebrow: $value',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x14,
            vertical: AppSpace.x12,
          ),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(AppRadii.field),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    EyebrowLabel(eyebrow),
                    const SizedBox(height: AppSpace.x4),
                    Text(
                      value,
                      style: AppText.cardTitle.copyWith(
                        fontSize: 15,
                        color: hasValue ? AppColors.ink : AppColors.ink4,
                        fontWeight: hasValue
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: AppColors.ink3,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
