import 'package:dio/dio.dart';
import 'package:eqourse_work/features/notifications/data/notification_alerts.dart';
import 'package:eqourse_work/features/notifications/data/notification_models.dart';
import 'package:eqourse_work/features/notifications/data/notifications_api.dart';
import 'package:eqourse_work/features/notifications/ui/notifications_screen.dart';
import 'package:eqourse_work/shared/widgets/toast.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

class _FakePlatformAlerts extends NotificationPlatformAlerts {
  final shown = <({int id, String title, String body})>[];
  int soundPlays = 0;
  bool allowPopup = true;

  @override
  Future<bool> ensurePermission() async => allowPopup;

  @override
  Future<bool> showNotification({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!allowPopup) return false;
    shown.add((id: id, title: title, body: body));
    return true;
  }

  @override
  Future<void> playSound() async {
    soundPlays++;
  }
}

class _StubNotificationsApi extends NotificationsApi {
  _StubNotificationsApi(this._items) : super(Dio());

  List<AppNotification> _items;
  int markAllCalls = 0;
  int deleteAllCalls = 0;
  final deletedIds = <int>[];

  @override
  Future<List<AppNotification>> fetchAll() async => _items;

  @override
  Future<void> markAllRead() async {
    markAllCalls++;
    _items = _items
        .map(
          (n) => AppNotification(
            id: n.id,
            verb: n.verb,
            unread: false,
            timestamp: n.timestamp,
            redirect: n.redirect,
          ),
        )
        .toList();
  }

  @override
  Future<void> deleteOne(int id) async {
    deletedIds.add(id);
    _items = _items.where((n) => n.id != id).toList();
  }

  @override
  Future<void> deleteAll() async {
    deleteAllCalls++;
    _items = const [];
  }
}

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  group('NotificationAlertTracker', () {
    test(
      'seeds baseline first, then pops and plays chime on fresh items',
      () async {
        final alerts = _FakePlatformAlerts();
        final tracker = NotificationAlertTracker(
          alerts: alerts,
          prefs: SharedPreferencesAsync(),
        );

        final initial = [
          AppNotification(id: 10, verb: 'Old alert', unread: true),
        ];
        expect(
          await tracker.processUnread(userId: 5, unread: initial),
          isEmpty,
        );
        expect(alerts.shown, isEmpty);

        final updated = [
          AppNotification(id: 10, verb: 'Old alert', unread: true),
          AppNotification(
            id: 11,
            verb: 'Kartik approved your leave.',
            unread: true,
          ),
        ];
        final fresh = await tracker.processUnread(userId: 5, unread: updated);
        expect(fresh.map((e) => e.id), [11]);
        expect(alerts.shown.length, 1);
        expect(alerts.shown.first.body, 'Kartik approved your leave.');
        expect(alerts.soundPlays, 0);

        // Re-processing same IDs does not alert twice.
        expect(
          await tracker.processUnread(userId: 5, unread: updated),
          isEmpty,
        );
        expect(alerts.shown.length, 1);
      },
    );

    test(
      'falls back to in-app sound if OS notification popup is declined',
      () async {
        final alerts = _FakePlatformAlerts()..allowPopup = false;
        final tracker = NotificationAlertTracker(
          alerts: alerts,
          prefs: SharedPreferencesAsync(),
        );

        await tracker.processUnread(userId: 9, unread: const []);
        await tracker.processUnread(
          userId: 9,
          unread: [
            AppNotification(id: 21, verb: 'New ticket reply', unread: true),
          ],
        );
        expect(alerts.shown, isEmpty);
        expect(alerts.soundPlays, 1);
      },
    );
  });

  group('NotificationsScreen clear read flow', () {
    testWidgets(
      'Mark read switches to Clear all when all notifications are read',
      (tester) async {
        final api = _StubNotificationsApi([
          AppNotification(
            id: 1,
            verb: 'Leave approved by Kartik',
            unread: true,
            timestamp: DateTime(2026, 12, 19, 10, 0),
          ),
          AppNotification(
            id: 2,
            verb: 'Payslip ready for December',
            unread: false,
            timestamp: DateTime(2026, 12, 18, 16, 0),
          ),
        ]);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [notificationsApiProvider.overrideWithValue(api)],
            child: const MaterialApp(
              home: ToastHost(child: NotificationsScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Initially 1 unread -> Mark read is visible, and only the read item has Clear button.
        expect(find.text('Mark read'), findsOneWidget);
        expect(find.byTooltip('Clear notification'), findsOneWidget);

        await tester.tap(find.text('Mark read'));
        await tester.pumpAndSettle();
        expect(api.markAllCalls, 1);

        // Now all are read -> TopBar transitions to Clear all.
        expect(find.text('Clear all'), findsOneWidget);
        await tester.tap(find.text('Clear all'));
        await tester.pumpAndSettle();

        expect(api.deleteAllCalls, 1);
        expect(find.text('NOTHING NEW'), findsOneWidget);
      },
    );
  });
}
