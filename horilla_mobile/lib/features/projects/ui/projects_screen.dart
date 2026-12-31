/// Work Projects hub screen (Update #11).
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
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/projects_api.dart';
import '../data/projects_models.dart';

StatusTone projectStatusTone(String status) {
  return switch (status) {
    'completed' => StatusTone.success,
    'in_progress' => StatusTone.info,
    'on_hold' || 'expired' || 'cancelled' => StatusTone.warning,
    _ => StatusTone.neutral,
  };
}

String formatProjectDate(String? iso) {
  if (iso == null || iso.trim().isEmpty) return '—';
  final parsed = DateTime.tryParse(iso);
  if (parsed == null) return iso;
  return DateFormat('d MMM yyyy').format(parsed);
}

class ProjectsScreen extends ConsumerStatefulWidget {
  const ProjectsScreen({super.key});

  @override
  ConsumerState<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends ConsumerState<ProjectsScreen> {
  final _searchCtrl = TextEditingController();
  String _statusFilter = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openCreateSheet(WorkProjectsOverview overview) async {
    HapticFeedback.selectionClick();
    final created = await showModalBottomSheet<WorkProjectDetail>(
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
        statuses: overview.statuses,
        people: overview.people,
      ),
    );
    if (created == null || !mounted) return;
    ref.invalidate(workProjectsOverviewProvider);
    ref
        .read(toastProvider.notifier)
        .show('Project created.', tone: ToastTone.success);
    await context.push('/me/projects/${created.project.id}');
    if (mounted) ref.invalidate(workProjectsOverviewProvider);
  }

  @override
  Widget build(BuildContext context) {
    final overviewAsync = ref.watch(workProjectsOverviewProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final data = overviewAsync.value;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Projects',
            subtitle: data == null
                ? null
                : '${data.portfolio.total} IN WORKSPACE',
            onBack: () => Navigator.of(context).maybePop(),
            trailing: data == null
                ? null
                : Pressable(
                    onTap: () => _openCreateSheet(data),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: kMinHitTarget,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.x14,
                        vertical: AppSpace.x10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.brandStrong,
                        borderRadius: BorderRadius.circular(AppRadii.button),
                        boxShadow: AppShadows.brandButton,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.add_rounded,
                            size: 18,
                            color: AppColors.surface,
                          ),
                          const SizedBox(width: AppSpace.x4),
                          Text(
                            'New',
                            style: AppText.meta.copyWith(
                              color: AppColors.surface,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(workProjectsOverviewProvider.future),
              child: _body(overviewAsync, reduceMotion),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    AsyncValue<WorkProjectsOverview?> overviewAsync,
    bool reduceMotion,
  ) {
    if (overviewAsync.isLoading && !overviewAsync.hasValue) {
      return const _ProjectsSkeleton();
    }
    if (overviewAsync.hasError && !overviewAsync.hasValue) {
      final err = overviewAsync.error;
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          ErrorStateCard(
            failure: err is ApiFailure ? err : const ApiUnknown(),
            onRetry: () => ref.invalidate(workProjectsOverviewProvider),
          ),
        ],
      );
    }

    final data = overviewAsync.value;
    if (data == null) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: const [
          AppCard(
            background: AppColors.infoBg,
            borderColor: AppColors.infoBorder,
            shadow: false,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.folder_copy_outlined, color: AppColors.infoInk),
                SizedBox(width: AppSpace.x12),
                Expanded(
                  child: Text(
                    'Work Projects will appear here once the server update finishes deploying.',
                    style: AppText.body,
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final query = _searchCtrl.text.trim().toLowerCase();
    final filtered = data.projects
        .where((p) {
          if (_statusFilter.isNotEmpty && p.status != _statusFilter) {
            return false;
          }
          if (query.isNotEmpty &&
              !p.title.toLowerCase().contains(query) &&
              !p.description.toLowerCase().contains(query)) {
            return false;
          }
          return true;
        })
        .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _PortfolioHeroCard(
          portfolio: data.portfolio,
          reduceMotion: reduceMotion,
        ),
        const SizedBox(height: AppSpace.x14),
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppInsetField(
                label: 'Search projects',
                controller: _searchCtrl,
                hintText: 'Project name or keyword',
              ),
              const SizedBox(height: AppSpace.x10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    AppFilterChip(
                      label: 'All',
                      selected: _statusFilter.isEmpty,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _statusFilter = '');
                      },
                    ),
                    for (final opt in data.statuses) ...[
                      const SizedBox(width: AppSpace.x8),
                      AppFilterChip(
                        label: opt.label,
                        selected: _statusFilter == opt.value,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _statusFilter = opt.value);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (data.nextTasks.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          const SectionHeader(title: 'Upcoming deadlines'),
          const SizedBox(height: AppSpace.x10),
          SizedBox(
            height: 112,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: data.nextTasks.length,
              separatorBuilder: (_, _) => const SizedBox(width: AppSpace.x10),
              itemBuilder: (context, index) {
                final task = data.nextTasks[index];
                return SizedBox(
                  width: 224,
                  child: AppCard(
                    padding: const EdgeInsets.all(AppSpace.x12),
                    onTap: task.projectId == null
                        ? null
                        : () => context.push('/me/projects/${task.projectId}'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                task.projectTitle.isEmpty
                                    ? 'Project task'
                                    : task.projectTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.eyebrow.copyWith(
                                  color: AppColors.brandStrong,
                                ),
                              ),
                            ),
                            StatusChip(
                              task.endDate == null
                                  ? 'Open'
                                  : formatProjectDate(task.endDate),
                              tone: task.overdue
                                  ? StatusTone.danger
                                  : StatusTone.neutral,
                            ),
                          ],
                        ),
                        Text(
                          task.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.cardTitle.copyWith(fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
        const SizedBox(height: AppSpace.x16),
        SectionHeader(
          title: 'Workspace projects',
          actionLabel: filtered.length == data.projects.length
              ? null
              : 'Show all',
          onAction: filtered.length == data.projects.length
              ? null
              : () {
                  _searchCtrl.clear();
                  setState(() => _statusFilter = '');
                },
        ),
        const SizedBox(height: AppSpace.x10),
        if (filtered.isEmpty)
          AppCard(
            child: Column(
              children: [
                EmptyStateIllustration(
                  kind: data.projects.isEmpty
                      ? EmptyStateKind.emptyRequests
                      : EmptyStateKind.noMatches,
                ),
                const SizedBox(height: AppSpace.x10),
                Text(
                  data.projects.isEmpty
                      ? 'No projects yet'
                      : 'No matching projects',
                  style: AppText.cardTitle,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  data.projects.isEmpty
                      ? 'Create a project or ask its owner to add you to the project team.'
                      : 'Try clearing the search text or switching status filters.',
                  style: AppText.meta,
                  textAlign: TextAlign.center,
                ),
                if (data.projects.isEmpty) ...[
                  const SizedBox(height: AppSpace.x12),
                  AppButton(
                    label: 'Create project',
                    compact: true,
                    icon: Icons.add_rounded,
                    onPressed: () => _openCreateSheet(data),
                  ),
                ],
              ],
            ),
          )
        else
          for (final project in filtered) ...[
            _ProjectTileCard(
              project: project,
              reduceMotion: reduceMotion,
              onTap: () async {
                HapticFeedback.selectionClick();
                await context.push('/me/projects/${project.id}');
                if (mounted) ref.invalidate(workProjectsOverviewProvider);
              },
            ),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }
}

class _PortfolioHeroCard extends StatelessWidget {
  const _PortfolioHeroCard({
    required this.portfolio,
    required this.reduceMotion,
  });

  final WorkProjectPortfolio portfolio;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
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
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpace.x10,
                  vertical: AppSpace.x4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.onDarkTile,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  border: Border.all(color: AppColors.onDarkLine),
                ),
                child: Text(
                  'WORKSPACE OVERVIEW',
                  style: AppText.eyebrow.copyWith(color: AppColors.onDark2),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x12),
          Text(
            'Plan work, track deadlines, and share progress.',
            style: AppText.cardTitle.copyWith(
              color: AppColors.surface,
              fontSize: 17,
            ),
          ),
          const SizedBox(height: AppSpace.x14),
          Row(
            children: [
              Expanded(
                child: _DarkStatCell(
                  label: 'Total',
                  value: '${portfolio.total}',
                  color: AppColors.surface,
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Expanded(
                child: _DarkStatCell(
                  label: 'In Progress',
                  value: '${portfolio.active}',
                  color: AppColors.successDot,
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Expanded(
                child: _DarkStatCell(
                  label: 'Overdue',
                  value: '${portfolio.overdue}',
                  color: portfolio.overdue > 0
                      ? AppColors.toastAction
                      : AppColors.onDark2,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DarkStatCell extends StatelessWidget {
  const _DarkStatCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x10,
        vertical: AppSpace.x10,
      ),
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.eyebrow.copyWith(
              color: AppColors.onDark2,
              fontSize: 9.5,
            ),
          ),
          const SizedBox(height: AppSpace.x4),
          Text(
            value,
            style: AppText.statValue.copyWith(color: color, fontSize: 22),
          ),
        ],
      ),
    );
  }
}

class _ProjectTileCard extends StatelessWidget {
  const _ProjectTileCard({
    required this.project,
    required this.reduceMotion,
    required this.onTap,
  });

  final WorkProjectItem project;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final members = project.uniqueMembers;
    final visibleMembers = members.take(4).toList(growable: false);
    final overflowCount = members.length - visibleMembers.length;

    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(project.title, style: AppText.cardTitle),
                    if (project.description.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpace.x4),
                      Text(
                        project.description.trim(),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.meta,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              StatusChip(
                project.statusLabel,
                tone: projectStatusTone(project.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x12),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: project.progress / 100.0),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return LinearProgressIndicator(
                        value: value,
                        minHeight: 7,
                        backgroundColor: AppColors.bg2,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          project.status == 'completed'
                              ? AppColors.success
                              : AppColors.brandStrong,
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Text(
                project.taskTotal > 0
                    ? '${project.taskComplete}/${project.taskTotal} · ${project.progress}%'
                    : '${project.progress}%',
                style: AppText.mono.copyWith(
                  fontSize: 11.5,
                  color: AppColors.ink2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x12),
          Row(
            children: [
              if (visibleMembers.isNotEmpty) ...[
                _AvatarStack(
                  members: visibleMembers,
                  extraCount: overflowCount,
                ),
                const SizedBox(width: AppSpace.x10),
              ] else
                Text('No team assigned', style: AppText.meta),
              const Spacer(),
              Icon(
                Icons.calendar_today_outlined,
                size: 13,
                color: AppColors.ink3,
              ),
              const SizedBox(width: AppSpace.x4),
              Text(
                project.endDate != null
                    ? 'Target ${formatProjectDate(project.endDate)}'
                    : 'Start ${formatProjectDate(project.startDate)}',
                style: AppText.meta,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AvatarStack extends StatelessWidget {
  const _AvatarStack({required this.members, required this.extraCount});

  final List<WorkProjectMember> members;
  final int extraCount;

  @override
  Widget build(BuildContext context) {
    final totalItems = members.length + (extraCount > 0 ? 1 : 0);
    return SizedBox(
      height: 28,
      width: totalItems * 20.0 + 10,
      child: Stack(
        children: [
          for (var i = 0; i < members.length; i++)
            Positioned(
              left: i * 19.0,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.surface, width: 1.5),
                ),
                child: AppAvatar.toned(name: members[i].name, size: 26),
              ),
            ),
          if (extraCount > 0)
            Positioned(
              left: members.length * 19.0,
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.bg2,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.surface, width: 1.5),
                ),
                child: Text(
                  '+$extraCount',
                  style: AppText.mono.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink2,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class ProjectEditorSheet extends ConsumerStatefulWidget {
  const ProjectEditorSheet({
    super.key,
    required this.statuses,
    required this.people,
    this.existing,
  });

  final List<WorkProjectOption> statuses;
  final List<WorkProjectMember> people;
  final WorkProjectItem? existing;

  @override
  ConsumerState<ProjectEditorSheet> createState() => _ProjectEditorSheetState();
}

class _ProjectEditorSheetState extends ConsumerState<ProjectEditorSheet> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _memberSearchCtrl = TextEditingController();
  late String _status;
  late DateTime _startDate;
  DateTime? _endDate;
  late Set<int> _selectedIds;
  bool _saving = false;
  String? _errorText;

  static const _fallbackStatuses = [
    WorkProjectOption(value: 'new', label: 'New'),
    WorkProjectOption(value: 'in_progress', label: 'In Progress'),
    WorkProjectOption(value: 'on_hold', label: 'On Hold'),
    WorkProjectOption(value: 'completed', label: 'Completed'),
  ];

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _titleCtrl.text = existing?.title ?? '';
    _descCtrl.text = existing?.description ?? '';
    _status = existing?.status ?? 'in_progress';
    _startDate = DateTime.tryParse(existing?.startDate ?? '') ?? DateTime.now();
    _endDate = existing?.endDate == null
        ? null
        : DateTime.tryParse(existing!.endDate!);
    _selectedIds = existing == null
        ? <int>{}
        : existing.teamMembers.map((m) => m.id).toSet();
    _memberSearchCtrl.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _memberSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _errorText = 'Enter a project name.');
      return;
    }
    if (desc.isEmpty) {
      setState(() => _errorText = 'Add a short project description.');
      return;
    }
    if (_saving) return;
    setState(() {
      _saving = true;
      _errorText = null;
    });

    final startIso = DateFormat('yyyy-MM-dd').format(_startDate);
    final endIso = _endDate == null
        ? null
        : DateFormat('yyyy-MM-dd').format(_endDate!);
    try {
      final api = ref.read(projectsApiProvider);
      final result = widget.existing == null
          ? await api.createProject(
              title: title,
              description: desc,
              status: _status,
              startDate: startIso,
              endDate: endIso,
              teamMemberIds: _selectedIds.toList(),
            )
          : await api.manageProject(
              widget.existing!.id,
              title: title,
              description: desc,
              status: _status,
              startDate: startIso,
              endDate: endIso,
              teamMemberIds: _selectedIds.toList(),
            );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _errorText = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final statuses = widget.statuses.isNotEmpty
        ? widget.statuses
        : _fallbackStatuses;
    final memberQuery = _memberSearchCtrl.text.trim().toLowerCase();
    final filteredPeople = widget.people
        .where((p) {
          if (memberQuery.isEmpty) return true;
          return p.name.toLowerCase().contains(memberQuery);
        })
        .toList(growable: false);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        0,
        AppSpace.screen,
        MediaQuery.viewInsetsOf(context).bottom + AppSpace.x20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.existing == null
                  ? 'Create project'
                  : 'Edit project & team',
              style: AppText.appBarTitle.copyWith(fontSize: 20),
            ),
            const SizedBox(height: AppSpace.x4),
            Text(
              'Select the status, timeline, and colleagues who should have access.',
              style: AppText.meta,
            ),
            if (_errorText != null) ...[
              const SizedBox(height: AppSpace.x12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpace.x12),
                decoration: BoxDecoration(
                  color: AppColors.dangerBg,
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  border: Border.all(color: AppColors.dangerBorder),
                ),
                child: Text(
                  _errorText!,
                  style: AppText.meta.copyWith(color: AppColors.danger),
                ),
              ),
            ],
            const SizedBox(height: AppSpace.x14),
            AppInsetField(
              label: 'Project title',
              controller: _titleCtrl,
              hintText: 'e.g. Mobile v2 Launch',
            ),
            const SizedBox(height: AppSpace.x10),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x16,
                vertical: AppSpace.x12,
              ),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.field + 2),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const EyebrowLabel('Description'),
                  const SizedBox(height: AppSpace.x6),
                  TextField(
                    controller: _descCtrl,
                    minLines: 2,
                    maxLines: 4,
                    style: AppText.body,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      hintText: 'Goals, milestones, and deliverables...',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.x14),
            const EyebrowLabel('Status'),
            const SizedBox(height: AppSpace.x8),
            Wrap(
              spacing: AppSpace.x8,
              runSpacing: AppSpace.x8,
              children: [
                for (final opt in statuses)
                  AppFilterChip(
                    label: opt.label,
                    selected: _status == opt.value,
                    onTap: () => setState(() => _status = opt.value),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.x14),
            Row(
              children: [
                Expanded(
                  child: _DatePillButton(
                    label: 'Start date',
                    value: DateFormat('d MMM yyyy').format(_startDate),
                    onTap: () => _pickDate(isStart: true),
                  ),
                ),
                const SizedBox(width: AppSpace.x10),
                Expanded(
                  child: _DatePillButton(
                    label: 'Target date',
                    value: _endDate == null
                        ? 'Optional'
                        : DateFormat('d MMM yyyy').format(_endDate!),
                    onTap: () => _pickDate(isStart: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x14),
            Row(
              children: [
                const EyebrowLabel('Project team'),
                const Spacer(),
                Text(
                  '${_selectedIds.length} selected',
                  style: AppText.mono.copyWith(
                    fontSize: 11,
                    color: AppColors.brandStrong,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x8),
            AppInsetField(
              label: 'Filter colleagues',
              controller: _memberSearchCtrl,
              hintText: 'Type a name...',
            ),
            const SizedBox(height: AppSpace.x8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: Material(
                color: AppColors.bg,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  side: const BorderSide(color: AppColors.cardBorder),
                ),
                child: filteredPeople.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(AppSpace.x12),
                        child: Text(
                          'No matching employees.',
                          style: AppText.meta,
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        itemCount: filteredPeople.length,
                        separatorBuilder: (_, _) =>
                            const Divider(height: 1, color: AppColors.line2),
                        itemBuilder: (context, index) {
                          final person = filteredPeople[index];
                          final picked = _selectedIds.contains(person.id);
                          return CheckboxListTile(
                            value: picked,
                            dense: true,
                            activeColor: AppColors.brandStrong,
                            secondary: AppAvatar.toned(
                              name: person.name,
                              size: 30,
                            ),
                            title: Text(person.name, style: AppText.body),
                            onChanged: (_) {
                              setState(() {
                                if (picked) {
                                  _selectedIds.remove(person.id);
                                } else {
                                  _selectedIds.add(person.id);
                                }
                              });
                            },
                          );
                        },
                      ),
              ),
            ),
            const SizedBox(height: AppSpace.x16),
            AppButton(
              label: _saving
                  ? 'Saving...'
                  : (widget.existing == null
                        ? 'Create project'
                        : 'Save changes'),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class _DatePillButton extends StatelessWidget {
  const _DatePillButton({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.x14,
          vertical: AppSpace.x10,
        ),
        decoration: BoxDecoration(
          color: AppColors.bg,
          borderRadius: BorderRadius.circular(AppRadii.field),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            EyebrowLabel(label),
            const SizedBox(height: AppSpace.x4),
            Text(value, style: AppText.cardTitle.copyWith(fontSize: 14)),
          ],
        ),
      ),
    );
  }
}

class _ProjectsSkeleton extends StatelessWidget {
  const _ProjectsSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(AppSpace.screen),
      children: const [
        AppCard.skeleton(height: 150),
        SizedBox(height: AppSpace.x12),
        AppCard.skeleton(height: 100),
        SizedBox(height: AppSpace.x12),
        AppCard.skeleton(height: 120),
      ],
    );
  }
}
