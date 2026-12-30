/// Report cards, KPI grid, leaderboard & native PDF/Excel share view.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/utils/pdf_file_actions.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/performance_api.dart';
import '../data/performance_models.dart';

class ReportCardsSection extends ConsumerStatefulWidget {
  const ReportCardsSection({super.key});

  @override
  ConsumerState<ReportCardsSection> createState() => _ReportCardsSectionState();
}

class _ReportCardsSectionState extends ConsumerState<ReportCardsSection> {
  String? _exporting;
  final Set<int> _expandedDayIds = <int>{};

  Future<void> _selectPeriod(String period) async {
    HapticFeedback.selectionClick();
    final current = ref.read(reportCardsFilterProvider);
    if (period != 'custom') {
      ref
          .read(reportCardsFilterProvider.notifier)
          .update(current.copyWith(period: period, clearDates: true));
      return;
    }
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialStart =
        DateTime.tryParse(current.start ?? '') ??
        today.subtract(const Duration(days: 14));
    final initialEnd = DateTime.tryParse(current.end ?? '') ?? today;
    final range = await showDateRangePicker(
      context: context,
      firstDate: today.subtract(const Duration(days: 365)),
      lastDate: today,
      initialDateRange: DateTimeRange(
        start: initialStart.isAfter(today) ? today : initialStart,
        end: initialEnd.isAfter(today) ? today : initialEnd,
      ),
    );
    if (range == null || !mounted) return;
    final fmt = DateFormat('yyyy-MM-dd');
    ref
        .read(reportCardsFilterProvider.notifier)
        .update(
          current.copyWith(
            period: 'custom',
            start: fmt.format(range.start),
            end: fmt.format(range.end),
          ),
        );
  }

  Future<void> _pickEmployee(DailyWorkReportCardsData data) async {
    HapticFeedback.selectionClick();
    final chosen = await showModalBottomSheet<DailyWorkPerson>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) =>
          _PersonPickerSheet(people: data.people, selectedId: data.subject.id),
    );
    if (chosen == null || !mounted) return;
    final current = ref.read(reportCardsFilterProvider);
    ref
        .read(reportCardsFilterProvider.notifier)
        .update(current.copyWith(employeeId: chosen.id));
  }

  Future<void> _export(
    DailyWorkReportCardsData data,
    String exportFormat,
  ) async {
    if (_exporting != null) return;
    HapticFeedback.selectionClick();
    setState(() => _exporting = exportFormat);
    final filter = ref.read(reportCardsFilterProvider);
    final ext = exportFormat.endsWith('xlsx') ? 'xlsx' : 'pdf';
    final prefix = exportFormat.startsWith('team')
        ? 'team-report'
        : data.subject.name;
    final fileName = sanitizeDocumentFileName(
      '$prefix-${data.start}-to-${data.end}.$ext',
      defaultExtension: ext,
    );
    try {
      final bytes = await ref
          .read(performanceApiProvider)
          .exportDailyWorkReportCard(
            period: filter.period,
            start: filter.start,
            end: filter.end,
            employeeId: data.subject.id,
            exportFormat: exportFormat,
          );
      final files = ref.read(pdfFileActionsProvider);
      final tempPath = await files.writeTempPdf(
        bytes: bytes,
        fileName: fileName,
      );
      await files.sharePdf(
        filePath: tempPath,
        subject: 'eQOURSE Work Report Card (${data.start} – ${data.end})',
      );
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } catch (_) {
      if (!mounted) return;
      ref
          .read(toastProvider.notifier)
          .show('Could not export report right now.', tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _exporting = null);
    }
  }

  String _formatDateRange(String startIso, String endIso) {
    final s = DateTime.tryParse(startIso);
    final e = DateTime.tryParse(endIso);
    if (s == null || e == null) return '$startIso – $endIso';
    final fmt = DateFormat('d MMM yyyy');
    if (s.year == e.year && s.month == e.month && s.day == e.day) {
      return fmt.format(s);
    }
    return '${DateFormat('d MMM').format(s)} – ${fmt.format(e)}';
  }

  String _formatDayTitle(String iso) {
    final d = DateTime.tryParse(iso);
    return d == null ? iso : DateFormat('EEE, d MMM').format(d);
  }

  @override
  Widget build(BuildContext context) {
    final asyncData = ref.watch(dailyWorkReportCardsProvider);
    final filter = ref.watch(reportCardsFilterProvider);

    if (asyncData.isLoading && asyncData.value == null) {
      return const Column(
        children: [
          AppCard.skeleton(height: 110),
          SizedBox(height: AppSpace.x12),
          AppCard.skeleton(height: 140),
          SizedBox(height: AppSpace.x12),
          AppCard.skeleton(height: 120),
        ],
      );
    }

    if (asyncData.hasError && asyncData.value == null) {
      final err = asyncData.error;
      return ErrorStateCard(
        failure: err is ApiFailure ? err : const ApiUnknown(),
        onRetry: () => ref.invalidate(dailyWorkReportCardsProvider),
      );
    }

    final data = asyncData.value;
    if (data == null) {
      return AppCard(
        background: AppColors.infoBg,
        borderColor: AppColors.infoBorder,
        padding: const EdgeInsets.all(AppSpace.x16),
        child: Text(
          'Report cards and PDF/Excel exports will appear here once the server update finishes deploying.',
          style: AppText.body.copyWith(color: AppColors.infoInk),
        ),
      );
    }

    final summary = data.summary;
    final avgText = summary.average == null
        ? '—'
        : '${summary.average!.toStringAsFixed(summary.average! % 1 == 0 ? 0 : 1)} / 5';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: EyebrowLabel('PERIOD')),
                  Text(
                    _formatDateRange(data.start, data.end),
                    style: AppText.meta.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x10),
              Wrap(
                spacing: AppSpace.x8,
                runSpacing: AppSpace.x8,
                children: [
                  for (final entry in const [
                    ('latest', 'Last 30d'),
                    ('week', 'This week'),
                    ('month', 'This month'),
                    ('custom', 'Custom'),
                  ])
                    AppFilterChip(
                      label: entry.$2,
                      selected: filter.period == entry.$1,
                      onTap: () => _selectPeriod(entry.$1),
                    ),
                ],
              ),
              if (data.companyAccess && data.people.length > 1) ...[
                const SizedBox(height: AppSpace.x12),
                Semantics(
                  button: true,
                  label: 'Employee ${data.subject.name}',
                  excludeSemantics: true,
                  child: Pressable(
                    onTap: () => _pickEmployee(data),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: kMinHitTarget,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.x14,
                        vertical: AppSpace.x10,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        borderRadius: BorderRadius.circular(AppRadii.field),
                      ),
                      child: Row(
                        children: [
                          AppAvatar.toned(name: data.subject.name, size: 30),
                          const SizedBox(width: AppSpace.x10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const EyebrowLabel('EMPLOYEE'),
                                Text(
                                  data.subject.name,
                                  style: AppText.cardTitle.copyWith(
                                    fontSize: 14,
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
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x12),
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Completed',
                      value: '${summary.complete}/${summary.total}',
                      valueColor: AppColors.success,
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: 'Open',
                      value: '${summary.pending}',
                      valueColor: summary.pending > 0
                          ? AppColors.warningInk
                          : AppColors.ink,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x14),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Rated days',
                      value: '${summary.ratedDays}/${summary.days}',
                    ),
                  ),
                  Expanded(
                    child: StatTile(
                      label: 'Avg rating',
                      value: avgText,
                      valueColor: AppColors.brandStrong,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x12),
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowLabel('EXPORT & SHARE'),
              const SizedBox(height: AppSpace.x10),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: _exporting == 'employee-pdf'
                          ? 'Preparing…'
                          : 'Share PDF',
                      compact: true,
                      onPressed: _exporting != null
                          ? null
                          : () => _export(data, 'employee-pdf'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  Expanded(
                    child: AppButton(
                      label: _exporting == 'employee-xlsx'
                          ? 'Preparing…'
                          : 'Excel (.xlsx)',
                      compact: true,
                      tone: AppButtonTone.quiet,
                      onPressed: _exporting != null
                          ? null
                          : () => _export(data, 'employee-xlsx'),
                    ),
                  ),
                ],
              ),
              if (data.companyAccess) ...[
                const SizedBox(height: AppSpace.x8),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: _exporting == 'team-pdf'
                            ? 'Preparing…'
                            : 'Team PDF',
                        compact: true,
                        tone: AppButtonTone.quiet,
                        onPressed: _exporting != null
                            ? null
                            : () => _export(data, 'team-pdf'),
                      ),
                    ),
                    const SizedBox(width: AppSpace.x8),
                    Expanded(
                      child: AppButton(
                        label: _exporting == 'team-xlsx'
                            ? 'Preparing…'
                            : 'Team Excel',
                        compact: true,
                        tone: AppButtonTone.quiet,
                        onPressed: _exporting != null
                            ? null
                            : () => _export(data, 'team-xlsx'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x16),
        const EyebrowLabel('Daily breakdown'),
        const SizedBox(height: AppSpace.x8),
        if (data.cards.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Column(
              children: [
                const EmptyStateIllustration(
                  kind: EmptyStateKind.emptyActivity,
                ),
                const SizedBox(height: AppSpace.x8),
                Text('No reports found in this period.', style: AppText.body),
              ],
            ),
          )
        else
          for (final card in data.cards) ...[
            _DayBreakdownCard(
              card: card,
              title: _formatDayTitle(card.day),
              expanded: _expandedDayIds.contains(card.id),
              onToggle: () {
                HapticFeedback.selectionClick();
                setState(() {
                  if (_expandedDayIds.contains(card.id)) {
                    _expandedDayIds.remove(card.id);
                  } else {
                    _expandedDayIds.add(card.id);
                  }
                });
              },
            ),
            const SizedBox(height: AppSpace.x8),
          ],
        if (data.companyAccess && data.leaderboard.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          const EyebrowLabel('Leaderboard'),
          const SizedBox(height: AppSpace.x8),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < data.leaderboard.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.line2),
                  _LeaderboardTile(
                    rank: i + 1,
                    row: data.leaderboard[i],
                    onTap: () {
                      HapticFeedback.selectionClick();
                      final cur = ref.read(reportCardsFilterProvider);
                      ref
                          .read(reportCardsFilterProvider.notifier)
                          .update(
                            cur.copyWith(
                              employeeId: data.leaderboard[i].employeeId,
                            ),
                          );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
        if (data.companyAccess && data.teams.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          const EyebrowLabel('Team performance'),
          const SizedBox(height: AppSpace.x8),
          for (final team in data.teams) ...[
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          team.name,
                          style: AppText.cardTitle.copyWith(fontSize: 14.5),
                        ),
                      ),
                      if (team.average != null)
                        StatusChip(
                          '${team.average!.toStringAsFixed(1)}/5',
                          tone: team.average! >= 4
                              ? StatusTone.success
                              : StatusTone.warning,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.x6),
                  Text(
                    '${team.complete} complete · ${team.pending} open',
                    style: AppText.meta,
                  ),
                  const SizedBox(height: AppSpace.x8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: team.total > 0 ? team.complete / team.total : 0,
                      minHeight: 6,
                      backgroundColor: AppColors.bg2,
                      color: AppColors.brandStrong,
                    ),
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
}

class _DayBreakdownCard extends StatelessWidget {
  const _DayBreakdownCard({
    required this.card,
    required this.title,
    required this.expanded,
    required this.onToggle,
  });

  final DailyWorkReportCardDay card;
  final String title;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final scoreText = card.score == null
        ? 'Unrated'
        : '${card.score!.toStringAsFixed(card.score! % 1 == 0 ? 0 : 1)}/5';
    final scoreTone = card.score == null
        ? StatusTone.neutral
        : (card.score! >= 4 ? StatusTone.success : StatusTone.warning);

    return AppCard(
      onTap: onToggle,
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.cardTitle.copyWith(fontSize: 14.5),
                    ),
                    Text(
                      '${card.complete} complete · ${card.pending} open',
                      style: AppText.meta,
                    ),
                  ],
                ),
              ),
              StatusChip(scoreText, tone: scoreTone),
              const SizedBox(width: AppSpace.x6),
              AnimatedRotation(
                turns: expanded ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.ink3,
                ),
              ),
            ],
          ),
          if (card.complete + card.pending > 0) ...[
            const SizedBox(height: AppSpace.x10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: card.percent / 100,
                minHeight: 5,
                backgroundColor: AppColors.bg2,
                color: card.percent >= 100
                    ? AppColors.success
                    : AppColors.brandStrong,
              ),
            ),
          ],
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            child: expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: AppSpace.x12),
                      for (final review in card.reviews) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(AppSpace.x10),
                          decoration: BoxDecoration(
                            color: AppColors.bg,
                            borderRadius: BorderRadius.circular(
                              AppRadii.iconTile,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '${review.reviewer} (${review.role})',
                                      style: AppText.cardTitle.copyWith(
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  StatusChip(
                                    '${review.rating}/5',
                                    tone: review.rating >= 4
                                        ? StatusTone.success
                                        : StatusTone.warning,
                                  ),
                                ],
                              ),
                              if (review.feedback.isNotEmpty) ...[
                                const SizedBox(height: AppSpace.x4),
                                Text(review.feedback, style: AppText.meta),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpace.x8),
                      ],
                      for (final task in card.tasks) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    task.segmentLabel,
                                    style: AppText.eyebrow,
                                  ),
                                  Text(task.summary, style: AppText.body),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpace.x8),
                            StatusChip(
                              task.effectiveStatus,
                              tone:
                                  task.effectiveStatus == 'Completed' ||
                                      task.decision == 'resolved'
                                  ? StatusTone.success
                                  : StatusTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpace.x8),
                      ],
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _LeaderboardTile extends StatelessWidget {
  const _LeaderboardTile({
    required this.rank,
    required this.row,
    required this.onTap,
  });

  final int rank;
  final DailyWorkLeaderboardRow row;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Pressable(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpace.x14,
          vertical: AppSpace.x12,
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: rank == 1 ? AppColors.brandTint : AppColors.bg2,
                borderRadius: BorderRadius.circular(AppRadii.iconTile),
              ),
              child: Text(
                '#$rank',
                style: AppText.meta.copyWith(
                  fontWeight: FontWeight.w700,
                  color: rank == 1 ? AppColors.brandTintInk : AppColors.ink2,
                ),
              ),
            ),
            const SizedBox(width: AppSpace.x10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    row.employeeName,
                    style: AppText.cardTitle.copyWith(fontSize: 14),
                  ),
                  Text(
                    '${row.complete} complete · ${row.pending} open · ${row.ratedDays} rated',
                    style: AppText.meta,
                  ),
                ],
              ),
            ),
            StatusChip(
              '${row.average.toStringAsFixed(1)}/5',
              tone: row.average >= 4 ? StatusTone.success : StatusTone.warning,
            ),
          ],
        ),
      ),
    );
  }
}

class _PersonPickerSheet extends StatelessWidget {
  const _PersonPickerSheet({required this.people, required this.selectedId});

  final List<DailyWorkPerson> people;
  final int selectedId;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x20,
                0,
                AppSpace.x20,
                AppSpace.x12,
              ),
              child: Text(
                'Choose employee',
                style: AppText.appBarTitle.copyWith(fontSize: 18),
              ),
            ),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: people.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, color: AppColors.line2),
                itemBuilder: (context, index) {
                  final person = people[index];
                  final isSelected = person.id == selectedId;
                  return ListTile(
                    leading: AppAvatar.toned(name: person.name, size: 34),
                    title: Text(
                      person.name,
                      style: AppText.cardTitle.copyWith(fontSize: 14.5),
                    ),
                    trailing: isSelected
                        ? const Icon(
                            Icons.check_circle,
                            color: AppColors.brandStrong,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(person),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
