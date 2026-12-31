/// Models for Update #11: Work Projects.
library;

int? _asInt(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v.trim());
  return null;
}

String _asString(dynamic v, [String fallback = '']) {
  if (v == null) return fallback;
  return v.toString();
}

bool _asBool(dynamic v, [bool fallback = false]) {
  if (v is bool) return v;
  if (v is num) return v != 0;
  if (v is String) {
    final lower = v.trim().toLowerCase();
    if (lower == 'true' || lower == '1' || lower == 'yes') return true;
    if (lower == 'false' || lower == '0' || lower == 'no') return false;
  }
  return fallback;
}

class WorkProjectMember {
  const WorkProjectMember({required this.id, required this.name});

  final int id;
  final String name;

  static WorkProjectMember? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    final name = _asString(raw['name']).trim();
    return WorkProjectMember(id: id, name: name.isEmpty ? '#$id' : name);
  }
}

class WorkProjectOption {
  const WorkProjectOption({required this.value, required this.label});

  final String value;
  final String label;

  static WorkProjectOption? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final value = _asString(raw['value']).trim();
    if (value.isEmpty) return null;
    final label = _asString(raw['label'], value).trim();
    return WorkProjectOption(value: value, label: label);
  }
}

class WorkProjectPortfolio {
  const WorkProjectPortfolio({
    required this.total,
    required this.active,
    required this.overdue,
  });

  final int total;
  final int active;
  final int overdue;

  factory WorkProjectPortfolio.fromJson(dynamic raw) {
    if (raw is! Map) {
      return const WorkProjectPortfolio(total: 0, active: 0, overdue: 0);
    }
    return WorkProjectPortfolio(
      total: _asInt(raw['total']) ?? 0,
      active: _asInt(raw['active']) ?? 0,
      overdue: _asInt(raw['overdue']) ?? 0,
    );
  }
}

class WorkProjectItem {
  const WorkProjectItem({
    required this.id,
    required this.title,
    required this.description,
    required this.status,
    required this.statusLabel,
    this.startDate,
    this.endDate,
    required this.taskTotal,
    required this.taskComplete,
    required this.progress,
    required this.canManage,
    required this.managers,
    required this.teamMembers,
  });

  final int id;
  final String title;
  final String description;
  final String status;
  final String statusLabel;
  final String? startDate;
  final String? endDate;
  final int taskTotal;
  final int taskComplete;
  final int progress;
  final bool canManage;
  final List<WorkProjectMember> managers;
  final List<WorkProjectMember> teamMembers;

  List<WorkProjectMember> get uniqueMembers {
    final seen = <int>{};
    final out = <WorkProjectMember>[];
    for (final m in [...managers, ...teamMembers]) {
      if (seen.add(m.id)) out.add(m);
    }
    return out;
  }

  static WorkProjectItem? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    final managersRaw = raw['managers'];
    final teamRaw = raw['team_members'];
    final managers = managersRaw is List
        ? managersRaw
              .map(WorkProjectMember.fromJson)
              .whereType<WorkProjectMember>()
              .toList(growable: false)
        : const <WorkProjectMember>[];
    final teamMembers = teamRaw is List
        ? teamRaw
              .map(WorkProjectMember.fromJson)
              .whereType<WorkProjectMember>()
              .toList(growable: false)
        : const <WorkProjectMember>[];
    final status = _asString(raw['status'], 'new');
    return WorkProjectItem(
      id: id,
      title: _asString(raw['title'], 'Untitled project'),
      description: _asString(raw['description']),
      status: status,
      statusLabel: _asString(raw['status_label'], status),
      startDate: raw['start_date']?.toString(),
      endDate: raw['end_date']?.toString(),
      taskTotal: _asInt(raw['task_total']) ?? 0,
      taskComplete: _asInt(raw['task_complete']) ?? 0,
      progress: (_asInt(raw['progress']) ?? 0).clamp(0, 100),
      canManage: _asBool(raw['can_manage']),
      managers: managers,
      teamMembers: teamMembers,
    );
  }
}

class WorkProjectTask {
  const WorkProjectTask({
    required this.id,
    required this.title,
    required this.status,
    required this.statusLabel,
    this.startDate,
    this.endDate,
    required this.overdue,
    this.projectId,
    this.projectTitle = '',
  });

  final int id;
  final String title;
  final String status;
  final String statusLabel;
  final String? startDate;
  final String? endDate;
  final bool overdue;
  final int? projectId;
  final String projectTitle;

  bool get isCompleted => status == 'completed';

  static WorkProjectTask? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    final status = _asString(raw['status'], 'to_do');
    return WorkProjectTask(
      id: id,
      title: _asString(raw['title'], 'Task #$id'),
      status: status,
      statusLabel: _asString(raw['status_label'], status),
      startDate: raw['start_date']?.toString(),
      endDate: raw['end_date']?.toString(),
      overdue: _asBool(raw['overdue']),
      projectId: _asInt(raw['project_id']),
      projectTitle: _asString(raw['project_title']),
    );
  }
}

class WorkProjectUpdate {
  const WorkProjectUpdate({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.note,
    this.createdAt,
  });

  final int id;
  final int authorId;
  final String authorName;
  final String note;
  final DateTime? createdAt;

  static WorkProjectUpdate? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    final createdStr = raw['created_at']?.toString();
    return WorkProjectUpdate(
      id: id,
      authorId: _asInt(raw['author_id']) ?? 0,
      authorName: _asString(raw['author_name'], 'Team member'),
      note: _asString(raw['note']),
      createdAt: createdStr == null ? null : DateTime.tryParse(createdStr),
    );
  }
}

class WorkProjectsOverview {
  const WorkProjectsOverview({
    required this.portfolio,
    required this.statuses,
    required this.people,
    required this.nextTasks,
    required this.projects,
  });

  final WorkProjectPortfolio portfolio;
  final List<WorkProjectOption> statuses;
  final List<WorkProjectMember> people;
  final List<WorkProjectTask> nextTasks;
  final List<WorkProjectItem> projects;

  factory WorkProjectsOverview.fromJson(Map<String, dynamic> json) {
    final statusesRaw = json['statuses'];
    final peopleRaw = json['people'];
    final nextTasksRaw = json['next_tasks'];
    final projectsRaw = json['projects'];
    return WorkProjectsOverview(
      portfolio: WorkProjectPortfolio.fromJson(json['portfolio']),
      statuses: statusesRaw is List
          ? statusesRaw
                .map(WorkProjectOption.fromJson)
                .whereType<WorkProjectOption>()
                .toList(growable: false)
          : const [],
      people: peopleRaw is List
          ? peopleRaw
                .map(WorkProjectMember.fromJson)
                .whereType<WorkProjectMember>()
                .toList(growable: false)
          : const [],
      nextTasks: nextTasksRaw is List
          ? nextTasksRaw
                .map(WorkProjectTask.fromJson)
                .whereType<WorkProjectTask>()
                .toList(growable: false)
          : const [],
      projects: projectsRaw is List
          ? projectsRaw
                .map(WorkProjectItem.fromJson)
                .whereType<WorkProjectItem>()
                .toList(growable: false)
          : const [],
    );
  }
}

class WorkProjectDetail {
  const WorkProjectDetail({
    required this.project,
    required this.statuses,
    required this.taskStatuses,
    required this.canManage,
    required this.canPost,
    required this.taskTotal,
    required this.taskComplete,
    required this.taskOverdue,
    required this.taskProgress,
    required this.tasks,
    required this.people,
    required this.colleagues,
    required this.updates,
  });

  final WorkProjectItem project;
  final List<WorkProjectOption> statuses;
  final List<WorkProjectOption> taskStatuses;
  final bool canManage;
  final bool canPost;
  final int taskTotal;
  final int taskComplete;
  final int taskOverdue;
  final int taskProgress;
  final List<WorkProjectTask> tasks;
  final List<WorkProjectMember> people;
  final List<WorkProjectMember> colleagues;
  final List<WorkProjectUpdate> updates;

  static WorkProjectDetail? fromJson(dynamic raw) {
    if (raw is! Map) return null;
    final project = WorkProjectItem.fromJson(raw['project']);
    if (project == null) return null;
    final taskCounts = raw['task_counts'] is Map
        ? raw['task_counts'] as Map
        : const {};
    List<WorkProjectOption> parseOptions(dynamic list) {
      if (list is! List) return const [];
      return list
          .map(WorkProjectOption.fromJson)
          .whereType<WorkProjectOption>()
          .toList(growable: false);
    }

    List<WorkProjectMember> parseMembers(dynamic list) {
      if (list is! List) return const [];
      return list
          .map(WorkProjectMember.fromJson)
          .whereType<WorkProjectMember>()
          .toList(growable: false);
    }

    final tasksRaw = raw['tasks'];
    final updatesRaw = raw['updates'];
    return WorkProjectDetail(
      project: project,
      statuses: parseOptions(raw['statuses']),
      taskStatuses: parseOptions(raw['task_statuses']),
      canManage: _asBool(raw['can_manage']),
      canPost: _asBool(raw['can_post'], true),
      taskTotal: _asInt(taskCounts['total']) ?? project.taskTotal,
      taskComplete: _asInt(taskCounts['complete']) ?? project.taskComplete,
      taskOverdue: _asInt(taskCounts['overdue']) ?? 0,
      taskProgress: (_asInt(raw['task_progress']) ?? project.progress).clamp(
        0,
        100,
      ),
      tasks: tasksRaw is List
          ? tasksRaw
                .map(WorkProjectTask.fromJson)
                .whereType<WorkProjectTask>()
                .toList(growable: false)
          : const [],
      people: parseMembers(raw['people']),
      colleagues: parseMembers(raw['colleagues']),
      updates: updatesRaw is List
          ? updatesRaw
                .map(WorkProjectUpdate.fromJson)
                .whereType<WorkProjectUpdate>()
                .toList(growable: false)
          : const [],
    );
  }
}
