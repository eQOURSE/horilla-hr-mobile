/// Guided Work on a Day Off screen (date, half/full portion, time window,
/// +1 Casual Leave policy banner, manager review cards, and history).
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

final dayOffWorkProvider = FutureProvider.autoDispose<Map<String, dynamic>>(
  (ref) => ref.watch(requestsApiProvider).fetchDayOffWork(),
);

class DayOffWorkScreen extends ConsumerStatefulWidget {
  const DayOffWorkScreen({super.key});

  @override
  ConsumerState<DayOffWorkScreen> createState() => _DayOffWorkScreenState();
}

class _DayOffWorkScreenState extends ConsumerState<DayOffWorkScreen> {
  final _reason = TextEditingController();
  late DateTime _day;
  String _portion = 'half';
  TimeOfDay _startsAt = const TimeOfDay(hour: 9, minute: 30);
  TimeOfDay _endsAt = const TimeOfDay(hour: 13, minute: 30);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _day = _nextSunday();
    _reason.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static DateTime _nextSunday() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final daysUntilSunday = (DateTime.sunday - today.weekday) % 7;
    return today.add(Duration(days: daysUntilSunday));
  }

  void _selectPortion(String portion) {
    if (_busy || _portion == portion) return;
    HapticFeedback.selectionClick();
    setState(() {
      _portion = portion;
      _startsAt = const TimeOfDay(hour: 9, minute: 30);
      _endsAt = portion == 'full'
          ? const TimeOfDay(hour: 18, minute: 30)
          : const TimeOfDay(hour: 13, minute: 30);
      _error = null;
    });
  }

  Future<void> _pickDay() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day.isBefore(today) ? today : _day,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = picked;
      _error = null;
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final picked = await showTimePicker(
      context: context,
      initialTime: isStart ? _startsAt : _endsAt,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startsAt = picked;
      } else {
        _endsAt = picked;
      }
      _error = null;
    });
  }

  int get _windowMinutes {
    final startMin = _startsAt.hour * 60 + _startsAt.minute;
    final endMin = _endsAt.hour * 60 + _endsAt.minute;
    return endMin - startMin;
  }

  String _hm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  String _displayTime(TimeOfDay t) {
    final dt = DateTime(2026, 1, 1, t.hour, t.minute);
    return DateFormat('h:mm a').format(dt);
  }

  String _durationLabel(int mins) {
    if (mins <= 0) return 'End time must be after start time';
    final hours = mins ~/ 60;
    final rem = mins % 60;
    return rem == 0 ? '${hours}h planned' : '${hours}h ${rem}m planned';
  }

  Future<void> _submit() async {
    final reason = _reason.text.trim();
    if (_busy || _windowMinutes <= 0 || reason.isEmpty) return;

    HapticFeedback.selectionClick();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(requestsApiProvider)
          .requestDayOffWork(
            day: _day,
            portion: _portion,
            startsAt: _hm(_startsAt),
            endsAt: _hm(_endsAt),
            reason: reason,
          );
      if (!mounted) return;
      _reason.clear();
      ref.invalidate(dayOffWorkProvider);
      ref.invalidate(requestInboxProvider);
      ref.invalidate(approvalsProvider);
      ref.invalidate(homeProvider);
      ref
          .read(toastProvider.notifier)
          .show('Day-off work requested.', tone: ToastTone.success);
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
      await ref.read(requestsApiProvider).reviewDayOffWork(id, decision);
      if (!mounted) return;
      ref.invalidate(dayOffWorkProvider);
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

  StatusTone _tone(String status) => switch (status.toLowerCase()) {
    'approved' => StatusTone.success,
    'rejected' || 'canceled' || 'cancelled' => StatusTone.danger,
    _ => StatusTone.warning,
  };

  String _formatRowMeta(Map<String, dynamic> row) {
    final day = DateTime.tryParse('${row['day']}');
    final dateText = day != null
        ? DateFormat('EEE, d MMM yyyy').format(day)
        : '${row['day'] ?? ''}';
    final portion = '${row['portion_label'] ?? ''}'.trim().isNotEmpty
        ? '${row['portion_label']}'
        : (row['portion'] == 'full' ? 'Full day' : 'Half day');
    final start = '${row['starts_at'] ?? ''}';
    final end = '${row['ends_at'] ?? ''}';
    final window = (start.length >= 5 && end.length >= 5)
        ? '${start.substring(0, 5)}–${end.substring(0, 5)}'
        : '';
    return [dateText, portion, if (window.isNotEmpty) window].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(dayOffWorkProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Work on a day off',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(dayOffWorkProvider.future),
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
          _PolicyBanner(),
          const SizedBox(height: AppSpace.x14),
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Text(
              'Day-off work requests will be available here as soon as the server update finishes deploying.',
              style: AppText.body,
            ),
          ),
        ],
      );
    }
    if (err != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: err is ApiFailure ? err : const ApiUnknown(),
        onRetry: () => ref.invalidate(dayOffWorkProvider),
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
        AppCard.skeleton(height: 88),
        SizedBox(height: AppSpace.x14),
        AppCard.skeleton(height: 260),
      ],
    );
  }

  Widget _content(Map<String, dynamic> data) {
    final canReview = data['can_review'] == true;
    final own = (data['requests'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final pending = (data['pending_reviews'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final mins = _windowMinutes;
    final valid = !_busy && mins > 0 && _reason.text.trim().isNotEmpty;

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
        _PolicyBanner(),
        const SizedBox(height: AppSpace.x14),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Plan your day-off shift',
                style: AppText.cardTitle.copyWith(fontSize: 15.5),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                'Applies to Sundays, holidays, or your scheduled week-off.',
                style: AppText.meta,
              ),
              const SizedBox(height: AppSpace.x14),
              _PickerTile(
                eyebrow: 'WORK DAY',
                value: DateFormat('EEE, d MMM yyyy').format(_day),
                icon: Icons.calendar_today_outlined,
                onTap: _busy ? null : _pickDay,
              ),
              const SizedBox(height: AppSpace.x12),
              const EyebrowLabel('PORTION'),
              const SizedBox(height: AppSpace.x6),
              Row(
                children: [
                  Expanded(
                    child: _PortionChip(
                      label: 'Half day',
                      sublabel: '09:30–13:30',
                      selected: _portion == 'half',
                      onTap: () => _selectPortion('half'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  Expanded(
                    child: _PortionChip(
                      label: 'Full day',
                      sublabel: '09:30–18:30',
                      selected: _portion == 'full',
                      onTap: () => _selectPortion('full'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x12),
              Row(
                children: [
                  Expanded(
                    child: _PickerTile(
                      eyebrow: 'STARTS AT',
                      value: _displayTime(_startsAt),
                      icon: Icons.schedule_outlined,
                      onTap: _busy ? null : () => _pickTime(isStart: true),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  Expanded(
                    child: _PickerTile(
                      eyebrow: 'ENDS AT',
                      value: _displayTime(_endsAt),
                      icon: Icons.schedule_outlined,
                      onTap: _busy ? null : () => _pickTime(isStart: false),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x8),
              Row(
                children: [
                  Icon(
                    mins > 0 ? Icons.timelapse_outlined : Icons.error_outline,
                    size: 15,
                    color: mins > 0 ? AppColors.ink3 : AppColors.danger,
                  ),
                  const SizedBox(width: AppSpace.x6),
                  Text(
                    _durationLabel(mins),
                    style: AppText.meta.copyWith(
                      color: mins > 0 ? AppColors.ink3 : AppColors.danger,
                      fontWeight: mins > 0 ? FontWeight.w500 : FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x12),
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
                    const EyebrowLabel('REASON'),
                    const SizedBox(height: AppSpace.x6),
                    TextField(
                      controller: _reason,
                      enabled: !_busy,
                      minLines: 2,
                      maxLines: 4,
                      maxLength: 500,
                      style: AppText.body.copyWith(color: AppColors.ink),
                      cursorColor: AppColors.brandStrong,
                      decoration: InputDecoration(
                        isDense: true,
                        counterText: '',
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        hintText: 'What work will you complete on this day?',
                        hintStyle: AppText.body.copyWith(color: AppColors.ink4),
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
                'No pending day-off work requests right now.',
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
                    Text(_formatRowMeta(row), style: AppText.body),
                    if ('${row['reason'] ?? ''}'.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x4),
                      Text('${row['reason']}', style: AppText.meta),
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
                Text('No day-off work requests yet.', style: AppText.body),
              ],
            ),
          )
        else
          for (final row in own) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          _formatRowMeta(row),
                          style: AppText.cardTitle.copyWith(fontSize: 14.5),
                        ),
                      ),
                      const SizedBox(width: AppSpace.x8),
                      StatusChip(
                        '${row['status_label'] ?? row['status'] ?? 'Pending'}',
                        tone: _tone('${row['status'] ?? 'pending'}'),
                      ),
                    ],
                  ),
                  if (row['leave_credited_at'] != null) ...[
                    const SizedBox(height: AppSpace.x8),
                    const StatusChip(
                      '+1 Casual Leave credited',
                      tone: StatusTone.success,
                    ),
                  ],
                  if ('${row['reason'] ?? ''}'.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpace.x6),
                    Text('${row['reason']}', style: AppText.meta),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }
}

class _PolicyBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return AppCard(
      background: AppColors.infoBg,
      borderColor: AppColors.infoBorder,
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.event_available_outlined,
              size: 18,
              color: AppColors.infoInk,
            ),
          ),
          const SizedBox(width: AppSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '+1 Casual Leave on completion',
                  style: AppText.cardTitle.copyWith(
                    fontSize: 14,
                    color: AppColors.infoInk,
                  ),
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  'Request before working a Sunday or holiday. Completing your approved hours automatically credits +1 Casual Leave.',
                  style: AppText.meta.copyWith(color: AppColors.infoInk),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.eyebrow,
    required this.value,
    required this.icon,
    required this.onTap,
  });

  final String eyebrow;
  final String value;
  final IconData icon;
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
                        fontSize: 14.5,
                        color: AppColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(icon, size: 18, color: AppColors.ink3),
            ],
          ),
        ),
      ),
    );
  }
}

class _PortionChip extends StatelessWidget {
  const _PortionChip({
    required this.label,
    required this.sublabel,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String sublabel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $sublabel',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x12,
            vertical: AppSpace.x10,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.bg,
            borderRadius: BorderRadius.circular(AppRadii.field),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppText.cardTitle.copyWith(
                  fontSize: 14,
                  color: selected ? AppColors.surface : AppColors.ink,
                ),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                sublabel,
                style: AppText.meta.copyWith(
                  fontSize: 11.5,
                  color: selected
                      ? AppColors.surface.withValues(alpha: 0.78)
                      : AppColors.ink3,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
