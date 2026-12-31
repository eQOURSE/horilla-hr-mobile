/// Simplified eQOURSE Daily Work report, pending queue & team rating panel.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/performance_api.dart';
import '../data/performance_models.dart';
import 'report_cards_section.dart';

enum _DailySection { myDay, actions, team, cards }

class DailyWorkPanel extends ConsumerStatefulWidget {
  const DailyWorkPanel({super.key, required this.data});

  final DailyWorkOverview data;

  @override
  ConsumerState<DailyWorkPanel> createState() => _DailyWorkPanelState();
}

class _DailyWorkPanelState extends ConsumerState<DailyWorkPanel> {
  _DailySection _section = _DailySection.myDay;
  bool _busy = false;

  String _formatIsoDay(String iso) {
    final dt = DateTime.tryParse(iso);
    if (dt == null) return iso;
    return DateFormat('EEE, d MMM yyyy').format(dt);
  }

  Future<void> _pickDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final current = DateTime.tryParse(widget.data.day) ?? today;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isAfter(today) ? today : current,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    ref
        .read(performanceDayProvider.notifier)
        .setDay(DateFormat('yyyy-MM-dd').format(picked));
  }

  Future<void> _runAction(
    Future<void> Function() fn,
    String successMessage,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await fn();
      if (!mounted) return;
      ref.invalidate(performanceOverviewProvider);
      ref
          .read(toastProvider.notifier)
          .show(successMessage, tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openComposer() async {
    HapticFeedback.selectionClick();
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) => _AddDailyTaskSheet(data: widget.data),
    );
    if (saved == true && mounted) {
      ref.invalidate(performanceOverviewProvider);
      ref
          .read(toastProvider.notifier)
          .show('Daily report saved.', tone: ToastTone.success);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final actionCount =
        data.unfinished.length + data.toReview.length + data.blockers.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x14,
            vertical: AppSpace.x12,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const EyebrowLabel('Report date'),
                    const SizedBox(height: 2),
                    Text(
                      _formatIsoDay(data.day),
                      style: AppText.cardTitle.copyWith(fontSize: 15),
                    ),
                  ],
                ),
              ),
              AppButton(
                label: 'Change date',
                compact: true,
                expand: false,
                tone: AppButtonTone.quiet,
                onPressed: _pickDate,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x12),
        Wrap(
          spacing: AppSpace.x8,
          runSpacing: AppSpace.x8,
          children: [
            AppFilterChip(
              label: 'My report (${data.totalTasks})',
              selected: _section == _DailySection.myDay,
              onTap: () => setState(() => _section = _DailySection.myDay),
            ),
            AppFilterChip(
              label: 'Pending work ($actionCount)',
              selected: _section == _DailySection.actions,
              onTap: () => setState(() => _section = _DailySection.actions),
            ),
            if (data.canReviewTeam)
              AppFilterChip(
                label: 'Team (${data.teamReports.length})',
                selected: _section == _DailySection.team,
                onTap: () => setState(() => _section = _DailySection.team),
              ),
            AppFilterChip(
              label: 'Report cards',
              selected: _section == _DailySection.cards,
              onTap: () => setState(() => _section = _DailySection.cards),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.x14),
        if (_section == _DailySection.myDay) ...[
          _buildMyDay(data),
        ] else if (_section == _DailySection.actions) ...[
          _buildActions(data),
        ] else if (_section == _DailySection.team) ...[
          _buildTeam(data),
        ] else ...[
          const ReportCardsSection(),
        ],
      ],
    );
  }

  Widget _buildMyDay(DailyWorkOverview data) {
    final api = ref.read(performanceApiProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          onTap: _openComposer,
          background: AppColors.ink,
          borderColor: AppColors.ink,
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.onDarkTile,
                  borderRadius: BorderRadius.circular(AppRadii.avatar),
                ),
                child: const Icon(
                  Icons.edit_note_rounded,
                  color: AppColors.surface,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpace.x12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Log today’s work',
                      style: AppText.cardTitle.copyWith(
                        color: AppColors.surface,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Add task by segment, status & assignee',
                      style: AppText.meta.copyWith(color: AppColors.onDark2),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x12,
                  vertical: AppSpace.x8,
                ),
                decoration: BoxDecoration(
                  color: AppColors.brandStrong,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                ),
                child: Text(
                  '+ Add',
                  style: AppText.meta.copyWith(
                    color: AppColors.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (data.rating != null || data.managerRemarks.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x12),
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(child: EyebrowLabel('Manager review')),
                    if (data.rating != null)
                      StatusChip(
                        '${data.rating}/5',
                        tone: data.rating! >= 4
                            ? StatusTone.success
                            : StatusTone.warning,
                      ),
                  ],
                ),
                if (data.managerRemarks.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x8),
                  Text(data.managerRemarks, style: AppText.body),
                ],
                if (data.ratedByName != null) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text('Reviewed by ${data.ratedByName}', style: AppText.meta),
                ],
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpace.x14),
        const EyebrowLabel('Saved tasks'),
        const SizedBox(height: AppSpace.x8),
        if (data.tasks.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Column(
              children: [
                const EmptyStateIllustration(
                  kind: EmptyStateKind.emptyActivity,
                ),
                const SizedBox(height: AppSpace.x8),
                Text(
                  'No tasks logged for this date yet.',
                  style: AppText.body.copyWith(color: AppColors.ink2),
                ),
              ],
            ),
          )
        else
          for (final task in data.tasks) ...[
            _TaskCard(
              task: task,
              busy: _busy,
              onMarkComplete:
                  task.status != 'completed' && task.decision != 'resolved'
                  ? () => _runAction(
                      () => api.dailyWorkAction(
                        action: 'update',
                        taskId: task.id,
                        status: 'completed',
                      ),
                      'Task marked complete.',
                    )
                  : null,
            ),
            const SizedBox(height: AppSpace.x8),
          ],
        if (data.history.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          const EyebrowLabel('Recent reports'),
          const SizedBox(height: AppSpace.x8),
          for (final item in data.history) ...[
            AppCard(
              onTap: () {
                HapticFeedback.selectionClick();
                ref.read(performanceDayProvider.notifier).setDay(item.day);
              },
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x14,
                vertical: AppSpace.x12,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _formatIsoDay(item.day),
                          style: AppText.cardTitle.copyWith(fontSize: 14),
                        ),
                        Text(
                          '${item.taskCount} ${item.taskCount == 1 ? 'task' : 'tasks'}',
                          style: AppText.meta,
                        ),
                      ],
                    ),
                  ),
                  StatusChip(
                    item.rating != null ? '${item.rating}/5 rated' : 'Open',
                    tone: item.rating != null
                        ? StatusTone.success
                        : StatusTone.neutral,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x8),
          ],
        ],
      ],
    );
  }

  Widget _buildActions(DailyWorkOverview data) {
    final api = ref.read(performanceApiProvider);
    if (data.unfinished.isEmpty &&
        data.toReview.isEmpty &&
        data.blockers.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x20),
        child: Column(
          children: [
            const EmptyStateIllustration(kind: EmptyStateKind.emptyActivity),
            const SizedBox(height: AppSpace.x8),
            Text('No unfinished work or pending reviews.', style: AppText.body),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.toReview.isNotEmpty) ...[
          const EyebrowLabel('Tasks waiting for your review'),
          const SizedBox(height: AppSpace.x8),
          for (final task in data.toReview) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${task.employeeName} · ${task.segmentLabel}',
                    style: AppText.eyebrow,
                  ),
                  const SizedBox(height: AppSpace.x4),
                  Text(task.summary, style: AppText.cardTitle),
                  if (task.reason.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.x4),
                    Text(task.reason, style: AppText.meta),
                  ],
                  const SizedBox(height: AppSpace.x10),
                  Row(
                    children: [
                      Expanded(
                        child: AppButton(
                          label: 'Follow-up',
                          compact: true,
                          tone: AppButtonTone.quiet,
                          onPressed: _busy
                              ? null
                              : () => _runAction(
                                  () => api.dailyWorkAction(
                                    action: 'review',
                                    taskId: task.id,
                                    decision: 'rework',
                                    note: 'Needs follow-up',
                                  ),
                                  'Requested follow-up.',
                                ),
                        ),
                      ),
                      const SizedBox(width: AppSpace.x8),
                      Expanded(
                        child: AppButton(
                          label: 'Resolve',
                          compact: true,
                          onPressed: _busy
                              ? null
                              : () => _runAction(
                                  () => api.dailyWorkAction(
                                    action: 'review',
                                    taskId: task.id,
                                    decision: 'resolved',
                                  ),
                                  'Task resolved.',
                                ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x8),
          ],
          const SizedBox(height: AppSpace.x12),
        ],
        if (data.blockers.isNotEmpty) ...[
          const EyebrowLabel('Dependencies on you'),
          const SizedBox(height: AppSpace.x8),
          for (final task in data.blockers) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.employeeName, style: AppText.eyebrow),
                  const SizedBox(height: AppSpace.x4),
                  Text(task.summary, style: AppText.cardTitle),
                  if (task.blockerNote.isNotEmpty) ...[
                    const SizedBox(height: AppSpace.x4),
                    Text(task.blockerNote, style: AppText.meta),
                  ],
                  const SizedBox(height: AppSpace.x10),
                  AppButton(
                    label: 'Mark dependency cleared',
                    compact: true,
                    tone: AppButtonTone.quiet,
                    onPressed: _busy
                        ? null
                        : () => _runAction(
                            () => api.dailyWorkAction(
                              action: 'clear',
                              taskId: task.id,
                            ),
                            'Dependency cleared.',
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x8),
          ],
          const SizedBox(height: AppSpace.x12),
        ],
        if (data.unfinished.isNotEmpty) ...[
          const EyebrowLabel('My unfinished work'),
          const SizedBox(height: AppSpace.x8),
          for (final task in data.unfinished) ...[
            _TaskCard(
              task: task,
              busy: _busy,
              onMarkComplete: () => _runAction(
                () => api.dailyWorkAction(
                  action: 'update',
                  taskId: task.id,
                  status: 'completed',
                ),
                'Task marked complete.',
              ),
            ),
            const SizedBox(height: AppSpace.x8),
          ],
        ],
      ],
    );
  }

  Widget _buildTeam(DailyWorkOverview data) {
    if (data.teamReports.isEmpty) {
      return AppCard(
        padding: const EdgeInsets.all(AppSpace.x20),
        child: Text(
          'No team daily reports submitted for ${_formatIsoDay(data.day)}.',
          style: AppText.body,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final report in data.teamReports) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        report.employeeName,
                        style: AppText.cardTitle.copyWith(fontSize: 15),
                      ),
                    ),
                    StatusChip(
                      report.rating != null ? '${report.rating}/5' : 'Unrated',
                      tone: report.rating != null
                          ? StatusTone.success
                          : StatusTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${report.completedTasks}/${report.taskTotal} tasks complete',
                  style: AppText.meta,
                ),
                for (final t in report.tasks) ...[
                  const SizedBox(height: AppSpace.x6),
                  Text(
                    '• [${t.segmentLabel}] ${t.summary} (${t.effectiveStatus})'
                    '${t.blockedByName != null && !t.blockerCleared ? ' · Blocked by ${t.blockedByName}' : ''}',
                    style: AppText.body.copyWith(fontSize: 13),
                  ),
                ],
                if (report.canRate) ...[
                  const SizedBox(height: AppSpace.x10),
                  AppButton(
                    label: report.rating != null ? 'Update rating' : 'Rate day',
                    compact: true,
                    tone: AppButtonTone.quiet,
                    onPressed: _busy ? null : () => _openRateSheet(report),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x10),
        ],
      ],
    );
  }

  Future<void> _openRateSheet(DailyWorkTeamReport report) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) => _RateReportSheet(report: report),
    );
    if (saved == true && mounted) {
      ref.invalidate(performanceOverviewProvider);
      ref
          .read(toastProvider.notifier)
          .show('Manager rating saved.', tone: ToastTone.success);
    }
  }
}

class _TaskCard extends StatelessWidget {
  const _TaskCard({
    required this.task,
    required this.busy,
    this.onMarkComplete,
  });

  final DailyWorkTaskItem task;
  final bool busy;
  final VoidCallback? onMarkComplete;

  @override
  Widget build(BuildContext context) {
    final tone = switch (task.effectiveStatus.toLowerCase()) {
      'completed' => StatusTone.success,
      'needs follow-up' => StatusTone.danger,
      'awaiting review' => StatusTone.info,
      _ => StatusTone.warning,
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: EyebrowLabel(
                  task.day == null
                      ? task.segmentLabel
                      : '${task.segmentLabel} · ${task.day}',
                ),
              ),
              StatusChip(task.effectiveStatus, tone: tone),
            ],
          ),
          const SizedBox(height: AppSpace.x6),
          Text(task.summary, style: AppText.cardTitle.copyWith(fontSize: 14)),
          if (task.assignedByName.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text('Assigned by ${task.assignedByName}', style: AppText.meta),
          ],
          if (task.reason.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x4),
            Text(task.reason, style: AppText.meta),
          ],
          if (task.blockedByName != null && task.blockedByName!.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x8),
            StatusChip(
              task.blockerCleared
                  ? 'Dependency cleared (${task.blockedByName})'
                  : 'Blocked by ${task.blockedByName}',
              tone: task.blockerCleared
                  ? StatusTone.success
                  : StatusTone.warning,
            ),
            if (task.blockerNote.isNotEmpty) ...[
              const SizedBox(height: AppSpace.x4),
              Text(task.blockerNote, style: AppText.meta),
            ],
          ],
          if (onMarkComplete != null) ...[
            const SizedBox(height: AppSpace.x10),
            AppButton(
              label: busy ? 'Saving…' : 'Mark complete',
              compact: true,
              tone: AppButtonTone.quiet,
              onPressed: busy ? null : onMarkComplete,
            ),
          ],
        ],
      ),
    );
  }
}

class _AddDailyTaskSheet extends ConsumerStatefulWidget {
  const _AddDailyTaskSheet({required this.data});

  final DailyWorkOverview data;

  @override
  ConsumerState<_AddDailyTaskSheet> createState() => _AddDailyTaskSheetState();
}

class _AddDailyTaskSheetState extends ConsumerState<_AddDailyTaskSheet> {
  final _summary = TextEditingController();
  final _reason = TextEditingController();
  final _otherSegment = TextEditingController();
  final _blockerNote = TextEditingController();

  late String _segment = widget.data.segments.keys.first;
  String _status = 'completed';
  late int _assignedBy = widget.data.selfId;
  int? _blockedBy;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _summary.dispose();
    _reason.dispose();
    _otherSegment.dispose();
    _blockerNote.dispose();
    super.dispose();
  }

  Future<void> _pickBlocker(List<DailyWorkPerson> candidates) async {
    HapticFeedback.selectionClick();
    final picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x16,
              0,
              AppSpace.x16,
              AppSpace.x16,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.x8),
                child: Text(
                  'Blocked by (optional)',
                  style: AppText.appBarTitle.copyWith(fontSize: 18),
                ),
              ),
              ListTile(
                title: const Text('No dependency (clear)'),
                trailing: _blockedBy == null
                    ? const Icon(Icons.check, color: AppColors.brandStrong)
                    : null,
                onTap: () => Navigator.of(sheetCtx).pop(0),
              ),
              const Divider(height: 1, color: AppColors.line2),
              for (final p in candidates)
                ListTile(
                  leading: AppAvatar.toned(name: p.name, size: 32),
                  title: Text(p.name),
                  trailing: p.id == _blockedBy
                      ? const Icon(Icons.check, color: AppColors.brandStrong)
                      : null,
                  onTap: () => Navigator.of(sheetCtx).pop(p.id),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (picked == 0) {
        _blockedBy = null;
        _blockerNote.clear();
      } else {
        _blockedBy = picked;
      }
    });
  }

  Future<void> _submit() async {
    final summary = _summary.text.trim();
    if (summary.isEmpty) {
      setState(() => _error = 'Describe the task you worked on.');
      return;
    }
    if (_status != 'completed' && _reason.text.trim().isEmpty) {
      setState(() => _error = 'Enter a short reason why it is unfinished.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(performanceApiProvider)
          .submitDailyWork(
            day: widget.data.day,
            segment: _segment,
            otherSegment: _otherSegment.text,
            summary: summary,
            status: _status,
            reason: _reason.text,
            assignedBy: _assignedBy,
            blockedBy: _status == 'completed' ? null : _blockedBy,
            blockerNote: (_status == 'completed' || _blockedBy == null)
                ? null
                : _blockerNote.text,
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final assignedPerson = widget.data.people
        .where((p) => p.id == _assignedBy)
        .firstOrNull;
    final blockerCandidates = widget.data.people
        .where((p) => p.id != widget.data.selfId)
        .toList(growable: false);
    final blockedPerson = blockerCandidates
        .where((p) => p.id == _blockedBy)
        .firstOrNull;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpace.x20,
            0,
            AppSpace.x20,
            AppSpace.x20 + bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Log daily task',
                style: AppText.appBarTitle.copyWith(fontSize: 18),
              ),
              const SizedBox(height: AppSpace.x12),
              if (_error != null) ...[
                AppCard(
                  background: AppColors.dangerBg,
                  borderColor: AppColors.dangerBorder,
                  padding: const EdgeInsets.all(AppSpace.x10),
                  child: Text(
                    _error!,
                    style: AppText.body.copyWith(color: AppColors.danger),
                  ),
                ),
                const SizedBox(height: AppSpace.x10),
              ],
              const EyebrowLabel('Segment'),
              const SizedBox(height: AppSpace.x6),
              Wrap(
                spacing: AppSpace.x6,
                runSpacing: AppSpace.x6,
                children: [
                  for (final entry in widget.data.segments.entries)
                    AppFilterChip(
                      label: entry.value,
                      selected: _segment == entry.key,
                      onTap: () => setState(() => _segment = entry.key),
                    ),
                ],
              ),
              if (_segment == 'other') ...[
                const SizedBox(height: AppSpace.x10),
                AppInsetField(
                  label: 'Segment name',
                  controller: _otherSegment,
                  hintText: 'Name the other segment',
                ),
              ],
              const SizedBox(height: AppSpace.x12),
              AppInsetField(
                label: 'Task pointers',
                controller: _summary,
                hintText: 'What did you work on?',
              ),
              const SizedBox(height: AppSpace.x12),
              const EyebrowLabel('Status'),
              const SizedBox(height: AppSpace.x6),
              Wrap(
                spacing: AppSpace.x6,
                runSpacing: AppSpace.x6,
                children: [
                  for (final entry in widget.data.statuses.entries)
                    AppFilterChip(
                      label: entry.value,
                      selected: _status == entry.key,
                      onTap: () => setState(() {
                        _status = entry.key;
                        if (entry.key == 'completed') {
                          _blockedBy = null;
                          _blockerNote.clear();
                        }
                      }),
                    ),
                ],
              ),
              if (_status != 'completed') ...[
                const SizedBox(height: AppSpace.x10),
                AppInsetField(
                  label: 'Reason',
                  controller: _reason,
                  hintText: 'Why is this unfinished?',
                ),
                if (blockerCandidates.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x10),
                  Pressable(
                    onTap: _saving
                        ? null
                        : () => _pickBlocker(blockerCandidates),
                    child: Container(
                      padding: const EdgeInsets.all(AppSpace.x14),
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
                                const EyebrowLabel('Blocked by (optional)'),
                                const SizedBox(height: 2),
                                Text(
                                  blockedPerson?.name ?? 'No dependency',
                                  style: AppText.cardTitle.copyWith(
                                    fontSize: 15,
                                    color: blockedPerson != null
                                        ? AppColors.ink
                                        : AppColors.ink3,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.expand_more, color: AppColors.ink3),
                        ],
                      ),
                    ),
                  ),
                  if (blockedPerson != null) ...[
                    const SizedBox(height: AppSpace.x6),
                    Text(
                      'Sends this dependency to ${blockedPerson.name}’s Pending work queue.',
                      style: AppText.meta.copyWith(color: AppColors.warningInk),
                    ),
                    const SizedBox(height: AppSpace.x10),
                    AppInsetField(
                      label: 'What do you need from them?',
                      controller: _blockerNote,
                      hintText: 'Optional note for ${blockedPerson.name}',
                    ),
                  ],
                ],
              ],
              if (widget.data.people.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x12),
                Pressable(
                  onTap: () async {
                    final picked = await showModalBottomSheet<int>(
                      context: context,
                      backgroundColor: AppColors.surface,
                      showDragHandle: true,
                      builder: (sheetCtx) => SafeArea(
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(AppSpace.x16),
                          children: [
                            for (final p in widget.data.people)
                              ListTile(
                                title: Text(p.name),
                                trailing: p.id == _assignedBy
                                    ? const Icon(
                                        Icons.check,
                                        color: AppColors.brandStrong,
                                      )
                                    : null,
                                onTap: () => Navigator.of(sheetCtx).pop(p.id),
                              ),
                          ],
                        ),
                      ),
                    );
                    if (picked != null && mounted) {
                      setState(() => _assignedBy = picked);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(AppSpace.x14),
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
                              const EyebrowLabel('Assigned by'),
                              const SizedBox(height: 2),
                              Text(
                                assignedPerson?.name ?? 'Yourself',
                                style: AppText.cardTitle.copyWith(fontSize: 15),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.expand_more, color: AppColors.ink3),
                      ],
                    ),
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.x16),
              AppButton(
                label: _saving ? 'Saving…' : 'Save daily task',
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RateReportSheet extends ConsumerStatefulWidget {
  const _RateReportSheet({required this.report});

  final DailyWorkTeamReport report;

  @override
  ConsumerState<_RateReportSheet> createState() => _RateReportSheetState();
}

class _RateReportSheetState extends ConsumerState<_RateReportSheet> {
  late int _rating = widget.report.rating ?? 4;
  late final TextEditingController _remarks = TextEditingController(
    text: widget.report.managerRemarks,
  );
  bool _saving = false;

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _saving = true);
    try {
      await ref
          .read(performanceApiProvider)
          .dailyWorkAction(
            action: 'rate',
            reportId: widget.report.id,
            rating: _rating,
            managerRemarks: _remarks.text.trim(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpace.x20,
          0,
          AppSpace.x20,
          AppSpace.x20 + bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Rate ${widget.report.employeeName}',
              style: AppText.appBarTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpace.x12),
            Wrap(
              spacing: AppSpace.x8,
              children: [
                for (var score = 1; score <= 5; score++)
                  AppFilterChip(
                    label: '$score/5',
                    selected: _rating == score,
                    onTap: () => setState(() => _rating = score),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.x12),
            AppInsetField(
              label: 'Manager remarks',
              controller: _remarks,
              hintText: 'Optional coaching feedback',
            ),
            const SizedBox(height: AppSpace.x16),
            AppButton(
              label: _saving ? 'Saving…' : 'Save rating',
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}
