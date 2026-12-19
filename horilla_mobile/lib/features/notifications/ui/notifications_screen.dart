import 'package:flutter/material.dart';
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
import '../../../shared/widgets/toast.dart';
import '../../approvals/data/approvals_controller.dart';
import '../../home/data/home_api.dart';
import '../data/notification_models.dart';
import '../data/notifications_api.dart';

class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(notificationInboxProvider);
    final unread = inbox.value?.unreadCount ?? 0;
    final hasItems = inbox.value != null && !inbox.value!.isEmpty;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Notifications',
            onBack: () => context.pop(),
            trailing: unread > 0
                ? TopBarAction(
                    label: 'Mark read',
                    onTap: () => _markAllRead(context, ref),
                  )
                : (hasItems
                      ? TopBarAction(
                          label: 'Clear all',
                          onTap: () => _clearAll(context, ref),
                        )
                      : null),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(notificationInboxProvider.future),
              child: _body(context, ref, inbox),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _markAllRead(BuildContext context, WidgetRef ref) async {
    try {
      await markAllNotificationsRead(ref);
      if (context.mounted) {
        ref.read(toastProvider.notifier).show('All notifications marked read.');
      }
    } on ApiFailure catch (e) {
      if (context.mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    }
  }

  Future<void> _clearAll(BuildContext context, WidgetRef ref) async {
    try {
      await clearAllNotifications(ref);
      if (context.mounted) {
        ref.read(toastProvider.notifier).show('Notifications cleared.');
      }
    } on ApiFailure catch (e) {
      if (context.mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    }
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<NotificationInbox> inbox,
  ) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final data = inbox.value;
    final Widget child;
    final Key key;

    if (data != null) {
      key = ValueKey('notif-data-${data.isEmpty}');
      child = _InboxBody(inbox: data);
    } else if (inbox.error != null) {
      final error = inbox.error;
      key = const ValueKey('notif-error');
      child = ErrorStateCard(
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(notificationInboxProvider),
      );
    } else {
      key = const ValueKey('notif-loading');
      child = ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: const [
          AppCard.skeleton(height: 72),
          SizedBox(height: AppSpace.x10),
          AppCard.skeleton(height: 72),
        ],
      );
    }

    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(key: key, child: child),
    );
  }
}

class _InboxBody extends ConsumerWidget {
  const _InboxBody({required this.inbox});

  final NotificationInbox inbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (inbox.isEmpty) {
      return ListView(
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          AppCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const EmptyStateIllustration(
                  kind: EmptyStateKind.noNotifications,
                ),
                const SizedBox(width: AppSpace.x14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowLabel('Nothing new'),
                      const SizedBox(height: AppSpace.x6),
                      Text(
                        "You'll hear about leave decisions, requests and "
                        'announcements here.',
                        style: AppText.body,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x16,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        if (inbox.today.isNotEmpty) ...[
          const EyebrowLabel('Today'),
          const SizedBox(height: AppSpace.x10),
          _Group(notifications: inbox.today, today: true),
        ],
        if (inbox.earlier.isNotEmpty) ...[
          if (inbox.today.isNotEmpty) const SizedBox(height: AppSpace.x20),
          const EyebrowLabel('Earlier'),
          const SizedBox(height: AppSpace.x10),
          _Group(notifications: inbox.earlier, today: false),
        ],
      ],
    );
  }
}

/// v2 draws each notification as its own card rather than rows in one.
class _Group extends StatelessWidget {
  const _Group({required this.notifications, required this.today});

  final List<AppNotification> notifications;
  final bool today;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < notifications.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x10),
          _NotificationRow(notification: notifications[i], today: today),
        ],
      ],
    );
  }
}

class _NotificationRow extends ConsumerWidget {
  const _NotificationRow({required this.notification, required this.today});

  final AppNotification notification;

  /// Today's show a time; earlier ones a date.
  final bool today;

  static const _tabRoots = {'/home', '/time', '/requests', '/team', '/me'};

  String _decisionLabel(Object? decision) => switch (decision) {
    'approve' => 'Attendance approved',
    'half_day' => 'Rejected as Half Day',
    'full_absent' => 'Rejected as Full Absent',
    _ => 'Pending approval',
  };

  Future<void> _reviewCheckout(
    BuildContext context,
    WidgetRef ref,
    NotificationsApi api,
    int reviewId,
  ) async {
    try {
      final review = await api.checkoutReview(reviewId);
      if (!context.mounted) return;
      final pending = review['pending'] == true;
      final distance = review['distance_meters'];
      final location = distance == null
          ? 'Check-in location unavailable'
          : '$distance m from check-in';
      final decision = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) => Container(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(AppRadii.hero),
            ),
          ),
          padding: EdgeInsets.fromLTRB(
            AppSpace.x20,
            AppSpace.x14,
            AppSpace.x20,
            MediaQuery.paddingOf(sheetContext).bottom + AppSpace.x20,
          ),
          child: SingleChildScrollView(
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
                const SizedBox(height: AppSpace.x18),
                const EyebrowLabel('WFH checkout review'),
                const SizedBox(height: AppSpace.x8),
                Text(
                  "${review['employee']} · ${review['date']}",
                  style: AppText.appBarTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: AppSpace.x8),
                Text(
                  "Checkout at ${review['checkout']} · $location",
                  style: AppText.body.copyWith(color: AppColors.ink2),
                ),
                const SizedBox(height: AppSpace.x10),
                StatusChip(
                  pending
                      ? 'Pending approval'
                      : _decisionLabel(review['decision']),
                  tone: pending ? StatusTone.warning : StatusTone.info,
                ),
                const SizedBox(height: AppSpace.x20),
                if (pending) ...[
                  AppButton(
                    label: 'Approve attendance',
                    onPressed: () => Navigator.of(sheetContext).pop('approve'),
                  ),
                  const SizedBox(height: AppSpace.x10),
                  AppButton(
                    label: 'Reject as Half Day',
                    tone: AppButtonTone.outlinedDanger,
                    onPressed: () => Navigator.of(sheetContext).pop('half_day'),
                  ),
                  const SizedBox(height: AppSpace.x10),
                  AppButton(
                    label: 'Reject as Full Absent',
                    tone: AppButtonTone.outlinedDanger,
                    onPressed: () =>
                        Navigator.of(sheetContext).pop('full_absent'),
                  ),
                  const SizedBox(height: AppSpace.x10),
                ],
                AppButton(
                  label: 'Close',
                  tone: AppButtonTone.quiet,
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        ),
      );
      if (decision == null || !context.mounted) return;
      final result = await api.decideCheckout(reviewId, decision);
      ref.invalidate(homeProvider);
      ref.invalidate(approvalsProvider);
      ref.invalidate(notificationInboxProvider);
      ref.read(toastProvider.notifier).show(_decisionLabel(result));
    } on ApiFailure catch (failure) {
      ref
          .read(toastProvider.notifier)
          .show(failure.message, tone: ToastTone.error);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final time = notification.timestamp?.toLocal();
    final unread = notification.unread;

    return Semantics(
      button: true,
      label: unread ? 'Unread: ${notification.verb}' : notification.verb,
      excludeSemantics: true,
      child: AppCard(
        // Read ones recede: lighter border, no lift.
        borderColor: unread ? AppColors.cardBorder : AppColors.line2,
        shadow: unread,
        padding: EdgeInsets.fromLTRB(18, 16, unread ? 18 : 10, 16),
        onTap: () async {
          final api = ref.read(notificationsApiProvider);
          final route = Uri.tryParse(notification.redirect ?? '');
          final reviewId = route?.path == '/attendance/wfh-checkout-reviews/'
              ? int.tryParse(route?.queryParameters['review'] ?? '')
              : null;
          if (reviewId != null) {
            await _reviewCheckout(context, ref, api, reviewId);
          }
          if (unread) {
            try {
              await api.markRead(notification.id);
              if (context.mounted) {
                ref.invalidate(notificationInboxProvider);
                ref.invalidate(homeProvider);
              }
            } on ApiFailure {
              // Keep navigation working even if marking read fails.
            }
          }
          if (!context.mounted) return;
          final target = resolveNotificationRoute(notification.redirect);
          if (target != null) {
            if (_tabRoots.contains(target)) {
              context.go(target);
            } else {
              context.push(target);
            }
          }
        },
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 6),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: unread ? AppColors.brandStrong : AppColors.readDot,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: AppSpace.x12),
            Expanded(
              child: Text(
                notification.verb,
                style: AppText.body.copyWith(
                  fontSize: 14,
                  height: 1.4,
                  color: unread ? AppColors.ink : AppColors.ink3,
                  fontWeight: unread ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
            if (time != null) ...[
              const SizedBox(width: AppSpace.x10),
              Padding(
                padding: EdgeInsets.only(top: unread ? 0 : 2),
                child: Text(
                  DateFormat(today ? 'HH:mm' : 'd MMM').format(time),
                  style: AppText.mono.copyWith(
                    fontSize: 11,
                    color: AppColors.ink4,
                  ),
                ),
              ),
            ],
            if (!unread) ...[
              const SizedBox(width: AppSpace.x4),
              IconButton(
                tooltip: 'Clear notification',
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
                icon: const Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: AppColors.ink4,
                ),
                onPressed: () async {
                  try {
                    await clearSingleNotification(ref, notification.id);
                  } on ApiFailure catch (e) {
                    if (context.mounted) {
                      ref
                          .read(toastProvider.notifier)
                          .show(e.message, tone: ToastTone.error);
                    }
                  }
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
