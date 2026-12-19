import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/performance_api.dart';
import '../data/performance_models.dart';
import 'daily_work_panel.dart';
import 'feedback_detail_sheet.dart';
import 'objective_detail_sheet.dart';

enum PerformanceTab { dailyWork, objectives, feedback, meetings }

class PerformanceScreen extends ConsumerStatefulWidget {
  const PerformanceScreen({super.key});

  @override
  ConsumerState<PerformanceScreen> createState() => _PerformanceScreenState();
}

class _PerformanceScreenState extends ConsumerState<PerformanceScreen> {
  PerformanceTab? _selectedTab;

  PerformanceTab _effectiveTab(PerformanceOverview data) {
    if (_selectedTab != null) {
      if (_selectedTab == PerformanceTab.dailyWork && data.dailyWork == null) {
        return PerformanceTab.objectives;
      }
      return _selectedTab!;
    }
    if (data.dailyWork != null && data.activeObjectives.isEmpty) {
      return PerformanceTab.dailyWork;
    }
    return PerformanceTab.objectives;
  }

  @override
  Widget build(BuildContext context) {
    final overview = ref.watch(performanceOverviewProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Performance',
            onBack: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(performanceOverviewProvider.future),
              child: _body(overview, reduceMotion),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<PerformanceOverview> overview, bool reduceMotion) {
    final data = overview.value;
    if (data == null) {
      if (overview.error != null) {
        final err = overview.error;
        return ErrorStateCard(
          failure: err is ApiFailure ? err : const ApiUnknown(),
          onRetry: () => ref.invalidate(performanceOverviewProvider),
        );
      }
      return const _PerformanceSkeleton();
    }

    final activeTab = _effectiveTab(data);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _OverviewHeroCard(overview: data, reduceMotion: reduceMotion),
        const SizedBox(height: AppSpace.x14),
        _TabBar(
          selected: activeTab,
          hasDailyWork: data.dailyWork != null,
          counts: (
            dailyTasks: data.dailyWork?.totalTasks ?? 0,
            objectives: data.activeObjectives.length,
            feedback: data.activeFeedbacks.length,
            meetings: data.meetings.length,
          ),
          onSelected: (next) {
            if (next == activeTab) return;
            HapticFeedback.selectionClick();
            setState(() => _selectedTab = next);
          },
        ),
        const SizedBox(height: AppSpace.x14),
        AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: switch (activeTab) {
            PerformanceTab.dailyWork => DailyWorkPanel(
              key: const ValueKey('tab-daily-work'),
              data: data.dailyWork!,
            ),
            PerformanceTab.objectives => _ObjectivesList(
              key: const ValueKey('tab-objectives'),
              objectives: data.activeObjectives,
              reduceMotion: reduceMotion,
              onOpen: (obj) => showObjectiveDetailSheet(context, obj),
            ),
            PerformanceTab.feedback => _FeedbackList(
              key: const ValueKey('tab-feedback'),
              feedbacks: data.activeFeedbacks,
              onOpen: (fb) => showFeedbackDetailSheet(context, fb),
            ),
            PerformanceTab.meetings => _MeetingsList(
              key: const ValueKey('tab-meetings'),
              meetings: data.meetings,
            ),
          },
        ),
      ],
    );
  }
}

class _OverviewHeroCard extends StatelessWidget {
  const _OverviewHeroCard({required this.overview, required this.reduceMotion});

  final PerformanceOverview overview;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final dw = overview.dailyWork;
    final useDailyHero = dw != null && overview.activeObjectives.isEmpty;
    final progress = useDailyHero
        ? (dw.totalTasks == 0
              ? 0
              : ((dw.completedTasks / dw.totalTasks) * 100).round())
        : overview.averageProgress;
    final target = (progress / 100.0).clamp(0.0, 1.0);

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x16),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: target),
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, value, _) {
              return SizedBox(
                width: 68,
                height: 68,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    SizedBox(
                      width: 68,
                      height: 68,
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 7,
                        backgroundColor: AppColors.line2,
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          AppColors.brandStrong,
                        ),
                        strokeCap: StrokeCap.round,
                      ),
                    ),
                    Text(
                      '${(value * 100).round()}%',
                      style: AppText.mono.copyWith(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(width: AppSpace.x16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(
                  useDailyHero ? 'Daily work progress' : 'Overall OKR progress',
                ),
                const SizedBox(height: AppSpace.x4),
                Text(
                  useDailyHero
                      ? (dw.totalTasks == 0
                            ? 'No tasks logged for ${dw.day}'
                            : '${dw.completedTasks} of ${dw.totalTasks} tasks complete')
                      : (overview.activeObjectives.isEmpty
                            ? 'No active objectives yet'
                            : '${overview.onTrackCount} of ${overview.activeObjectives.length} on track'),
                  style: AppText.cardTitle.copyWith(fontSize: 16),
                ),
                const SizedBox(height: AppSpace.x10),
                Wrap(
                  spacing: AppSpace.x8,
                  runSpacing: AppSpace.x6,
                  children: [
                    _MiniStatPill(
                      label: '${overview.pendingFeedbackCount} open reviews',
                      tone: StatusTone.info,
                    ),
                    _MiniStatPill(
                      label: '${overview.upcomingMeetingsCount} upcoming 1:1s',
                      tone: StatusTone.neutral,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatPill extends StatelessWidget {
  const _MiniStatPill({required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    return StatusChip(label, tone: tone);
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.selected,
    required this.hasDailyWork,
    required this.counts,
    required this.onSelected,
  });

  final PerformanceTab selected;
  final bool hasDailyWork;
  final ({int dailyTasks, int objectives, int feedback, int meetings}) counts;
  final ValueChanged<PerformanceTab> onSelected;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpace.x8,
      runSpacing: AppSpace.x8,
      children: [
        if (hasDailyWork)
          AppFilterChip(
            label: 'Daily Work (${counts.dailyTasks})',
            selected: selected == PerformanceTab.dailyWork,
            onTap: () => onSelected(PerformanceTab.dailyWork),
          ),
        AppFilterChip(
          label: 'OKRs (${counts.objectives})',
          selected: selected == PerformanceTab.objectives,
          onTap: () => onSelected(PerformanceTab.objectives),
        ),
        AppFilterChip(
          label: 'Feedback (${counts.feedback})',
          selected: selected == PerformanceTab.feedback,
          onTap: () => onSelected(PerformanceTab.feedback),
        ),
        AppFilterChip(
          label: 'Meetings (${counts.meetings})',
          selected: selected == PerformanceTab.meetings,
          onTap: () => onSelected(PerformanceTab.meetings),
        ),
      ],
    );
  }
}

class _ObjectivesList extends StatelessWidget {
  const _ObjectivesList({
    super.key,
    required this.objectives,
    required this.reduceMotion,
    required this.onOpen,
  });

  final List<EmployeeObjectiveItem> objectives;
  final bool reduceMotion;
  final ValueChanged<EmployeeObjectiveItem> onOpen;

  @override
  Widget build(BuildContext context) {
    if (objectives.isEmpty) {
      return const _EmptySectionCard(
        kind: EmptyStateKind.emptyActivity,
        title: 'No objectives assigned',
        subtitle:
            'Your OKRs and key results will appear here once assigned for the cycle.',
      );
    }

    return Column(
      children: [
        for (var i = 0; i < objectives.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x10),
          _ObjectiveCard(
            objective: objectives[i],
            reduceMotion: reduceMotion,
            onTap: () => onOpen(objectives[i]),
          ),
        ],
      ],
    );
  }
}

class _ObjectiveCard extends StatelessWidget {
  const _ObjectiveCard({
    required this.objective,
    required this.reduceMotion,
    required this.onTap,
  });

  final EmployeeObjectiveItem objective;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM');
    final window = objective.startDate != null && objective.endDate != null
        ? '${dateFmt.format(objective.startDate!)} – ${dateFmt.format(objective.endDate!)}'
        : null;

    return Pressable(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpace.x14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    objective.title,
                    style: AppText.cardTitle.copyWith(fontSize: 15),
                  ),
                ),
                const SizedBox(width: AppSpace.x8),
                StatusChip(
                  objective.status,
                  tone: performanceStatusTone(objective.status),
                ),
              ],
            ),
            if (objective.description.isNotEmpty) ...[
              const SizedBox(height: AppSpace.x6),
              Text(
                objective.description,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.meta,
              ),
            ],
            const SizedBox(height: AppSpace.x12),
            Row(
              children: [
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: 0,
                      end: (objective.progressPercentage / 100).clamp(0.0, 1.0),
                    ),
                    duration: reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: AppColors.line2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            performanceStatusColor(objective.status),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: AppSpace.x10),
                Text(
                  '${objective.progressPercentage}%',
                  style: AppText.mono.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.x10),
            Row(
              children: [
                if (window != null)
                  Expanded(child: Text(window, style: AppText.meta))
                else
                  const Spacer(),
                Text(
                  'View key results',
                  style: AppText.meta.copyWith(
                    color: AppColors.brandStrong,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppColors.brandStrong,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedbackList extends StatelessWidget {
  const _FeedbackList({
    super.key,
    required this.feedbacks,
    required this.onOpen,
  });

  final List<FeedbackItem> feedbacks;
  final ValueChanged<FeedbackItem> onOpen;

  @override
  Widget build(BuildContext context) {
    if (feedbacks.isEmpty) {
      return const _EmptySectionCard(
        kind: EmptyStateKind.emptyRequests,
        title: 'No feedback cycles',
        subtitle:
            'Self, peer, and manager review cycles assigned to you will appear here.',
      );
    }

    final dateFmt = DateFormat('d MMM');
    return Column(
      children: [
        for (var i = 0; i < feedbacks.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x10),
          Pressable(
            onTap: () => onOpen(feedbacks[i]),
            child: AppCard(
              padding: const EdgeInsets.all(AppSpace.x14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          feedbacks[i].reviewCycle,
                          style: AppText.cardTitle.copyWith(fontSize: 15),
                        ),
                      ),
                      const SizedBox(width: AppSpace.x8),
                      StatusChip(
                        feedbacks[i].status,
                        tone: performanceStatusTone(feedbacks[i].status),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x8),
                  Wrap(
                    spacing: AppSpace.x12,
                    runSpacing: AppSpace.x4,
                    children: [
                      if (feedbacks[i].employeeName.isNotEmpty)
                        Text(
                          'For: ${feedbacks[i].employeeName}',
                          style: AppText.meta,
                        ),
                      if (feedbacks[i].managerName.isNotEmpty)
                        Text(
                          'Manager: ${feedbacks[i].managerName}',
                          style: AppText.meta,
                        ),
                      if (feedbacks[i].endDate != null)
                        Text(
                          'Due ${dateFmt.format(feedbacks[i].endDate!)}',
                          style: AppText.meta,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x8),
                  Row(
                    children: [
                      if (feedbacks[i].questionTemplateTitle.isNotEmpty)
                        Expanded(
                          child: Text(
                            feedbacks[i].questionTemplateTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.meta.copyWith(color: AppColors.ink3),
                          ),
                        )
                      else
                        const Spacer(),
                      Text(
                        feedbacks[i].isClosed ? 'View responses' : 'Respond',
                        style: AppText.meta.copyWith(
                          color: AppColors.brandStrong,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 16,
                        color: AppColors.brandStrong,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MeetingsList extends StatelessWidget {
  const _MeetingsList({super.key, required this.meetings});

  final List<MeetingItem> meetings;

  @override
  Widget build(BuildContext context) {
    if (meetings.isEmpty) {
      return const _EmptySectionCard(
        kind: EmptyStateKind.allCaughtUp,
        title: 'No 1-on-1 meetings',
        subtitle:
            'Scheduled performance check-ins and manager 1-on-1s will show up here.',
      );
    }

    final dateFmt = DateFormat('EEE, d MMM · h:mm a');
    return Column(
      children: [
        for (var i = 0; i < meetings.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x10),
          _MeetingCard(meeting: meetings[i], dateFmt: dateFmt),
        ],
      ],
    );
  }
}

class _MeetingCard extends StatelessWidget {
  const _MeetingCard({required this.meeting, required this.dateFmt});

  final MeetingItem meeting;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    final participants = <String>{
      ...meeting.managers,
      ...meeting.employees,
    }.toList(growable: false);

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  meeting.title,
                  style: AppText.cardTitle.copyWith(fontSize: 15),
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              StatusChip(
                meeting.isUpcoming ? 'Upcoming' : 'Completed',
                tone: meeting.isUpcoming ? StatusTone.info : StatusTone.neutral,
              ),
            ],
          ),
          if (meeting.date != null) ...[
            const SizedBox(height: AppSpace.x6),
            Row(
              children: [
                const Icon(
                  Icons.event_outlined,
                  size: 14,
                  color: AppColors.ink3,
                ),
                const SizedBox(width: AppSpace.x6),
                Expanded(
                  child: Text(
                    dateFmt.format(meeting.date!.toLocal()),
                    style: AppText.meta,
                  ),
                ),
              ],
            ),
          ],
          if (participants.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x8),
            Text(
              'With ${participants.join(', ')}',
              style: AppText.meta,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (meeting.showResponse && meeting.response.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpace.x10),
              decoration: BoxDecoration(
                color: AppColors.bg2,
                borderRadius: BorderRadius.circular(AppRadii.field),
                border: Border.all(color: AppColors.line2),
              ),
              child: Text(meeting.response, style: AppText.body),
            ),
          ],
        ],
      ),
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
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x20,
        vertical: AppSpace.x28,
      ),
      child: Column(
        children: [
          EmptyStateIllustration(kind: kind),
          const SizedBox(height: AppSpace.x14),
          Text(title, style: AppText.cardTitle, textAlign: TextAlign.center),
          const SizedBox(height: AppSpace.x6),
          Text(subtitle, style: AppText.meta, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

class _PerformanceSkeleton extends StatelessWidget {
  const _PerformanceSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        AppCard(
          child: Row(
            children: [
              Container(
                width: 68,
                height: 68,
                decoration: const BoxDecoration(
                  color: AppColors.line2,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpace.x16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SkeletonBar(height: 12, width: 120),
                    SizedBox(height: 10),
                    _SkeletonBar(height: 18, width: 180),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x14),
        const AppCard(child: _SkeletonBar(height: 76)),
        const SizedBox(height: AppSpace.x10),
        const AppCard(child: _SkeletonBar(height: 76)),
      ],
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({required this.height, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      width: width ?? double.infinity,
      decoration: BoxDecoration(
        color: AppColors.line2,
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
    );
  }
}

StatusTone performanceStatusTone(String status) {
  return switch (status.trim().toLowerCase()) {
    'on track' => StatusTone.success,
    'behind' => StatusTone.warning,
    'at risk' => StatusTone.danger,
    'closed' => StatusTone.info,
    _ => StatusTone.neutral,
  };
}

Color performanceStatusColor(String status) {
  return switch (status.trim().toLowerCase()) {
    'on track' => AppColors.success,
    'behind' => AppColors.warning,
    'at risk' => AppColors.danger,
    'closed' => AppColors.brandStrong,
    _ => AppColors.ink3,
  };
}
