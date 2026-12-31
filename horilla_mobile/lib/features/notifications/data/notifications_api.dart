import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../home/data/home_api.dart';
import 'notification_models.dart';

class NotificationsApi {
  NotificationsApi(this._dio);

  final Dio _dio;

  Future<List<AppNotification>> fetchAll() => _fetchList('all');

  Future<List<AppNotification>> fetchUnread() => _fetchList('unread');

  Future<List<AppNotification>> _fetchList(String kind) async {
    try {
      // Note the doubled segment: the route really is
      // /notifications/notifications/list/<type>.
      final response = await _dio.get<dynamic>(
        '/notifications/notifications/list/$kind',
        queryParameters: {'page_size': 50},
      );

      final body = response.data;
      final raw = switch (body) {
        final Map<String, dynamic> map => map['results'],
        final List list => list,
        _ => null,
      };
      if (raw is! List) return const [];

      return raw
          .map(AppNotification.fromJson)
          .whereType<AppNotification>()
          .toList()
        ..sort((a, b) {
          final at = a.timestamp;
          final bt = b.timestamp;
          if (at == null && bt == null) return 0;
          if (at == null) return 1;
          if (bt == null) return -1;
          return bt.compareTo(at);
        });
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> markRead(int id) async {
    try {
      await _dio.post<dynamic>('/notifications/notifications/$id/');
    } on DioException {
      // Deliberately swallowed. Marking one as read is a side effect of
      // opening it; failing that must not stop the navigation or raise an
      // error over something the person did not ask for. The unread badge
      // corrects itself on the next fetch.
    }
  }

  Future<Map<String, dynamic>> checkoutReview(int id) async {
    try {
      final response = await _dio.get<Map<String, dynamic>>(
        '/attendance/wfh-checkout-reviews/$id/',
      );
      return response.data ?? const {};
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<String> decideCheckout(int id, String decision) async {
    try {
      final response = await _dio.post<Map<String, dynamic>>(
        '/attendance/wfh-checkout-reviews/$id/',
        data: {'decision': decision},
      );
      return response.data?['decision'] as String? ?? '';
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.post<dynamic>('/notifications/notifications/bulk-read/');
    } on DioException catch (e) {
      // This one *was* asked for, so it reports.
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> deleteOne(int id) async {
    try {
      await _dio.delete<dynamic>('/notifications/notifications/$id/');
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }

  Future<void> deleteAll() async {
    try {
      await _dio.delete<dynamic>('/notifications/notifications/bulk-delete/');
    } on DioException catch (e) {
      final failure = e.error;
      throw failure is ApiFailure ? failure : const ApiUnknown();
    }
  }
}

final notificationsApiProvider = Provider<NotificationsApi>(
  (ref) => NotificationsApi(ref.watch(apiClientProvider).dio),
);

final notificationInboxProvider = FutureProvider<NotificationInbox>((
  ref,
) async {
  final all = await ref.watch(notificationsApiProvider).fetchAll();
  return NotificationInbox(all: all, now: DateTime.now());
});

/// Marks everything read, then refreshes both this screen and home's badge.
Future<void> markAllNotificationsRead(WidgetRef ref) async {
  await ref.read(notificationsApiProvider).markAllRead();
  ref.invalidate(notificationInboxProvider);
  ref.invalidate(homeProvider);
}

/// Clears all read notifications (after all are read), then refreshes inbox.
Future<void> clearAllNotifications(WidgetRef ref) async {
  await ref.read(notificationsApiProvider).deleteAll();
  ref.invalidate(notificationInboxProvider);
  ref.invalidate(homeProvider);
}

/// Deletes a single notification and refreshes inbox + home badge.
Future<void> clearSingleNotification(WidgetRef ref, int id) async {
  await ref.read(notificationsApiProvider).deleteOne(id);
  ref.invalidate(notificationInboxProvider);
  ref.invalidate(homeProvider);
}

/// Maps a backend notification `redirect` path to a mobile GoRouter path,
/// or null if the path is invalid or handled inline (e.g. WFH checkout review).
String? resolveNotificationRoute(String? redirect) {
  if (redirect == null || redirect.isEmpty) return null;
  final uri = Uri.tryParse(redirect);
  if (uri == null || uri.hasScheme || redirect.startsWith('//')) return null;

  var path = uri.path;
  if (path.isEmpty) return null;
  if (!path.startsWith('/')) path = '/$path';

  if (path == '/' || path == '/home' || path == '/home/') {
    return '/home';
  }
  if (path.startsWith('/attendance/wfh-checkout-reviews')) {
    return null;
  }
  if (path.startsWith('/attendance/office-wfh')) {
    return '/requests/office-wfh';
  }
  if (path.startsWith('/attendance/day-off-work')) {
    return '/requests/day-off-work';
  }
  if (path.startsWith('/attendance/time-review') ||
      path.startsWith('/attendance/web-time-review') ||
      path.startsWith('/web-time-review')) {
    return '/team/time-review';
  }
  if (path.startsWith('/attendance/short-breaks')) {
    return '/requests/short-breaks';
  }
  if (path.startsWith('/attendance/flexible-wfh') ||
      path.startsWith('/attendance/work-from-home')) {
    return '/requests/flexible-wfh';
  }
  if (path.contains('shift-request') ||
      path.contains('work-type-request') ||
      path.contains('rotating-shift') ||
      path.contains('rotating-work-type')) {
    return '/requests/shift-request';
  }
  if (path.startsWith('/attendance/request-') ||
      path.startsWith('/attendance/attendance-overtime-view') ||
      path.startsWith('/attendance/')) {
    return '/time';
  }
  if (path.startsWith('/leave/')) {
    if (path.contains('allocation')) return '/time/leave/allocation';
    if (path.contains('apply') || path.contains('request-creation')) {
      return '/time/leave/apply';
    }
    if (path.contains('approve') || path.contains('approval')) {
      return '/team/approvals';
    }
    return '/time/leave';
  }
  if (path.startsWith('/helpdesk/support')) {
    final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segments.length >= 3) {
      final ticketId = int.tryParse(segments[2]);
      if (ticketId != null && ticketId > 0) {
        return '/requests/helpdesk/$ticketId';
      }
    }
    return '/requests/helpdesk';
  }
  if (path.startsWith('/helpdesk/')) {
    return '/requests/helpdesk';
  }
  if (path.startsWith('/asset/')) {
    return '/requests/asset';
  }
  if (path.startsWith('/payroll/')) {
    if (path.contains('reimburse')) return '/requests/reimburse';
    return '/requests/payslips';
  }
  if (path.startsWith('/pms/') || path.startsWith('/daily-work')) {
    return '/me/performance';
  }
  if (path.startsWith('/project/')) {
    final projectParam = int.tryParse(uri.queryParameters['project'] ?? '');
    if (projectParam != null && projectParam > 0) {
      return '/me/projects/$projectParam';
    }
    return '/me/projects';
  }
  if (path.startsWith('/employee/employee-profile') ||
      path.startsWith('/employee/')) {
    return '/me';
  }
  return null;
}
