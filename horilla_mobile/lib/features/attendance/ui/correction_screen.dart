import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../../home/data/home_api.dart';
import '../data/attendance_api.dart';
import '../data/attendance_models.dart';
import '../data/correction_models.dart';

/// Asking for a day's times to be corrected, or submitting a missed punch for a
/// day with no attendance record yet.
class CorrectionScreen extends ConsumerStatefulWidget {
  const CorrectionScreen({super.key, this.day});

  final AttendanceDay? day;

  @override
  ConsumerState<CorrectionScreen> createState() => _CorrectionScreenState();
}

class _CorrectionScreenState extends ConsumerState<CorrectionScreen> {
  final _reason = TextEditingController();

  bool get _isMissedPunch => widget.day == null;

  late DateTime _date = widget.day?.date ?? DateUtils.dateOnly(DateTime.now());
  late String _clockIn = _isMissedPunch
      ? '09:30'
      : _normalizeHHmm(widget.day!.clockIn);
  late String _clockOut = _isMissedPunch
      ? '18:30'
      : _normalizeHHmm(widget.day!.clockOut);

  Map<String, dynamic>? _original;
  bool _loading = true;
  String? _loadError;
  bool _busy = false;
  String? _error;
  String? _reasonError;

  @override
  void initState() {
    super.initState();
    if (_isMissedPunch) {
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  static String _normalizeHHmm(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final parts = raw.trim().split(':');
    if (parts.length >= 2) {
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
      }
    }
    return raw.trim();
  }

  static TimeOfDay? _parseTime(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length < 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return TimeOfDay(hour: h, minute: m);
  }

  static String _formatTime(TimeOfDay time) =>
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  /// The full row carries shift and work type, which the server's form
  /// requires even though a correction is not changing them.
  Future<void> _load() async {
    final targetDay = widget.day;
    if (targetDay == null) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final day = await ref.read(attendanceApiProvider).fetchDay(targetDay.id);
      if (mounted) setState(() => _original = day);
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _loadError = failure.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate() async {
    if (!_isMissedPunch) return;
    HapticFeedback.selectionClick();
    final today = DateUtils.dateOnly(DateTime.now());
    final first = today.subtract(const Duration(days: 90));
    final initial = _date.isAfter(today)
        ? today
        : (_date.isBefore(first) ? first : _date);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _date = DateUtils.dateOnly(picked);
      _error = null;
    });
  }

  Future<void> _pickTime({required bool isStart}) async {
    HapticFeedback.selectionClick();
    final current = _parseTime(isStart ? _clockIn : _clockOut);
    final initial =
        current ??
        (isStart ? const TimeOfDay(hour: 9, minute: 0) : TimeOfDay.now());
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _clockIn = _formatTime(picked);
      } else {
        _clockOut = _formatTime(picked);
      }
      _error = null;
    });
  }

  int? _idFrom(Object? value) => switch (value) {
    final int id => id,
    final Map map => map['id'] is int ? map['id'] as int : null,
    _ => null,
  };

  Future<void> _submit() async {
    final session = ref.read(sessionProvider);
    if (session == null) return;

    setState(() {
      _error = null;
      _reasonError = null;
    });

    final correction = AttendanceCorrection(
      attendanceId: widget.day?.id,
      employeeId: session.user.id,
      attendanceDate: _date,
      clockIn: _clockIn.trim(),
      clockOut: _clockOut.trim(),
      reason: _reason.text,
      shiftId: _idFrom(_original?['shift_id']),
      workTypeId: _idFrom(_original?['work_type_id']),
      minimumHour: _original?['minimum_hour'] is String
          ? _original!['minimum_hour'] as String
          : widget.day?.minimumHour,
    );

    if (correction.clockIn.isEmpty) {
      setState(() => _error = 'Choose the time you started.');
      return;
    }
    if (!correction.isValid) {
      setState(
        () => _reasonError = _isMissedPunch
            ? 'Say why you missed this punch.'
            : 'Say what needs correcting and why.',
      );
      return;
    }

    setState(() => _busy = true);
    try {
      final api = ref.read(attendanceApiProvider);
      if (_isMissedPunch) {
        await api.createMissedPunch(correction);
      } else {
        await api.requestCorrection(correction);
      }
      ref.invalidate(attendanceOverviewProvider);
      ref.invalidate(homeProvider);
      ref
          .read(toastProvider.notifier)
          .show(
            _isMissedPunch
                ? 'Attendance request submitted'
                : 'Correction requested',
            tone: ToastTone.success,
          );
      if (mounted) context.pop(true);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() {
        if (failure is ApiValidation) {
          _reasonError = failure.forField('request_description');
          _error = _reasonError == null ? failure.message : null;
        } else {
          _error = failure.message;
        }
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: _isMissedPunch ? 'Missed punch' : 'Request correction',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/time'),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.x18,
                AppSpace.screen,
                AppSpace.scrollBottom,
              ),
              children: [
                if (_loadError != null) ...[
                  AppCard(
                    background: AppColors.dangerBg,
                    borderColor: AppColors.dangerBorder,
                    padding: const EdgeInsets.all(AppSpace.x12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _loadError!,
                          style: AppText.body.copyWith(color: AppColors.danger),
                        ),
                        const SizedBox(height: AppSpace.x10),
                        AppButton(
                          label: 'Retry',
                          compact: true,
                          expand: false,
                          tone: AppButtonTone.quiet,
                          onPressed: _loading ? null : _load,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.x14),
                ],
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
                  onTap: _isMissedPunch && !_busy ? _pickDate : null,
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const EyebrowLabel('Day'),
                            const SizedBox(height: AppSpace.x6),
                            Text(
                              DateFormat('EEEE d MMMM yyyy').format(_date),
                              style: AppText.cardTitle.copyWith(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                      if (_isMissedPunch)
                        const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: AppColors.ink3,
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x14),
                Row(
                  children: [
                    Expanded(
                      child: _TimePickerCard(
                        label: 'Started',
                        value: _clockIn,
                        placeholder: '09:00',
                        onTap: _busy ? null : () => _pickTime(isStart: true),
                      ),
                    ),
                    const SizedBox(width: AppSpace.x10),
                    Expanded(
                      child: _TimePickerCard(
                        label: 'Finished',
                        value: _clockOut,
                        placeholder: 'Open',
                        onTap: _busy ? null : () => _pickTime(isStart: false),
                        onClear: !_busy && _clockOut.isNotEmpty
                            ? () {
                                HapticFeedback.selectionClick();
                                setState(() => _clockOut = '');
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x6),
                Text(
                  'Tap a time to adjust it in 24-hour format. Clear finish '
                  'time if the day is still open.',
                  style: AppText.meta,
                ),

                const SizedBox(height: AppSpace.x18),
                const EyebrowLabel('Reason'),
                const SizedBox(height: AppSpace.x10),
                AppCard(
                  borderColor: _reasonError == null
                      ? AppColors.line
                      : AppColors.danger,
                  child: TextField(
                    controller: _reason,
                    maxLines: 4,
                    style: AppText.body,
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: _isMissedPunch
                          ? 'Why did you miss this punch?'
                          : 'What is wrong with this day?',
                    ),
                  ),
                ),
                if (_reasonError != null) ...[
                  const SizedBox(height: AppSpace.x6),
                  Text(
                    _reasonError!,
                    style: AppText.meta.copyWith(color: AppColors.danger),
                  ),
                ],

                const SizedBox(height: AppSpace.x12),
                Text(
                  _isMissedPunch
                      ? 'Your manager reviews missed-punch requests. Attendance '
                            'is added once approved.'
                      : 'Your manager reviews corrections. The day is unchanged '
                            'until they approve it.',
                  style: AppText.meta,
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.screen),
              child: AppButton(
                label: _busy
                    ? 'Submitting…'
                    : (_isMissedPunch
                          ? 'Request attendance'
                          : 'Request correction'),
                onPressed: _busy || _loading || _loadError != null
                    ? null
                    : _submit,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimePickerCard extends StatelessWidget {
  const _TimePickerCard({
    required this.label,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.onClear,
  });

  final String label;
  final String value;
  final String placeholder;
  final VoidCallback? onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final display = value.isEmpty ? placeholder : value;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x14,
        vertical: AppSpace.x10,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: kMinHitTarget),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                button: onTap != null,
                label: '$label time, $display',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    EyebrowLabel(label),
                    const SizedBox(height: AppSpace.x4),
                    Text(
                      display,
                      style: AppText.mono.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: value.isEmpty
                            ? AppColors.ink4
                            : AppColors.brandStrong,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (onClear != null)
              Semantics(
                button: true,
                label: 'Clear $label time',
                excludeSemantics: true,
                child: Pressable(
                  onTap: onClear,
                  child: const SizedBox(
                    width: kMinHitTarget,
                    height: kMinHitTarget,
                    child: Icon(Icons.close, size: 16, color: AppColors.ink4),
                  ),
                ),
              )
            else
              const Icon(
                Icons.schedule_outlined,
                size: 18,
                color: AppColors.ink4,
              ),
          ],
        ),
      ),
    );
  }
}
