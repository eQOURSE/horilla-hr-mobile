/// Models for the Performance (PMS) module: Objectives/OKRs, Key Results,
/// Comments, 360° Feedback, and 1-on-1 Meetings.
library;

int? _asInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

String _asString(dynamic value, [String fallback = '']) {
  if (value is String) return value.trim();
  if (value != null) return value.toString().trim();
  return fallback;
}

DateTime? _asDate(dynamic value) {
  if (value is! String || value.trim().isEmpty) return null;
  return DateTime.tryParse(value.trim());
}

String _extractEmployeeName(dynamic raw) {
  if (raw is Map<String, dynamic>) {
    final full = _asString(raw['get_full_name']);
    if (full.isNotEmpty) return full;
    final first = _asString(raw['employee_first_name']);
    final last = _asString(raw['employee_last_name']);
    final joined = [first, last].where((s) => s.isNotEmpty).join(' ');
    if (joined.isNotEmpty) return joined;
  }
  return '';
}

List<String> _extractEmployeeNames(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .map(_extractEmployeeName)
      .where((name) => name.isNotEmpty)
      .toList(growable: false);
}

class EmployeeObjectiveItem {
  const EmployeeObjectiveItem({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.progressPercentage,
    this.employeeName = '',
    this.startDate,
    this.endDate,
    this.archive = false,
  });

  final int id;
  final String title;
  final String description;
  final String status;
  final int progressPercentage;
  final String employeeName;
  final DateTime? startDate;
  final DateTime? endDate;
  final bool archive;

  static EmployeeObjectiveItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;

    final objTitle = raw['objective_id'] is Map<String, dynamic>
        ? _asString((raw['objective_id'] as Map<String, dynamic>)['title'])
        : '';
    final directTitle = _asString(raw['objective']);
    final title = directTitle.isNotEmpty
        ? directTitle
        : (objTitle.isNotEmpty ? objTitle : 'Objective #$id');

    return EmployeeObjectiveItem(
      id: id,
      title: title,
      description: _asString(raw['objective_description']),
      status: _asString(raw['status'], 'Not Started'),
      progressPercentage: (_asInt(raw['progress_percentage']) ?? 0).clamp(
        0,
        100,
      ),
      employeeName: _extractEmployeeName(raw['employee_id']),
      startDate: _asDate(raw['start_date']),
      endDate: _asDate(raw['end_date']),
      archive: raw['archive'] == true,
    );
  }
}

class EmployeeKeyResultItem {
  const EmployeeKeyResultItem({
    required this.id,
    required this.title,
    required this.description,
    required this.progressType,
    required this.status,
    required this.startValue,
    required this.currentValue,
    required this.targetValue,
    required this.progressPercentage,
    this.startDate,
    this.endDate,
  });

  final int id;
  final String title;
  final String description;
  final String progressType;
  final String status;
  final int startValue;
  final int currentValue;
  final int targetValue;
  final int progressPercentage;
  final DateTime? startDate;
  final DateTime? endDate;

  String get unitLabel => progressType.isEmpty ? '%' : progressType;

  static EmployeeKeyResultItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;

    final nestedTitle = raw['key_result_id'] is Map<String, dynamic>
        ? _asString((raw['key_result_id'] as Map<String, dynamic>)['title'])
        : '';
    final directTitle = _asString(raw['key_result']);
    final title = directTitle.isNotEmpty
        ? directTitle
        : (nestedTitle.isNotEmpty ? nestedTitle : 'Key Result #$id');

    return EmployeeKeyResultItem(
      id: id,
      title: title,
      description: _asString(raw['key_result_description']),
      progressType: _asString(raw['progress_type'], '%'),
      status: _asString(raw['status'], 'Not Started'),
      startValue: _asInt(raw['start_value']) ?? 0,
      currentValue: _asInt(raw['current_value']) ?? 0,
      targetValue: _asInt(raw['target_value']) ?? 100,
      progressPercentage: (_asInt(raw['progress_percentage']) ?? 0).clamp(
        0,
        100,
      ),
      startDate: _asDate(raw['start_date']),
      endDate: _asDate(raw['end_date']),
    );
  }
}

class ObjectiveCommentItem {
  const ObjectiveCommentItem({
    required this.id,
    required this.comment,
    this.authorName = '',
    this.createdAt,
  });

  final int id;
  final String comment;
  final String authorName;
  final DateTime? createdAt;

  static ObjectiveCommentItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    final text = _asString(raw['comment']);
    if (id == null || text.isEmpty) return null;

    return ObjectiveCommentItem(
      id: id,
      comment: text,
      authorName: _extractEmployeeName(raw['employee_id']),
      createdAt: _asDate(raw['created_at']),
    );
  }
}

class FeedbackItem {
  const FeedbackItem({
    required this.id,
    required this.reviewCycle,
    required this.status,
    this.startDate,
    this.endDate,
    this.employeeName = '',
    this.managerName = '',
    this.questionTemplateId,
    this.questionTemplateTitle = '',
    this.archive = false,
  });

  final int id;
  final String reviewCycle;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final String employeeName;
  final String managerName;
  final int? questionTemplateId;
  final String questionTemplateTitle;
  final bool archive;

  bool get isClosed => status.toLowerCase() == 'closed';

  static FeedbackItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;

    final qt = raw['question_template_id'];
    final qtId = qt is Map<String, dynamic> ? _asInt(qt['id']) : _asInt(qt);
    final qtTitle = qt is Map<String, dynamic>
        ? _asString(qt['question_template'])
        : '';

    return FeedbackItem(
      id: id,
      reviewCycle: _asString(raw['review_cycle'], 'Feedback #$id'),
      status: _asString(raw['status'], 'Not Started'),
      startDate: _asDate(raw['start_date']),
      endDate: _asDate(raw['end_date']),
      employeeName: _extractEmployeeName(raw['employee_id']),
      managerName: _extractEmployeeName(raw['manager_id']),
      questionTemplateId: qtId,
      questionTemplateTitle: qtTitle,
      archive: raw['archive'] == true,
    );
  }
}

class FeedbackQuestionItem {
  const FeedbackQuestionItem({
    required this.id,
    required this.question,
    this.questionType = 'text',
  });

  final int id;
  final String question;
  final String questionType;

  static FeedbackQuestionItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    final text = _asString(raw['question']);
    if (id == null || text.isEmpty) return null;

    return FeedbackQuestionItem(
      id: id,
      question: text,
      questionType: _asString(raw['question_type'], 'text'),
    );
  }
}

class FeedbackAnswerItem {
  const FeedbackAnswerItem({
    required this.id,
    required this.questionId,
    required this.answerText,
    this.questionText = '',
    this.employeeName = '',
  });

  final int id;
  final int questionId;
  final String answerText;
  final String questionText;
  final String employeeName;

  static FeedbackAnswerItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;

    final q = raw['question_id'];
    final qId = q is Map<String, dynamic> ? _asInt(q['id']) : _asInt(q);
    final qText = q is Map<String, dynamic> ? _asString(q['question']) : '';

    final rawAnswer = raw['answer'];
    final answerText = rawAnswer is Map<String, dynamic>
        ? _asString(rawAnswer['answer'] ?? rawAnswer['text'] ?? rawAnswer)
        : _asString(rawAnswer);

    return FeedbackAnswerItem(
      id: id,
      questionId: qId ?? 0,
      answerText: answerText,
      questionText: qText,
      employeeName: _extractEmployeeName(raw['employee_id']),
    );
  }
}

class FeedbackDetailData {
  const FeedbackDetailData({required this.questions, required this.answers});

  final List<FeedbackQuestionItem> questions;
  final List<FeedbackAnswerItem> answers;
}

class MeetingItem {
  const MeetingItem({
    required this.id,
    required this.title,
    this.date,
    this.managers = const [],
    this.employees = const [],
    this.response = '',
    this.showResponse = false,
    this.questionTemplateTitle = '',
  });

  final int id;
  final String title;
  final DateTime? date;
  final List<String> managers;
  final List<String> employees;
  final String response;
  final bool showResponse;
  final String questionTemplateTitle;

  bool get isUpcoming => date != null && date!.isAfter(DateTime.now());

  static MeetingItem? fromJson(dynamic raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;

    final qt = raw['question_template'];
    final qtTitle = qt is Map<String, dynamic>
        ? _asString(qt['question_template'])
        : '';

    return MeetingItem(
      id: id,
      title: _asString(raw['title'], 'Meeting #$id'),
      date: _asDate(raw['date']),
      managers: _extractEmployeeNames(raw['manager']),
      employees: _extractEmployeeNames(raw['employee_id']),
      response: _asString(raw['response']),
      showResponse: raw['show_response'] == true,
      questionTemplateTitle: qtTitle,
    );
  }
}

class DailyWorkPerson {
  const DailyWorkPerson({required this.id, required this.name});

  final int id;
  final String name;

  static DailyWorkPerson? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    final name = _asString(raw['name']);
    if (id == null || name.isEmpty) return null;
    return DailyWorkPerson(id: id, name: name);
  }
}

class DailyWorkTaskItem {
  const DailyWorkTaskItem({
    required this.id,
    required this.segment,
    required this.segmentLabel,
    required this.summary,
    required this.status,
    required this.statusLabel,
    required this.effectiveStatus,
    this.day,
    this.reason = '',
    this.assignedByName = '',
    this.blockedByName,
    this.blockerNote = '',
    this.blockerCleared = false,
    this.decision = '',
    this.reviewNote = '',
    this.employeeName = '',
  });

  final int id;
  final String segment;
  final String segmentLabel;
  final String summary;
  final String status;
  final String statusLabel;
  final String effectiveStatus;
  final String? day;
  final String reason;
  final String assignedByName;
  final String? blockedByName;
  final String blockerNote;
  final bool blockerCleared;
  final String decision;
  final String reviewNote;
  final String employeeName;

  static DailyWorkTaskItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    return DailyWorkTaskItem(
      id: id,
      segment: _asString(raw['segment'], 'eqourse'),
      segmentLabel: _asString(raw['segment_label'], 'eQOURSE'),
      summary: _asString(raw['summary']),
      status: _asString(raw['status'], 'ongoing'),
      statusLabel: _asString(raw['status_label'], 'On going'),
      effectiveStatus: _asString(raw['effective_status'], 'On going'),
      day: raw['day'] is String ? raw['day'] as String : null,
      reason: _asString(raw['reason']),
      assignedByName: _asString(raw['assigned_by_name']),
      blockedByName: raw['blocked_by_name'] is String
          ? (raw['blocked_by_name'] as String).trim()
          : null,
      blockerNote: _asString(raw['blocker_note']),
      blockerCleared: raw['blocker_cleared_at'] != null,
      decision: _asString(raw['decision']),
      reviewNote: _asString(raw['review_note']),
      employeeName: _asString(raw['employee_name']),
    );
  }
}

class DailyWorkHistoryItem {
  const DailyWorkHistoryItem({
    required this.id,
    required this.day,
    this.rating,
    this.ratingLabel,
    this.taskCount = 0,
    this.reviewCount = 0,
  });

  final int id;
  final String day;
  final int? rating;
  final String? ratingLabel;
  final int taskCount;
  final int reviewCount;

  static DailyWorkHistoryItem? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    final day = _asString(raw['day']);
    if (id == null || day.isEmpty) return null;
    return DailyWorkHistoryItem(
      id: id,
      day: day,
      rating: _asInt(raw['rating']),
      ratingLabel: raw['rating_label'] is String
          ? raw['rating_label'] as String
          : null,
      taskCount: _asInt(raw['task_count']) ?? 0,
      reviewCount: _asInt(raw['review_count']) ?? 0,
    );
  }
}

class DailyWorkTeamReport {
  const DailyWorkTeamReport({
    required this.id,
    required this.employeeId,
    required this.employeeName,
    required this.canRate,
    required this.taskTotal,
    required this.completedTasks,
    this.rating,
    this.ratingLabel,
    this.managerRemarks = '',
    this.tasks = const [],
  });

  final int id;
  final int employeeId;
  final String employeeName;
  final bool canRate;
  final int taskTotal;
  final int completedTasks;
  final int? rating;
  final String? ratingLabel;
  final String managerRemarks;
  final List<DailyWorkTaskItem> tasks;

  static DailyWorkTeamReport? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    final employeeId = _asInt(raw['employee_id']) ?? 0;
    if (id == null) return null;
    final rawTasks = raw['tasks'];
    return DailyWorkTeamReport(
      id: id,
      employeeId: employeeId,
      employeeName: _asString(raw['employee_name'], 'Employee'),
      canRate: raw['can_rate'] == true,
      taskTotal: _asInt(raw['task_total']) ?? 0,
      completedTasks: _asInt(raw['completed_tasks']) ?? 0,
      rating: _asInt(raw['rating']),
      ratingLabel: raw['rating_label'] is String
          ? raw['rating_label'] as String
          : null,
      managerRemarks: _asString(raw['manager_remarks']),
      tasks: rawTasks is List
          ? rawTasks
                .map(DailyWorkTaskItem.fromJson)
                .whereType<DailyWorkTaskItem>()
                .toList(growable: false)
          : const [],
    );
  }
}

class DailyWorkOverview {
  const DailyWorkOverview({
    required this.day,
    required this.selfId,
    required this.canReviewTeam,
    required this.segments,
    required this.statuses,
    required this.people,
    required this.document,
    required this.completedTasks,
    required this.totalTasks,
    this.rating,
    this.ratingLabel,
    this.managerRemarks = '',
    this.ratedByName,
    this.tasks = const [],
    this.history = const [],
    this.unfinished = const [],
    this.toReview = const [],
    this.blockers = const [],
    this.teamReports = const [],
  });

  final String day;
  final int selfId;
  final bool canReviewTeam;
  final Map<String, String> segments;
  final Map<String, String> statuses;
  final List<DailyWorkPerson> people;
  final String document;
  final int completedTasks;
  final int totalTasks;
  final int? rating;
  final String? ratingLabel;
  final String managerRemarks;
  final String? ratedByName;
  final List<DailyWorkTaskItem> tasks;
  final List<DailyWorkHistoryItem> history;
  final List<DailyWorkTaskItem> unfinished;
  final List<DailyWorkTaskItem> toReview;
  final List<DailyWorkTaskItem> blockers;
  final List<DailyWorkTeamReport> teamReports;

  static DailyWorkOverview? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final day = _asString(raw['day']);
    if (day.isEmpty) return null;

    Map<String, String> mapOf(Object? src, Map<String, String> fallback) {
      if (src is! Map || src.isEmpty) return fallback;
      return src.map((k, v) => MapEntry('$k', '$v'));
    }

    List<DailyWorkTaskItem> parseTasks(Object? src) => src is List
        ? src
              .map(DailyWorkTaskItem.fromJson)
              .whereType<DailyWorkTaskItem>()
              .toList(growable: false)
        : const [];

    final progress = raw['progress'] is Map ? raw['progress'] as Map : const {};
    final report = raw['report'] is Map ? raw['report'] as Map : const {};
    final actions = raw['actions'] is Map ? raw['actions'] as Map : const {};

    return DailyWorkOverview(
      day: day,
      selfId: _asInt(raw['self_id']) ?? 0,
      canReviewTeam: raw['can_review_team'] == true,
      segments: mapOf(raw['segments'], const {
        'eqourse': 'eQOURSE',
        'tutrain': 'Tutrain',
        'eqourseplus': 'eQOURSEPlus',
        'other': 'Other',
      }),
      statuses: mapOf(raw['statuses'], const {
        'completed': 'Completed',
        'ongoing': 'On going',
        'pending': 'Pending',
        'on_hold': 'On hold',
        'not_completed': 'Not completed',
      }),
      people: raw['people'] is List
          ? (raw['people'] as List)
                .map(DailyWorkPerson.fromJson)
                .whereType<DailyWorkPerson>()
                .toList(growable: false)
          : const [],
      document: _asString(raw['document']),
      completedTasks: _asInt(progress['completed']) ?? 0,
      totalTasks: _asInt(progress['total']) ?? 0,
      rating: _asInt(report['rating']),
      ratingLabel: report['rating_label'] is String
          ? report['rating_label'] as String
          : null,
      managerRemarks: _asString(report['manager_remarks']),
      ratedByName: report['rated_by_name'] is String
          ? report['rated_by_name'] as String
          : null,
      tasks: parseTasks(raw['tasks']),
      history: raw['history'] is List
          ? (raw['history'] as List)
                .map(DailyWorkHistoryItem.fromJson)
                .whereType<DailyWorkHistoryItem>()
                .toList(growable: false)
          : const [],
      unfinished: parseTasks(actions['unfinished']),
      toReview: parseTasks(actions['to_review']),
      blockers: parseTasks(actions['blockers']),
      teamReports: actions['team_reports'] is List
          ? (actions['team_reports'] as List)
                .map(DailyWorkTeamReport.fromJson)
                .whereType<DailyWorkTeamReport>()
                .toList(growable: false)
          : const [],
    );
  }
}

class PerformanceOverview {
  const PerformanceOverview({
    required this.objectives,
    required this.feedbacks,
    required this.meetings,
    this.dailyWork,
    this.unavailableSections = const {},
  });

  final List<EmployeeObjectiveItem> objectives;
  final List<FeedbackItem> feedbacks;
  final List<MeetingItem> meetings;
  final DailyWorkOverview? dailyWork;
  final Set<String> unavailableSections;

  List<EmployeeObjectiveItem> get activeObjectives =>
      objectives.where((o) => !o.archive).toList(growable: false);

  List<FeedbackItem> get activeFeedbacks =>
      feedbacks.where((f) => !f.archive).toList(growable: false);

  int get averageProgress {
    final list = activeObjectives;
    if (list.isEmpty) return 0;
    final sum = list.fold<int>(0, (acc, o) => acc + o.progressPercentage);
    return (sum / list.length).round();
  }

  int get onTrackCount =>
      activeObjectives.where((o) => o.status == 'On Track').length;

  int get pendingFeedbackCount =>
      activeFeedbacks.where((f) => !f.isClosed).length;

  int get upcomingMeetingsCount => meetings.where((m) => m.isUpcoming).length;
}

class DailyWorkReviewEntry {
  const DailyWorkReviewEntry({
    required this.reviewer,
    required this.role,
    required this.rating,
    this.ratingLabel = '',
    this.feedback = '',
    this.recordedAt,
  });

  final String reviewer;
  final String role;
  final int rating;
  final String ratingLabel;
  final String feedback;
  final DateTime? recordedAt;

  static DailyWorkReviewEntry? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final rating = _asInt(raw['rating']);
    if (rating == null) return null;
    return DailyWorkReviewEntry(
      reviewer: _asString(raw['reviewer'], 'Reviewer'),
      role: _asString(raw['role'], 'Manager'),
      rating: rating,
      ratingLabel: _asString(raw['rating_label']),
      feedback: _asString(raw['feedback']),
      recordedAt: _asDate(raw['recorded_at']),
    );
  }
}

class DailyWorkReportCardDay {
  const DailyWorkReportCardDay({
    required this.id,
    required this.day,
    required this.complete,
    required this.pending,
    required this.percent,
    this.score,
    this.document = '',
    this.reviews = const [],
    this.tasks = const [],
  });

  final int id;
  final String day;
  final int complete;
  final int pending;
  final int percent;
  final double? score;
  final String document;
  final List<DailyWorkReviewEntry> reviews;
  final List<DailyWorkTaskItem> tasks;

  static DailyWorkReportCardDay? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['id']);
    final day = _asString(raw['day']);
    if (id == null || day.isEmpty) return null;
    final rawScore = raw['score'];
    return DailyWorkReportCardDay(
      id: id,
      day: day,
      complete: _asInt(raw['complete']) ?? 0,
      pending: _asInt(raw['pending']) ?? 0,
      percent: (_asInt(raw['percent']) ?? 0).clamp(0, 100),
      score: rawScore is num ? rawScore.toDouble() : null,
      document: _asString(raw['document']),
      reviews: raw['reviews'] is List
          ? (raw['reviews'] as List)
                .map(DailyWorkReviewEntry.fromJson)
                .whereType<DailyWorkReviewEntry>()
                .toList(growable: false)
          : const [],
      tasks: raw['tasks'] is List
          ? (raw['tasks'] as List)
                .map(DailyWorkTaskItem.fromJson)
                .whereType<DailyWorkTaskItem>()
                .toList(growable: false)
          : const [],
    );
  }
}

class DailyWorkReportCardSummary {
  const DailyWorkReportCardSummary({
    required this.days,
    required this.total,
    required this.complete,
    required this.pending,
    required this.reviews,
    required this.ratedDays,
    this.average,
  });

  final int days;
  final int total;
  final int complete;
  final int pending;
  final int reviews;
  final int ratedDays;
  final double? average;

  static DailyWorkReportCardSummary fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) {
      return const DailyWorkReportCardSummary(
        days: 0,
        total: 0,
        complete: 0,
        pending: 0,
        reviews: 0,
        ratedDays: 0,
      );
    }
    final avg = raw['average'];
    return DailyWorkReportCardSummary(
      days: _asInt(raw['days']) ?? 0,
      total: _asInt(raw['total']) ?? 0,
      complete: _asInt(raw['complete']) ?? 0,
      pending: _asInt(raw['pending']) ?? 0,
      reviews: _asInt(raw['reviews']) ?? 0,
      ratedDays: _asInt(raw['rated_days']) ?? 0,
      average: avg is num ? avg.toDouble() : null,
    );
  }
}

class DailyWorkLeaderboardRow {
  const DailyWorkLeaderboardRow({
    required this.employeeId,
    required this.employeeName,
    required this.average,
    required this.ratedDays,
    required this.complete,
    required this.pending,
  });

  final int employeeId;
  final String employeeName;
  final double average;
  final int ratedDays;
  final int complete;
  final int pending;

  static DailyWorkLeaderboardRow? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final id = _asInt(raw['employee_id']);
    final avg = raw['average'];
    if (id == null || avg is! num) return null;
    return DailyWorkLeaderboardRow(
      employeeId: id,
      employeeName: _asString(raw['employee_name'], 'Employee'),
      average: avg.toDouble(),
      ratedDays: _asInt(raw['rated_days']) ?? 0,
      complete: _asInt(raw['complete']) ?? 0,
      pending: _asInt(raw['pending']) ?? 0,
    );
  }
}

class DailyWorkTeamSummaryRow {
  const DailyWorkTeamSummaryRow({
    required this.name,
    required this.complete,
    required this.pending,
    required this.total,
    required this.ratedDays,
    this.average,
  });

  final String name;
  final int complete;
  final int pending;
  final int total;
  final int ratedDays;
  final double? average;

  static DailyWorkTeamSummaryRow? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final avg = raw['average'];
    return DailyWorkTeamSummaryRow(
      name: _asString(raw['name'], 'Team'),
      complete: _asInt(raw['complete']) ?? 0,
      pending: _asInt(raw['pending']) ?? 0,
      total: _asInt(raw['total']) ?? 0,
      ratedDays: _asInt(raw['rated_days']) ?? 0,
      average: avg is num ? avg.toDouble() : null,
    );
  }
}

class DailyWorkReportCardsData {
  const DailyWorkReportCardsData({
    required this.period,
    required this.start,
    required this.end,
    required this.companyAccess,
    required this.groupLabel,
    required this.subject,
    required this.summary,
    this.people = const [],
    this.cards = const [],
    this.leaderboard = const [],
    this.teams = const [],
  });

  final String period;
  final String start;
  final String end;
  final bool companyAccess;
  final String groupLabel;
  final DailyWorkPerson subject;
  final List<DailyWorkPerson> people;
  final DailyWorkReportCardSummary summary;
  final List<DailyWorkReportCardDay> cards;
  final List<DailyWorkLeaderboardRow> leaderboard;
  final List<DailyWorkTeamSummaryRow> teams;

  static DailyWorkReportCardsData? fromJson(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final start = _asString(raw['start']);
    final end = _asString(raw['end']);
    if (start.isEmpty || end.isEmpty) return null;
    final subject =
        DailyWorkPerson.fromJson(raw['subject']) ??
        const DailyWorkPerson(id: 0, name: 'Employee');
    return DailyWorkReportCardsData(
      period: _asString(raw['period'], 'latest'),
      start: start,
      end: end,
      companyAccess: raw['company_access'] == true,
      groupLabel: _asString(raw['group_label'], 'My team'),
      subject: subject,
      people: raw['people'] is List
          ? (raw['people'] as List)
                .map(DailyWorkPerson.fromJson)
                .whereType<DailyWorkPerson>()
                .toList(growable: false)
          : const [],
      summary: DailyWorkReportCardSummary.fromJson(raw['summary']),
      cards: raw['cards'] is List
          ? (raw['cards'] as List)
                .map(DailyWorkReportCardDay.fromJson)
                .whereType<DailyWorkReportCardDay>()
                .toList(growable: false)
          : const [],
      leaderboard: raw['leaderboard'] is List
          ? (raw['leaderboard'] as List)
                .map(DailyWorkLeaderboardRow.fromJson)
                .whereType<DailyWorkLeaderboardRow>()
                .toList(growable: false)
          : const [],
      teams: raw['teams'] is List
          ? (raw['teams'] as List)
                .map(DailyWorkTeamSummaryRow.fromJson)
                .whereType<DailyWorkTeamSummaryRow>()
                .toList(growable: false)
          : const [],
    );
  }
}
