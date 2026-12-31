/// Work Project Detail screen: summary KPIs, tasks, chat updates, and team.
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
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/projects_api.dart';
import '../data/projects_models.dart';
import 'projects_screen.dart';

enum _DetailTab { updates, tasks, team }

class ProjectDetailScreen extends ConsumerStatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId});

  final int projectId;

  @override
  ConsumerState<ProjectDetailScreen> createState() =>
      _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends ConsumerState<ProjectDetailScreen> {
  _DetailTab _tab = _DetailTab.updates;
  final _noteCtrl = TextEditingController();
  bool _posting = false;
  int? _togglingTaskId;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendUpdate(WorkProjectDetail detail) async {
    final note = _noteCtrl.text.trim();
    if (note.isEmpty || _posting) return;
    HapticFeedback.lightImpact();
    setState(() => _posting = true);
    try {
      await ref.read(projectsApiProvider).postUpdate(detail.project.id, note);
      if (!mounted) return;
      _noteCtrl.clear();
      ref.invalidate(workProjectDetailProvider(widget.projectId));
      ref
          .read(toastProvider.notifier)
          .show('Update sent to project team.', tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  Future<void> _toggleTask(
    WorkProjectDetail detail,
    WorkProjectTask task,
  ) async {
    if (_togglingTaskId != null) return;
    HapticFeedback.selectionClick();
    final nextStatus = task.isCompleted ? 'in_progress' : 'completed';
    setState(() => _togglingTaskId = task.id);
    try {
      await ref
          .read(projectsApiProvider)
          .toggleTaskStatus(
            detail.project.id,
            taskId: task.id,
            status: nextStatus,
          );
      if (!mounted) return;
      ref.invalidate(workProjectDetailProvider(widget.projectId));
      ref
          .read(toastProvider.notifier)
          .show(
            nextStatus == 'completed'
                ? 'Task marked completed.'
                : 'Task reopened.',
            tone: ToastTone.success,
          );
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _togglingTaskId = null);
    }
  }

  Future<void> _openEditSheet(WorkProjectDetail detail) async {
    HapticFeedback.selectionClick();
    final updated = await showModalBottomSheet<WorkProjectDetail>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) => ProjectEditorSheet(
        statuses: detail.statuses,
        people: detail.colleagues,
        existing: detail.project,
      ),
    );
    if (updated == null || !mounted) return;
    ref.invalidate(workProjectDetailProvider(widget.projectId));
    ref.invalidate(workProjectsOverviewProvider);
    ref
        .read(toastProvider.notifier)
        .show('Project settings updated.', tone: ToastTone.success);
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(workProjectDetailProvider(widget.projectId));
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final detail = detailAsync.value;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: detail?.project.title ?? 'Project',
            subtitle: detail?.project.statusLabel.toUpperCase(),
            onBack: () => Navigator.of(context).maybePop(),
            trailing: detail != null && detail.canManage
                ? Pressable(
                    onTap: () => _openEditSheet(detail),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        shape: BoxShape.circle,
                        boxShadow: AppShadows.card,
                      ),
                      child: const Icon(
                        Icons.tune_rounded,
                        size: 20,
                        color: AppColors.ink,
                      ),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(
                workProjectDetailProvider(widget.projectId).future,
              ),
              child: _body(detailAsync, reduceMotion),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<WorkProjectDetail?> detailAsync, bool reduceMotion) {
    if (detailAsync.isLoading && !detailAsync.hasValue) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: const [
          AppCard.skeleton(height: 170),
          SizedBox(height: AppSpace.x12),
          AppCard.skeleton(height: 140),
        ],
      );
    }
    if (detailAsync.hasError && !detailAsync.hasValue) {
      final err = detailAsync.error;
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          ErrorStateCard(
            failure: err is ApiFailure ? err : const ApiUnknown(),
            onRetry: () =>
                ref.invalidate(workProjectDetailProvider(widget.projectId)),
          ),
        ],
      );
    }

    final data = detailAsync.value;
    if (data == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: const [
          _EmptySectionCard(
            kind: EmptyStateKind.noMatches,
            title: 'Project unavailable',
            subtitle:
                'This project could not be found or you are no longer on its team.',
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _ProjectDetailHero(detail: data, reduceMotion: reduceMotion),
        const SizedBox(height: AppSpace.x14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              AppFilterChip(
                label: 'Project updates (${data.updates.length})',
                selected: _tab == _DetailTab.updates,
                onTap: () => setState(() => _tab = _DetailTab.updates),
              ),
              const SizedBox(width: AppSpace.x8),
              AppFilterChip(
                label: 'Tasks (${data.tasks.length})',
                selected: _tab == _DetailTab.tasks,
                onTap: () => setState(() => _tab = _DetailTab.tasks),
              ),
              const SizedBox(width: AppSpace.x8),
              AppFilterChip(
                label: 'Team (${data.people.length})',
                selected: _tab == _DetailTab.team,
                onTap: () => setState(() => _tab = _DetailTab.team),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x14),
        AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: switch (_tab) {
            _DetailTab.updates => _UpdatesSection(
              key: const ValueKey('updates'),
              detail: data,
              noteCtrl: _noteCtrl,
              posting: _posting,
              onSend: () => _sendUpdate(data),
            ),
            _DetailTab.tasks => _TasksSection(
              key: const ValueKey('tasks'),
              tasks: data.tasks,
              togglingTaskId: _togglingTaskId,
              onToggle: (t) => _toggleTask(data, t),
            ),
            _DetailTab.team => _TeamSection(
              key: const ValueKey('team'),
              detail: data,
              onEdit: data.canManage ? () => _openEditSheet(data) : null,
            ),
          },
        ),
      ],
    );
  }
}

class _ProjectDetailHero extends StatelessWidget {
  const _ProjectDetailHero({required this.detail, required this.reduceMotion});

  final WorkProjectDetail detail;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final p = detail.project;
    return Container(
      padding: const EdgeInsets.all(AppSpace.x18),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadii.hero),
        boxShadow: AppShadows.hero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StatusChip(p.statusLabel, tone: projectStatusTone(p.status)),
              const Spacer(),
              Text(
                p.endDate != null
                    ? 'Target ${formatProjectDate(p.endDate)}'
                    : 'Start ${formatProjectDate(p.startDate)}',
                style: AppText.mono.copyWith(
                  fontSize: 11,
                  color: AppColors.onDark2,
                ),
              ),
            ],
          ),
          if (p.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpace.x12),
            Text(
              p.description.trim(),
              style: AppText.body.copyWith(color: AppColors.surface),
            ),
          ],
          const SizedBox(height: AppSpace.x14),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: detail.taskProgress / 100.0),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
              builder: (context, value, _) {
                return LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  backgroundColor: AppColors.onDarkTile,
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AppColors.successDot,
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppSpace.x14),
          Row(
            children: [
              Expanded(
                child: _HeroStat(
                  label: 'Completed',
                  value: '${detail.taskComplete}/${detail.taskTotal}',
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Expanded(
                child: _HeroStat(
                  label: 'Progress',
                  value: '${detail.taskProgress}%',
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Expanded(
                child: _HeroStat(
                  label: 'Overdue',
                  value: '${detail.taskOverdue}',
                  highlight: detail.taskOverdue > 0,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpace.x10),
      decoration: BoxDecoration(
        color: AppColors.onDarkTile,
        borderRadius: BorderRadius.circular(AppRadii.field),
        border: Border.all(color: AppColors.onDarkLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.eyebrow.copyWith(
              color: AppColors.onDark2,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: AppSpace.x4),
          Text(
            value,
            style: AppText.statValue.copyWith(
              fontSize: 20,
              color: highlight ? AppColors.toastAction : AppColors.surface,
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdatesSection extends StatelessWidget {
  const _UpdatesSection({
    super.key,
    required this.detail,
    required this.noteCtrl,
    required this.posting,
    required this.onSend,
  });

  final WorkProjectDetail detail;
  final TextEditingController noteCtrl;
  final bool posting;
  final VoidCallback onSend;

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('d MMM, h:mm a').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail.canPost) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EyebrowLabel('Write an update'),
                const SizedBox(height: AppSpace.x8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x12,
                    vertical: AppSpace.x10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.bg,
                    borderRadius: BorderRadius.circular(AppRadii.field),
                  ),
                  child: TextField(
                    controller: noteCtrl,
                    minLines: 2,
                    maxLines: 4,
                    style: AppText.body,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: 'What changed on this project?',
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.x10),
                AppButton(
                  label: posting ? 'Sending...' : 'Send update',
                  compact: true,
                  icon: Icons.send_rounded,
                  onPressed: posting ? null : onSend,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x12),
        ],
        if (detail.updates.isEmpty)
          const _EmptySectionCard(
            kind: EmptyStateKind.emptyActivity,
            title: 'No updates yet',
            subtitle:
                'Share progress notes here so everyone on the project stays aligned.',
          )
        else
          for (final item in detail.updates) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppAvatar.toned(name: item.authorName, size: 36),
                  const SizedBox(width: AppSpace.x12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.authorName,
                                style: AppText.cardTitle.copyWith(fontSize: 14),
                              ),
                            ),
                            if (item.createdAt != null)
                              Text(
                                _formatDateTime(item.createdAt),
                                style: AppText.meta.copyWith(fontSize: 11),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.x6),
                        Text(item.note, style: AppText.body),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x8),
          ],
      ],
    );
  }
}

class _TasksSection extends StatelessWidget {
  const _TasksSection({
    super.key,
    required this.tasks,
    required this.togglingTaskId,
    required this.onToggle,
  });

  final List<WorkProjectTask> tasks;
  final int? togglingTaskId;
  final ValueChanged<WorkProjectTask> onToggle;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const _EmptySectionCard(
        kind: EmptyStateKind.allCaughtUp,
        title: 'No tasks yet',
        subtitle: 'Tasks added to this project will appear here.',
      );
    }

    return Column(
      children: [
        for (final task in tasks) ...[
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x14),
            onTap: togglingTaskId == null ? () => onToggle(task) : null,
            child: Row(
              children: [
                Icon(
                  task.isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: task.isCompleted ? AppColors.success : AppColors.ink3,
                ),
                const SizedBox(width: AppSpace.x12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: AppText.cardTitle.copyWith(
                          fontSize: 14.5,
                          decoration: task.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (task.endDate != null) ...[
                        const SizedBox(height: AppSpace.x4),
                        Text(
                          'Due ${formatProjectDate(task.endDate)}',
                          style: AppText.meta.copyWith(
                            color: task.overdue
                                ? AppColors.danger
                                : AppColors.ink3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpace.x8),
                StatusChip(
                  task.statusLabel,
                  tone: task.isCompleted
                      ? StatusTone.success
                      : task.overdue
                      ? StatusTone.danger
                      : projectStatusTone(task.status),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.x8),
        ],
      ],
    );
  }
}

class _TeamSection extends StatelessWidget {
  const _TeamSection({super.key, required this.detail, this.onEdit});

  final WorkProjectDetail detail;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final managerIds = detail.project.managers.map((m) => m.id).toSet();
    final people = detail.people;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (onEdit != null) ...[
          AppButton(
            label: 'Edit project and team',
            tone: AppButtonTone.quiet,
            compact: true,
            icon: Icons.group_add_outlined,
            onPressed: onEdit,
          ),
          const SizedBox(height: AppSpace.x10),
        ],
        if (people.isEmpty)
          const _EmptySectionCard(
            kind: EmptyStateKind.emptyRequests,
            title: 'No team members assigned',
            subtitle:
                'Add colleagues in project settings so they can view updates.',
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < people.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.line2),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpace.x16,
                      vertical: AppSpace.x12,
                    ),
                    child: Row(
                      children: [
                        AppAvatar.toned(name: people[i].name, size: 36),
                        const SizedBox(width: AppSpace.x12),
                        Expanded(
                          child: Text(people[i].name, style: AppText.body),
                        ),
                        if (managerIds.contains(people[i].id))
                          const StatusChip('Manager', tone: StatusTone.brand),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({
    required this.kind,
    required this.title,
    required this.subtitle,
  });

  final EmptyStateKind kind;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          EmptyStateIllustration(kind: kind),
          const SizedBox(height: AppSpace.x10),
          Text(title, style: AppText.cardTitle, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.x4),
          Text(subtitle, style: AppText.meta, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
