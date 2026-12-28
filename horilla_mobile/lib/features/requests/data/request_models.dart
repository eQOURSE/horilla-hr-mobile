/// One list, several very different sources.
///
/// The Requests tab shows shift changes, work-type changes, asset requests,
/// reimbursements and attendance corrections together. Server-side these
/// agree on almost nothing: shift and work-type requests carry two booleans
/// (`approved`, `canceled`), reimbursements a `status` string, asset requests
/// an `asset_request_status`, and attendance corrections a pair of
/// `is_validate_request*` flags. Each also names its date differently.
///
/// Normalising here rather than in the widgets means the screen has one shape
/// to render and one place to look when a status reads wrong.
library;

import 'package:intl/intl.dart';

import '../../approvals/data/approval_models.dart';

enum RequestKind {
  shift('Shift change'),
  workType('Work type'),
  shortBreak('Short break'),
  flexibleWfh('Flexible WFH'),
  officeWfh('Office WFH'),
  dayOffWork('Work on day off'),
  asset('Asset'),
  reimbursement('Reimbursement'),
  attendance('Attendance fix');

  const RequestKind(this.label);

  final String label;
}

enum RequestState {
  pending('Pending'),
  approved('Approved'),
  rejected('Rejected'),
  cancelled('Cancelled');

  const RequestState(this.label);

  final String label;

  bool get isOpen => this == RequestState.pending;
}

class WorkRequest {
  const WorkRequest({
    required this.id,
    required this.kind,
    required this.title,
    required this.state,
    this.date,
    this.detail,
  });

  final int id;
  final RequestKind kind;
  final String title;
  final RequestState state;
  final DateTime? date;
  final String? detail;

  // --- adapters, one per source shape -------------------------------------

  /// Shift and work-type requests: two booleans, no status string.
  ///
  /// Order matters. `canceled` wins over `approved`, because a request that
  /// was approved and then cancelled is cancelled -- reading `approved` first
  /// would show it as live.
  static WorkRequest? fromShiftLike(Object? value, RequestKind kind) {
    if (value is! Map<String, dynamic>) return null;

    final title = switch (kind) {
      RequestKind.shift => value['shift_name'],
      _ => value['work_type_name'] ?? value['worktype_name'],
    };

    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: kind,
      title: title is String && title.isNotEmpty ? title : kind.label,
      state: value['canceled'] == true
          ? RequestState.cancelled
          : value['approved'] == true
          ? RequestState.approved
          : RequestState.pending,
      date: _date(value['requested_date']),
      detail: value['previous_shift_name'] is String
          ? 'from ${value['previous_shift_name']}'
          : null,
    );
  }

  static WorkRequest? fromReimbursement(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final title = value['title'];
    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: RequestKind.reimbursement,
      title: title is String && title.isNotEmpty
          ? title
          : RequestKind.reimbursement.label,
      state: _fromStatusString(value['status']),
      date: _date(value['allowance_on']),
    );
  }

  static WorkRequest? fromAssetRequest(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final description = value['description'];
    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: RequestKind.asset,
      title: description is String && description.isNotEmpty
          ? description
          : RequestKind.asset.label,
      // Server-side these are Title-cased ("Requested"), unlike every other
      // status in this API.
      state: _fromStatusString(value['asset_request_status']),
      date: _date(value['asset_request_date']),
    );
  }

  static WorkRequest? fromShortBreak(Object? value) =>
      _fromTimedWindow(value, RequestKind.shortBreak);

  static WorkRequest? fromFlexibleWfh(Object? value) =>
      _fromTimedWindow(value, RequestKind.flexibleWfh);

  static WorkRequest? _fromTimedWindow(Object? value, RequestKind kind) {
    if (value is! Map<String, dynamic>) return null;
    final start = _date(value['starts_at'])?.toLocal();
    final end = _date(value['ends_at'])?.toLocal();
    final reason = value['reason']?.toString().trim();
    final fmt = DateFormat('d MMM, h:mm a');
    final endFmt = DateFormat('h:mm a');
    final title = (start != null && end != null)
        ? (start.year == end.year &&
                  start.month == end.month &&
                  start.day == end.day
              ? '${fmt.format(start)}–${endFmt.format(end)}'
              : '${fmt.format(start)} – ${fmt.format(end)}')
        : kind.label;
    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: kind,
      title: title,
      state: _fromStatusString(value['status']),
      date: start,
      detail: reason != null && reason.isNotEmpty ? reason : null,
    );
  }

  static WorkRequest? fromOfficeWfh(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final start = _date(value['requested_date']);
    final end = _date(value['requested_till']);
    final fmt = DateFormat('d MMM');
    final title = start != null
        ? (end == null ||
                  (start.year == end.year &&
                      start.month == end.month &&
                      start.day == end.day)
              ? fmt.format(start)
              : '${fmt.format(start)} – ${fmt.format(end)}')
        : RequestKind.officeWfh.label;
    final desc = value['description']?.toString().trim();
    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: RequestKind.officeWfh,
      title: title,
      state: value['canceled'] == true
          ? RequestState.rejected
          : value['approved'] == true
          ? RequestState.approved
          : RequestState.pending,
      date: start,
      detail: desc != null && desc.isNotEmpty ? desc : null,
    );
  }

  static WorkRequest? fromDayOffWork(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final day = _date(value['day']);
    final portionLabel = value['portion_label']?.toString().trim();
    final portion = portionLabel != null && portionLabel.isNotEmpty
        ? portionLabel
        : (value['portion'] == 'full' ? 'Full day' : 'Half day');
    final startsAt = value['starts_at']?.toString();
    final endsAt = value['ends_at']?.toString();
    final window =
        (startsAt != null &&
            startsAt.length >= 5 &&
            endsAt != null &&
            endsAt.length >= 5)
        ? '${startsAt.substring(0, 5)}–${endsAt.substring(0, 5)}'
        : null;
    final dateText = day != null ? DateFormat('EEE, d MMM').format(day) : null;
    final titleParts = [?dateText, portion, ?window];
    final reason = value['reason']?.toString().trim();
    final credited = value['leave_credited_at'] != null;
    final detailParts = [
      if (credited) '+1 Casual Leave credited',
      if (reason != null && reason.isNotEmpty) reason,
    ];
    return WorkRequest(
      id: value['id'] is int ? value['id'] as int : 0,
      kind: RequestKind.dayOffWork,
      title: titleParts.isEmpty
          ? RequestKind.dayOffWork.label
          : titleParts.join(' · '),
      state: _fromStatusString(value['status']),
      date: day,
      detail: detailParts.isNotEmpty ? detailParts.join(' · ') : null,
    );
  }

  static RequestState _fromStatusString(Object? value) {
    final text = value is String ? value.toLowerCase() : '';
    return switch (text) {
      'approved' => RequestState.approved,
      'rejected' => RequestState.rejected,
      'cancelled' || 'canceled' => RequestState.cancelled,
      _ => RequestState.pending,
    };
  }

  static DateTime? _date(Object? value) =>
      value is String ? DateTime.tryParse(value) : null;
}

/// Everything the Requests tab shows, already merged and ordered.
class RequestInbox {
  const RequestInbox({required this.requests, this.pendingReviews = const []});

  final List<WorkRequest> requests;
  final List<ApprovalItem> pendingReviews;

  static const empty = RequestInbox(requests: []);

  List<WorkRequest> get open => requests.where((r) => r.state.isOpen).toList();

  List<WorkRequest> get closed =>
      requests.where((r) => !r.state.isOpen).toList();
}

// --- lookups the create screens pick from --------------------------------

/// A shift or work type an employee can request.
class RequestOption {
  const RequestOption({required this.id, required this.name});

  final int id;
  final String name;

  static RequestOption? fromShift(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final name = value['employee_shift'];
    final id = value['id'];
    if (id is! int || name is! String || name.isEmpty) return null;
    return RequestOption(id: id, name: name);
  }

  static RequestOption? fromWorkType(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final name = value['work_type'];
    final id = value['id'];
    if (id is! int || name is! String || name.isEmpty) return null;
    return RequestOption(id: id, name: name);
  }
}

/// An asset category, with how many are actually available -- shown so a
/// request for something with none in stock is a choice made knowingly.
class AssetCategoryOption {
  const AssetCategoryOption({
    required this.id,
    required this.name,
    required this.available,
  });

  final int id;
  final String name;
  final int available;

  static AssetCategoryOption? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    final name = value['asset_category_name'];
    if (id is! int || name is! String || name.isEmpty) return null;
    final count = value['asset_count'];
    return AssetCategoryOption(
      id: id,
      name: name,
      available: count is int ? count : 0,
    );
  }
}

// --- what the create screens send -----------------------------------------

/// A shift-change or work-type-change request.
///
/// Same shape server-side down to the field names -- `shift_id` /
/// `previous_shift_id` for one kind, `work_type_id` / `previous_work_type_id`
/// for the other -- which is why one class with a `forShift` flag covers
/// both instead of two near-identical ones.
class ShiftOrWorkTypeRequest {
  const ShiftOrWorkTypeRequest({
    required this.forShift,
    required this.requestedId,
    required this.previousId,
    required this.requestedDate,
    this.requestedTill,
    required this.reason,
  });

  final bool forShift;
  final int requestedId;
  final int? previousId;
  final DateTime requestedDate;
  final DateTime? requestedTill;
  final String reason;

  String get path =>
      forShift ? '/base/shift-requests/' : '/base/worktype-requests/';

  // employeeId is a parameter, not a field: the server only auto-fills it
  // for employees without add-permission on the request, so a manager or
  // HR user submitting for themselves must send it explicitly or the
  // request is created with employee_id null. Same pattern as
  // LeaveApplication.toJson in leave_models.dart.
  Map<String, dynamic> toJson(int employeeId) => {
    'employee_id': employeeId,
    if (forShift) ...{
      'shift_id': requestedId,
      if (previousId != null) 'previous_shift_id': previousId,
    } else ...{
      'work_type_id': requestedId,
      if (previousId != null) 'previous_work_type_id': previousId,
    },
    'requested_date': _isoDate(requestedDate),
    if (requestedTill != null) 'requested_till': _isoDate(requestedTill!),
    'description': reason,
  };
}

/// `2026-10-24`, the date shape every request endpoint here expects.
String _isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

/// A request for company-owned equipment.
class AssetRequestDraft {
  const AssetRequestDraft({required this.categoryId, required this.reason});

  final int categoryId;
  final String reason;

  // requested_employee_id, not employee_id -- the asset-request endpoint
  // names its subject differently from every other request type here.
  Map<String, dynamic> toJson(int employeeId) => {
    'asset_category_id': categoryId,
    'requested_employee_id': employeeId,
    'description': reason,
  };
}

/// An expense claim with optional receipt image or PDF attachment.
class ReimbursementDraft {
  const ReimbursementDraft({
    required this.title,
    required this.amount,
    required this.incurredOn,
    this.attachmentPath,
  });

  final String title;
  final double amount;
  final DateTime incurredOn;
  final String? attachmentPath;

  // `type`, `badge_id` and `employee_full_name` are required by the
  // serializer's validation despite being derived server-side from
  // employee_id -- confirmed live: any non-blank placeholder for the
  // latter two passes validation and is overwritten in the response with
  // the real employee's badge id and name, so what's sent here is
  // discarded rather than stored.
  Map<String, dynamic> toJson(int employeeId) => {
    'title': title,
    'employee_id': employeeId,
    'amount': amount,
    'allowance_on': _isoDate(incurredOn),
    'type': 'reimbursement',
    'badge_id': '-',
    'employee_full_name': '-',
  };
}
