/// Data models for Helpdesk v2 (employee support tickets & threads).
library;

import 'package:flutter/foundation.dart';

const Map<String, String> defaultTicketPriorities = {
  'normal': 'Normal',
  'high': 'High',
  'urgent': 'Urgent',
};

const Map<String, String> defaultTicketStatuses = {
  'new': 'New',
  'in_progress': 'In progress',
  'resolved': 'Resolved',
};

@immutable
class ColleagueOption {
  const ColleagueOption({required this.id, required this.name});

  final int id;
  final String name;

  static ColleagueOption? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    final name = '${raw['name'] ?? ''}'.trim();
    if (id == null || name.isEmpty) return null;
    return ColleagueOption(id: id, name: name);
  }
}

@immutable
class TicketAssignee {
  const TicketAssignee({
    this.id,
    required this.name,
    required this.status,
    required this.statusLabel,
    this.completedAt,
  });

  final int? id;
  final String name;
  final String status;
  final String statusLabel;
  final DateTime? completedAt;

  static TicketAssignee? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = '${raw['name'] ?? ''}'.trim();
    if (name.isEmpty) return null;
    final status = '${raw['status'] ?? 'new'}'.trim();
    final label = '${raw['status_label'] ?? ''}'.trim();
    return TicketAssignee(
      id: _asInt(raw['id']),
      name: name,
      status: status.isEmpty ? 'new' : status,
      statusLabel: label.isNotEmpty ? label : _statusDisplay(status),
      completedAt: _parseDate(raw['completed_at']),
    );
  }
}

@immutable
class TicketReply {
  const TicketReply({
    required this.id,
    this.authorId,
    required this.authorName,
    required this.isMine,
    required this.message,
    this.createdAt,
  });

  final int id;
  final int? authorId;
  final String authorName;
  final bool isMine;
  final String message;
  final DateTime? createdAt;

  static TicketReply? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']) ?? 0;
    final message = '${raw['message'] ?? ''}'.trim();
    if (message.isEmpty) return null;
    final author = '${raw['author_name'] ?? 'Teammate'}'.trim();
    return TicketReply(
      id: id,
      authorId: _asInt(raw['author_id']),
      authorName: author.isEmpty ? 'Teammate' : author,
      isMine: raw['is_mine'] == true,
      message: message,
      createdAt: _parseDate(raw['created_at']),
    );
  }
}

@immutable
class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.categoryKey,
    required this.priority,
    required this.priorityLabel,
    this.dueDate,
    required this.status,
    required this.statusLabel,
    required this.employeeName,
    required this.assigneeName,
    required this.assignees,
    required this.isAssignee,
    required this.myStatus,
    required this.replyCount,
    this.createdAt,
    this.updatedAt,
  });

  final int id;
  final String title;
  final String description;
  final String category;
  final String categoryKey;
  final String priority;
  final String priorityLabel;
  final DateTime? dueDate;
  final String status;
  final String statusLabel;
  final String employeeName;
  final String assigneeName;
  final List<TicketAssignee> assignees;
  final bool isAssignee;
  final String myStatus;
  final int replyCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isResolved => status.toLowerCase() == 'resolved';

  bool isOverdue([DateTime? now]) {
    final due = dueDate;
    if (due == null || isResolved) return false;
    final ref = now ?? DateTime.now();
    final today = DateTime(ref.year, ref.month, ref.day);
    final dueDay = DateTime(due.year, due.month, due.day);
    return dueDay.isBefore(today);
  }

  bool matches(String query, String? statusFilter) {
    if (statusFilter != null &&
        statusFilter.isNotEmpty &&
        status.toLowerCase() != statusFilter.toLowerCase()) {
      return false;
    }
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    final normalized = q.startsWith('#') ? q.substring(1) : q;
    if ('$id' == normalized || '#$id'.contains(q)) return true;
    if (title.toLowerCase().contains(q)) return true;
    if (description.toLowerCase().contains(q)) return true;
    if (employeeName.toLowerCase().contains(q)) return true;
    if (assigneeName.toLowerCase().contains(q)) return true;
    return assignees.any((a) => a.name.toLowerCase().contains(q));
  }

  static SupportTicket? fromJson(
    Object? raw, {
    bool fallbackIsAssignee = false,
  }) {
    if (raw is! Map) return null;
    final id = _asInt(raw['id']);
    if (id == null) return null;
    final status = '${raw['status'] ?? 'new'}'.trim();
    final statusLabel = '${raw['status_label'] ?? ''}'.trim();
    final priority = '${raw['priority'] ?? 'normal'}'.trim().toLowerCase();
    final priorityLabel = '${raw['priority_label'] ?? ''}'.trim();
    final myStatus = '${raw['my_status'] ?? status}'.trim();
    final rawAssignees = raw['assignees'];
    final assignees = rawAssignees is List
        ? rawAssignees
              .map(TicketAssignee.fromJson)
              .whereType<TicketAssignee>()
              .toList()
        : const <TicketAssignee>[];
    final isAssignee = raw.containsKey('is_assignee')
        ? raw['is_assignee'] == true
        : fallbackIsAssignee;

    return SupportTicket(
      id: id,
      title: '${raw['title'] ?? ''}'.trim(),
      description: '${raw['description'] ?? ''}'.trim(),
      category: '${raw['category'] ?? ''}'.trim(),
      categoryKey: '${raw['category_key'] ?? raw['category'] ?? ''}'.trim(),
      priority: priority.isEmpty ? 'normal' : priority,
      priorityLabel: priorityLabel.isNotEmpty
          ? priorityLabel
          : _priorityDisplay(priority),
      dueDate: _parseDate(raw['due_date']),
      status: status.isEmpty ? 'new' : status,
      statusLabel: statusLabel.isNotEmpty
          ? statusLabel
          : _statusDisplay(status),
      employeeName: '${raw['employee_name'] ?? ''}'.trim(),
      assigneeName: '${raw['assignee_name'] ?? ''}'.trim(),
      assignees: assignees,
      isAssignee: isAssignee,
      myStatus: myStatus.isEmpty ? status : myStatus,
      replyCount: _asInt(raw['reply_count']) ?? 0,
      createdAt: _parseDate(raw['created_at']),
      updatedAt: _parseDate(raw['updated_at']),
    );
  }
}

@immutable
class SupportInbox {
  const SupportInbox({
    required this.categories,
    required this.priorities,
    required this.statuses,
    required this.colleagues,
    required this.canViewCompany,
    required this.tickets,
    required this.assigned,
    required this.companyTickets,
  });

  final Map<String, String> categories;
  final Map<String, String> priorities;
  final Map<String, String> statuses;
  final List<ColleagueOption> colleagues;
  final bool canViewCompany;
  final List<SupportTicket> tickets;
  final List<SupportTicket> assigned;
  final List<SupportTicket> companyTickets;

  static SupportInbox fromJson(Map<String, dynamic> json) {
    Map<String, String> parseMap(Object? raw, Map<String, String> fallback) {
      if (raw is! Map || raw.isEmpty) return fallback;
      return raw.map((k, v) => MapEntry('$k', '$v'));
    }

    List<SupportTicket> parseList(
      Object? raw, {
      bool fallbackIsAssignee = false,
    }) {
      if (raw is! List) return const [];
      return raw
          .map(
            (e) => SupportTicket.fromJson(
              e,
              fallbackIsAssignee: fallbackIsAssignee,
            ),
          )
          .whereType<SupportTicket>()
          .toList();
    }

    final rawColleagues = json['colleagues'];
    final colleagues = rawColleagues is List
        ? rawColleagues
              .map(ColleagueOption.fromJson)
              .whereType<ColleagueOption>()
              .toList()
        : const <ColleagueOption>[];

    return SupportInbox(
      categories: parseMap(json['categories'], const {}),
      priorities: parseMap(json['priorities'], defaultTicketPriorities),
      statuses: parseMap(json['statuses'], defaultTicketStatuses),
      colleagues: colleagues,
      canViewCompany: json['can_view_company'] == true,
      tickets: parseList(json['tickets']),
      assigned: parseList(json['assigned'], fallbackIsAssignee: true),
      companyTickets: parseList(json['company_tickets']),
    );
  }
}

@immutable
class TicketDetailData {
  const TicketDetailData({
    required this.ticket,
    required this.replies,
    required this.isAssignee,
    required this.personalStatus,
    this.threadUnsupported = false,
  });

  final SupportTicket ticket;
  final List<TicketReply> replies;
  final bool isAssignee;
  final String personalStatus;
  final bool threadUnsupported;

  static TicketDetailData fromJson(Map<String, dynamic> json) {
    final isAssignee = json['is_assignee'] == true;
    final parsedTicket =
        SupportTicket.fromJson(
          json['ticket'],
          fallbackIsAssignee: isAssignee,
        ) ??
        const SupportTicket(
          id: 0,
          title: 'Ticket',
          description: '',
          category: '',
          categoryKey: '',
          priority: 'normal',
          priorityLabel: 'Normal',
          status: 'new',
          statusLabel: 'New',
          employeeName: '',
          assigneeName: '',
          assignees: [],
          isAssignee: false,
          myStatus: 'new',
          replyCount: 0,
        );
    final rawReplies = json['replies'];
    final replies = rawReplies is List
        ? rawReplies.map(TicketReply.fromJson).whereType<TicketReply>().toList()
        : const <TicketReply>[];
    final personal = '${json['personal_status'] ?? parsedTicket.myStatus}'
        .trim();
    return TicketDetailData(
      ticket: parsedTicket,
      replies: replies,
      isAssignee: isAssignee,
      personalStatus: personal.isEmpty ? parsedTicket.status : personal,
    );
  }
}

int? _asInt(Object? v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v);
  return null;
}

DateTime? _parseDate(Object? v) {
  if (v is! String || v.trim().isEmpty) return null;
  return DateTime.tryParse(v.trim());
}

String _statusDisplay(String code) =>
    defaultTicketStatuses[code.toLowerCase()] ?? 'New';

String _priorityDisplay(String code) =>
    defaultTicketPriorities[code.toLowerCase()] ?? 'Normal';
