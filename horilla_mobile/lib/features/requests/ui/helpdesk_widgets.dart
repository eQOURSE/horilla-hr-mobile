/// Shared badges, tone mappings, and assignee progress widgets for Helpdesk v2.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/helpdesk_models.dart';

StatusTone ticketStatusTone(String? status) => switch (status?.toLowerCase()) {
  'resolved' => StatusTone.success,
  'in_progress' => StatusTone.info,
  _ => StatusTone.warning,
};

StatusTone ticketPriorityTone(String? priority) =>
    switch (priority?.toLowerCase()) {
      'urgent' => StatusTone.danger,
      'high' => StatusTone.warning,
      _ => StatusTone.neutral,
    };

String formatShortDate(DateTime date) => DateFormat('d MMM').format(date);

String formatDateTime(DateTime date) =>
    DateFormat('d MMM yyyy, h:mm a').format(date.toLocal());

String employeeInitials(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first[0].toUpperCase();
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

/// Compact pill badges for priority, due date, and reply count.
class TicketMetaBadges extends StatelessWidget {
  const TicketMetaBadges({
    super.key,
    required this.ticket,
    this.showNormalPriority = false,
    this.showReplyCount = true,
  });

  final SupportTicket ticket;
  final bool showNormalPriority;
  final bool showReplyCount;

  @override
  Widget build(BuildContext context) {
    final priority = ticket.priority.toLowerCase();
    final showPriority = showNormalPriority || priority != 'normal';
    final due = ticket.dueDate;
    final overdue = ticket.isOverdue();

    if (!showPriority &&
        due == null &&
        (!showReplyCount || ticket.replyCount == 0)) {
      return const SizedBox.shrink();
    }

    return Wrap(
      spacing: AppSpace.x6,
      runSpacing: AppSpace.x6,
      children: [
        if (showPriority)
          _ToneMiniBadge(
            icon: priority == 'urgent'
                ? Icons.priority_high_rounded
                : Icons.flag_outlined,
            label: '${ticket.priorityLabel} priority',
            tone: ticketPriorityTone(priority),
          ),
        if (due != null)
          _ToneMiniBadge(
            icon: overdue
                ? Icons.event_busy_outlined
                : Icons.event_available_outlined,
            label: overdue
                ? 'Overdue · ${formatShortDate(due)}'
                : 'Due ${formatShortDate(due)}',
            tone: overdue ? StatusTone.danger : StatusTone.neutral,
          ),
        if (showReplyCount && ticket.replyCount > 0)
          _ToneMiniBadge(
            icon: Icons.chat_bubble_outline_rounded,
            label:
                '${ticket.replyCount} ${ticket.replyCount == 1 ? 'reply' : 'replies'}',
            tone: StatusTone.info,
          ),
      ],
    );
  }
}

class _ToneMiniBadge extends StatelessWidget {
  const _ToneMiniBadge({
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
      StatusTone.danger => (AppColors.dangerBg, AppColors.danger),
      StatusTone.warning => (AppColors.warningBg, AppColors.warningInk),
      StatusTone.info => (AppColors.infoBg, AppColors.infoInk),
      StatusTone.success => (AppColors.successBg, AppColors.success),
      StatusTone.brand => (AppColors.brandTint, AppColors.brandTintInk),
      StatusTone.neutral => (AppColors.bg2, AppColors.ink2),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.chip),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppText.meta.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact multi-assignee status strip shown inside list cards.
class AssigneeChipStrip extends StatelessWidget {
  const AssigneeChipStrip({super.key, required this.assignees});

  final List<TicketAssignee> assignees;

  @override
  Widget build(BuildContext context) {
    if (assignees.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpace.x6,
      runSpacing: AppSpace.x6,
      children: [
        for (final row in assignees)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(AppRadii.chip),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniStatusDot(status: row.status),
                const SizedBox(width: 5),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 140),
                  child: Text(
                    row.name,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.meta.copyWith(
                      fontSize: 11.5,
                      color: AppColors.ink2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _MiniStatusDot extends StatelessWidget {
  const _MiniStatusDot({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status.toLowerCase()) {
      'resolved' => AppColors.success,
      'in_progress' => AppColors.info,
      _ => AppColors.warning,
    };
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Reusable modal sheet to choose a ticket status.
Future<String?> showTicketStatusSheet(
  BuildContext context, {
  required Map<String, String> statuses,
  String? currentStatus,
}) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.hero)),
    ),
    builder: (sheetContext) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpace.x20,
          0,
          AppSpace.x20,
          AppSpace.x20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Update your status',
              style: AppText.appBarTitle.copyWith(fontSize: 18),
            ),
            const SizedBox(height: AppSpace.x12),
            for (final entry in statuses.entries) ...[
              HelpdeskSheetChoiceRow(
                label: entry.value,
                selected: currentStatus == entry.key,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(sheetContext).pop(entry.key);
                },
              ),
              const SizedBox(height: AppSpace.x6),
            ],
          ],
        ),
      ),
    ),
  );
}

class HelpdeskSheetChoiceRow extends StatelessWidget {
  const HelpdeskSheetChoiceRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x14,
            vertical: AppSpace.x10,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandTint : AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppText.cardTitle.copyWith(
                        fontSize: 14,
                        color: selected
                            ? AppColors.brandTintInk
                            : AppColors.ink,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.meta),
                    ],
                  ],
                ),
              ),
              if (selected)
                const Icon(Icons.check, size: 18, color: AppColors.brandStrong),
            ],
          ),
        ),
      ),
    );
  }
}
