import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/auth/session.dart';
import '../../home/data/home_api.dart';
import 'notification_models.dart';
import 'notifications_api.dart';

/// Platform bridge for OS heads-up notification popups and chimes.
abstract class NotificationPlatformAlerts {
  const NotificationPlatformAlerts();

  Future<bool> ensurePermission();

  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
  });

  Future<void> playSound();
}

class MethodChannelNotificationPlatformAlerts
    extends NotificationPlatformAlerts {
  const MethodChannelNotificationPlatformAlerts();

  static const _channel = MethodChannel('com.eqourse.work/notifications');

  @override
  Future<bool> ensurePermission() async {
    try {
      return await _channel.invokeMethod<bool>('ensurePermission') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    try {
      return await _channel.invokeMethod<bool>('showNotification', {
            'id': id,
            'title': title,
            'body': body,
          }) ??
          false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> playSound() async {
    try {
      await _channel.invokeMethod<Object?>('playSound');
    } on PlatformException {
      // Non-fatal.
    } on MissingPluginException {
      // Safe in widget tests and unsupported platforms.
    }
  }
}

final notificationPlatformAlertsProvider = Provider<NotificationPlatformAlerts>(
  (ref) => const MethodChannelNotificationPlatformAlerts(),
);

/// Tracks already-announced notification IDs so genuine new unread items
/// trigger one OS popup + chime without re-alerting on older notifications.
class NotificationAlertTracker {
  NotificationAlertTracker({
    required this.alerts,
    SharedPreferencesAsync? prefs,
  }) : _prefs = prefs ?? SharedPreferencesAsync();

  final NotificationPlatformAlerts alerts;
  final SharedPreferencesAsync _prefs;

  String _keyFor(int userId) => 'horilla.last_seen_notif_id.$userId';

  Future<int?> readLastSeenId(int userId) async {
    try {
      return await _prefs.getInt(_keyFor(userId));
    } catch (_) {
      return null;
    }
  }

  Future<void> writeLastSeenId(int userId, int id) async {
    try {
      await _prefs.setInt(_keyFor(userId), id);
    } catch (_) {
      // Non-fatal.
    }
  }

  /// Evaluates [unread] items for [userId] and fires OS popups/sound for
  /// newly arrived items. On the very first run for [userId], seeds the
  /// high-water mark so historical notifications don't flood the tray.
  Future<List<AppNotification>> processUnread({
    required int userId,
    required List<AppNotification> unread,
  }) async {
    if (unread.isEmpty) {
      final existing = await readLastSeenId(userId);
      if (existing == null) {
        await writeLastSeenId(userId, 0);
      }
      return const [];
    }

    var maxId = 0;
    for (final item in unread) {
      if (item.id > maxId) maxId = item.id;
    }

    final lastSeen = await readLastSeenId(userId);
    if (lastSeen == null) {
      await writeLastSeenId(userId, maxId);
      return const [];
    }

    final fresh =
        unread.where((item) => item.id > lastSeen).toList(growable: false)
          ..sort((a, b) => a.id.compareTo(b.id));

    if (fresh.isEmpty) return const [];

    await writeLastSeenId(userId, maxId);

    var anyDisplayed = false;
    // Cap burst popups to the 3 newest items so catching up stays readable.
    final toShow = fresh.length > 3 ? fresh.sublist(fresh.length - 3) : fresh;
    for (final item in toShow) {
      final shown = await alerts.showNotification(
        id: item.id,
        title: 'eQOURSE Work',
        body: item.verb,
      );
      if (shown) anyDisplayed = true;
    }

    if (!anyDisplayed) {
      await alerts.playSound();
    }

    return fresh;
  }
}

final notificationAlertTrackerProvider = Provider<NotificationAlertTracker>(
  (ref) => NotificationAlertTracker(
    alerts: ref.watch(notificationPlatformAlertsProvider),
  ),
);

/// Foreground notification poller mounted around the app shell.
///
/// Checks `/notifications/notifications/list/unread` on resume and every 30s
/// while signed in so new work alerts pop up with sound on the phone and
/// refresh the unread badge automatically.
class NotificationAlertObserver extends ConsumerStatefulWidget {
  const NotificationAlertObserver({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationAlertObserver> createState() =>
      _NotificationAlertObserverState();
}

class _NotificationAlertObserverState
    extends ConsumerState<NotificationAlertObserver>
    with WidgetsBindingObserver {
  static const pollInterval = Duration(seconds: 30);
  Timer? _timer;
  bool _checking = false;
  int? _permissionRequestedForUser;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scheduleTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkNow());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleTimer();
      _checkNow();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _scheduleTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(pollInterval, (_) => _checkNow());
  }

  Future<void> _checkNow() async {
    if (!mounted || _checking) return;
    final session = ref.read(sessionProvider);
    if (session == null) return;

    _checking = true;
    try {
      final tracker = ref.read(notificationAlertTrackerProvider);
      if (_permissionRequestedForUser != session.user.id) {
        _permissionRequestedForUser = session.user.id;
        await tracker.alerts.ensurePermission();
      }
      final unread = await ref.read(notificationsApiProvider).fetchUnread();
      if (!mounted) return;
      final fresh = await tracker.processUnread(
        userId: session.user.id,
        unread: unread,
      );
      if (fresh.isNotEmpty && mounted) {
        ref.invalidate(homeProvider);
        ref.invalidate(notificationInboxProvider);
      }
    } catch (_) {
      // Transient polling errors must stay silent in background checks.
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (prev, next) {
      if (next != null && prev?.user.id != next.user.id) {
        _checkNow();
      }
    });
    return widget.child;
  }
}
