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

class PerformanceOverview {
  const PerformanceOverview({
    required this.objectives,
    required this.feedbacks,
    required this.meetings,
  });

  final List<EmployeeObjectiveItem> objectives;
  final List<FeedbackItem> feedbacks;
  final List<MeetingItem> meetings;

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
