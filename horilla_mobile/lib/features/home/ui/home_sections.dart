/// The home screen's repeated blocks.
library;

import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/home_models.dart';

/// Notice banner shown on Home when attendance is paused or permanent WFH
/// is active for the signed-in employee.
class HomeStatusBanner extends StatelessWidget {
  const HomeStatusBanner({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.warning = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final background = warning ? AppColors.warningBg : AppColors.infoBg;
    final border = warning ? AppColors.warningBorder : AppColors.infoBorder;
    final ink = warning ? AppColors.warningInk : AppColors.infoInk;

    return AppCard(
      background: background,
      borderColor: border,
      shadow: false,
      radius: 18,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x14,
        vertical: AppSpace.x12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 18, color: ink),
          ),
          const SizedBox(width: AppSpace.x10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppText.cardTitle.copyWith(color: ink, fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppText.meta.copyWith(color: ink, height: 1.35),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The conditional band under the punch hero.
///
/// One band, never two: the design shows a single call to action per person,
/// and the role resolved server-side is already collapsed to one value.
class RoleBand extends StatelessWidget {
  const RoleBand({
    super.key,
    required this.role,
    required this.count,
    this.subtitle,
    this.onTap,
  });

  final String role;
  final int count;

  /// A breakdown under the headline, e.g. "3 leave · 1 shift change".
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (background, border, ink, text) = switch (role) {
      'hrexec' => (
        AppColors.ink,
        AppColors.ink,
        AppColors.surface,
        'HR desk · $count ${count == 1 ? 'item' : 'items'}',
      ),
      'manager' => (
        AppColors.warningBg,
        AppColors.warningBorder,
        AppColors.warningInk,
        '$count ${count == 1 ? 'request needs' : 'requests need'} you',
      ),
      _ => (
        AppColors.infoBg,
        AppColors.infoBorder,
        AppColors.infoInk,
        'Your onboarding is in progress',
      ),
    };

    return AppCard(
      onTap: onTap,
      background: background,
      borderColor: border,
      shadow: false,
      radius: 18,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: AppText.cardTitle.copyWith(color: ink, fontSize: 13.5),
                ),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!, style: AppText.meta.copyWith(color: ink)),
              ],
            ),
          ),
          Icon(Icons.chevron_right, size: 20, color: ink),
        ],
      ),
    );
  }
}

/// One tinted quick-action tile.
class QuickAction {
  const QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.tone = QuickActionTone.brand,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final QuickActionTone tone;
}

/// The four tints the handoff cycles through for these tiles.
enum QuickActionTone { brand, warning, info, success }

class QuickActions extends StatelessWidget {
  const QuickActions({super.key, required this.actions});

  final List<QuickAction> actions;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Four across, dropping to two below 344pt of content width -- the
        // handoff's 360pt breakpoint less the screen padding.
        final columns = constraints.maxWidth < 344 ? 2 : 4;
        final gap = AppSpace.x8;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: AppSpace.x14,
          children: [
            for (final action in actions)
              SizedBox(
                width: width,
                child: _QuickActionTile(action: action),
              ),
          ],
        );
      },
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({required this.action});

  final QuickAction action;

  @override
  Widget build(BuildContext context) {
    final (background, ink) = switch (action.tone) {
      QuickActionTone.brand => (AppColors.brandTint, AppColors.brandStrong),
      QuickActionTone.warning => (AppColors.warningBg, AppColors.warning),
      QuickActionTone.info => (AppColors.infoBg, AppColors.info),
      QuickActionTone.success => (AppColors.successBg, AppColors.success),
    };

    return Semantics(
      button: true,
      label: action.label.replaceAll('\n', ' '),
      excludeSemantics: true,
      child: Pressable(
        onTap: action.onTap,
        child: Column(
          children: [
            Container(
              width: 62,
              height: 62,
              decoration: BoxDecoration(
                color: background,
                borderRadius: BorderRadius.circular(AppRadii.iconTile),
              ),
              child: Icon(action.icon, size: 24, color: ink),
            ),
            const SizedBox(height: AppSpace.x8),
            Text(
              action.label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.meta.copyWith(
                fontSize: 11.5,
                color: AppColors.ink,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OnLeaveToday extends StatelessWidget {
  const OnLeaveToday({
    super.key,
    required this.colleagues,
    this.onTap,
    this.onSelectColleague,
  });

  final List<ColleagueOnLeave> colleagues;
  final VoidCallback? onTap;
  final ValueChanged<ColleagueOnLeave>? onSelectColleague;

  @override
  Widget build(BuildContext context) {
    final n = colleagues.length;
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'On leave today',
                  style: AppText.cardTitle.copyWith(fontSize: 13),
                ),
              ),
              Text(
                '$n ${n == 1 ? 'person' : 'people'} →',
                style: AppText.meta.copyWith(fontSize: 11),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x12),
          Wrap(
            spacing: AppSpace.x8,
            runSpacing: AppSpace.x8,
            children: [
              for (final colleague in colleagues.take(6))
                Tooltip(
                  message: colleague.name,
                  child: Pressable(
                    onTap: () {
                      if (onSelectColleague != null) {
                        onSelectColleague!(colleague);
                      } else {
                        onTap?.call();
                      }
                    },
                    child: AppAvatar.toned(name: colleague.name, size: 34),
                  ),
                ),
              if (n > 6)
                SizedBox(
                  height: 34,
                  child: Center(
                    child: Text(
                      '+${n - 6}',
                      style: AppText.meta.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shows everyone on leave today in a clean popup sheet, regardless of whether
/// the signed-in user manages them in `/team`.
Future<void> showOnLeaveTodaySheet(
  BuildContext context,
  List<ColleagueOnLeave> colleagues, {
  ColleagueOnLeave? highlighted,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.hero)),
    ),
    builder: (sheetContext) {
      final bottom = MediaQuery.paddingOf(sheetContext).bottom;
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.72,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpace.x20,
            AppSpace.x14,
            AppSpace.x20,
            bottom + AppSpace.x20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.x16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'On leave today',
                      style: AppText.appBarTitle.copyWith(fontSize: 18),
                    ),
                  ),
                  StatusChip(
                    '${colleagues.length} away',
                    tone: StatusTone.info,
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                'Colleagues with approved leave today.',
                style: AppText.meta,
              ),
              const SizedBox(height: AppSpace.x14),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: colleagues.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.x8),
                  itemBuilder: (_, index) {
                    final person = colleagues[index];
                    final isHighlighted =
                        highlighted != null &&
                        person.id == highlighted.id &&
                        person.name == highlighted.name;
                    return Container(
                      padding: const EdgeInsets.all(AppSpace.x12),
                      decoration: BoxDecoration(
                        color: isHighlighted
                            ? AppColors.brandTint
                            : AppColors.bg,
                        borderRadius: BorderRadius.circular(AppRadii.tile),
                        border: Border.all(
                          color: isHighlighted
                              ? AppColors.brandTintBorder
                              : AppColors.line2,
                        ),
                      ),
                      child: Row(
                        children: [
                          AppAvatar.toned(name: person.name, size: 38),
                          const SizedBox(width: AppSpace.x12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  person.name,
                                  style: AppText.cardTitle.copyWith(
                                    fontSize: 14,
                                  ),
                                ),
                                if (person.leaveType != null &&
                                    person.leaveType!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(person.leaveType!, style: AppText.meta),
                                ],
                              ],
                            ),
                          ),
                          StatusChip(
                            person.leaveType?.isNotEmpty == true
                                ? person.leaveType!
                                : 'On leave',
                            tone: StatusTone.neutral,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class AnnouncementCard extends StatelessWidget {
  const AnnouncementCard({
    super.key,
    required this.announcement,
    this.onTap,
    this.onSeeAll,
  });

  final AnnouncementSummary announcement;
  final VoidCallback? onTap;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(child: EyebrowLabel('Latest announcement')),
              if (onSeeAll != null)
                Semantics(
                  button: true,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onSeeAll,
                    child: Padding(
                      // Grows the tap target; the text alone is ~16pt tall.
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(
                        'See all',
                        style: AppText.meta.copyWith(
                          color: AppColors.brandStrong,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.x4),
          Text(
            announcement.title,
            style: AppText.cardTitle.copyWith(fontSize: 14),
          ),
        ],
      ),
    );
  }
}
