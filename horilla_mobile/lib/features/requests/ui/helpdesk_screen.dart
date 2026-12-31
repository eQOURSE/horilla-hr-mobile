/// Helpdesk v2 Tickets workbench: Search, queues, multi-assignees, priority & due date.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../../employee/data/employee_api.dart';
import '../data/helpdesk_api.dart';
import '../data/helpdesk_models.dart';
import 'helpdesk_widgets.dart';

enum _TicketQueue { assigned, mine, company }

class HelpdeskScreen extends ConsumerStatefulWidget {
  const HelpdeskScreen({super.key});

  @override
  ConsumerState<HelpdeskScreen> createState() => _HelpdeskScreenState();
}

class _HelpdeskScreenState extends ConsumerState<HelpdeskScreen> {
  final _searchController = TextEditingController();

  _TicketQueue? _selectedQueue;
  String? _statusFilter;
  String _searchQuery = '';
  int? _busyTicketId;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      final next = _searchController.text;
      if (next != _searchQuery) {
        setState(() => _searchQuery = next);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  _TicketQueue _effectiveQueue(SupportInbox inbox) {
    final chosen = _selectedQueue;
    if (chosen == _TicketQueue.company && !inbox.canViewCompany) {
      return _TicketQueue.mine;
    }
    if (chosen != null) return chosen;
    final hasOpenAssigned = inbox.assigned.any((t) => !t.isResolved);
    if (hasOpenAssigned || inbox.assigned.isNotEmpty && inbox.tickets.isEmpty) {
      return _TicketQueue.assigned;
    }
    return _TicketQueue.mine;
  }

  Future<void> _updateTicketStatus(int ticketId, String status) async {
    HapticFeedback.selectionClick();
    setState(() => _busyTicketId = ticketId);
    try {
      await ref.read(helpdeskApiProvider).updateStatus(ticketId, status);
      if (!mounted) return;
      ref.invalidate(supportInboxProvider);
      ref.invalidate(ticketDetailProvider(ticketId));
      ref
          .read(toastProvider.notifier)
          .show('Ticket updated', tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _busyTicketId = null);
    }
  }

  Future<void> _openRaiseTicketSheet(SupportInbox inbox) async {
    HapticFeedback.selectionClick();
    final created = await showModalBottomSheet<SupportTicket>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) => _RaiseTicketSheet(inbox: inbox),
    );
    if (created != null && mounted) {
      ref.invalidate(supportInboxProvider);
      setState(() => _selectedQueue = _TicketQueue.mine);
      ref
          .read(toastProvider.notifier)
          .show('Ticket #${created.id} created', tone: ToastTone.success);
    }
  }

  void _openTicket(SupportTicket ticket) {
    HapticFeedback.selectionClick();
    context.push('/requests/helpdesk/${ticket.id}', extra: ticket);
  }

  @override
  Widget build(BuildContext context) {
    final inboxAsync = ref.watch(supportInboxProvider);
    final inbox = inboxAsync.value;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Tickets',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
            trailing: inbox == null
                ? null
                : TopBarAction(
                    label: '+ Raise',
                    onTap: () => _openRaiseTicketSheet(inbox),
                  ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(supportInboxProvider.future),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(inboxAsync),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<SupportInbox> inboxAsync) {
    final data = inboxAsync.value;
    if (data != null) return _buildContent(data);

    final error = inboxAsync.error;
    if (error != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(supportInboxProvider),
      );
    }

    return ListView(
      key: const ValueKey('skeleton'),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 68),
        SizedBox(height: AppSpace.x14),
        AppCard.skeleton(height: 112),
        SizedBox(height: AppSpace.x10),
        AppCard.skeleton(height: 112),
      ],
    );
  }

  Widget _buildContent(SupportInbox inbox) {
    final activeQueue = _effectiveQueue(inbox);
    final rawList = switch (activeQueue) {
      _TicketQueue.assigned => inbox.assigned,
      _TicketQueue.mine => inbox.tickets,
      _TicketQueue.company => inbox.companyTickets,
    };
    final visible = rawList
        .where((ticket) => ticket.matches(_searchQuery, _statusFilter))
        .toList();

    return ListView(
      key: const ValueKey('data'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _RaiseTicketBanner(onTap: () => _openRaiseTicketSheet(inbox)),
        const SizedBox(height: AppSpace.x14),
        _SearchBarField(
          controller: _searchController,
          hasQuery: _searchQuery.trim().isNotEmpty,
          onClear: () => _searchController.clear(),
        ),
        const SizedBox(height: AppSpace.x12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              AppFilterChip(
                label: 'Assigned to me (${inbox.assigned.length})',
                selected: activeQueue == _TicketQueue.assigned,
                onTap: () =>
                    setState(() => _selectedQueue = _TicketQueue.assigned),
              ),
              const SizedBox(width: AppSpace.x8),
              AppFilterChip(
                label: 'My tickets (${inbox.tickets.length})',
                selected: activeQueue == _TicketQueue.mine,
                onTap: () => setState(() => _selectedQueue = _TicketQueue.mine),
              ),
              if (inbox.canViewCompany) ...[
                const SizedBox(width: AppSpace.x8),
                AppFilterChip(
                  label: 'Company (${inbox.companyTickets.length})',
                  selected: activeQueue == _TicketQueue.company,
                  onTap: () =>
                      setState(() => _selectedQueue = _TicketQueue.company),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _MiniStatusPill(
                label: 'All statuses',
                selected: _statusFilter == null,
                onTap: () => setState(() => _statusFilter = null),
              ),
              for (final entry in inbox.statuses.entries) ...[
                const SizedBox(width: AppSpace.x6),
                _MiniStatusPill(
                  label: entry.value,
                  selected: _statusFilter == entry.key,
                  onTap: () => setState(() => _statusFilter = entry.key),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x16),
        if (visible.isEmpty)
          _EmptyQueueCard(
            queue: activeQueue,
            filtered: _searchQuery.trim().isNotEmpty || _statusFilter != null,
            onClearFilters: () => setState(() {
              _searchController.clear();
              _statusFilter = null;
            }),
            onRaise: () => _openRaiseTicketSheet(inbox),
          )
        else
          for (final ticket in visible) ...[
            _TicketCard(
              ticket: ticket,
              showRequester: activeQueue != _TicketQueue.mine,
              busy: _busyTicketId == ticket.id,
              onOpen: () => _openTicket(ticket),
              onQuickStatus: ticket.isAssignee && ticket.myStatus != 'resolved'
                  ? (status) => _updateTicketStatus(ticket.id, status)
                  : null,
              onPickStatus: ticket.isAssignee
                  ? () async {
                      final picked = await showTicketStatusSheet(
                        context,
                        statuses: inbox.statuses,
                        currentStatus: ticket.myStatus,
                      );
                      if (picked != null && mounted) {
                        await _updateTicketStatus(ticket.id, picked);
                      }
                    }
                  : null,
            ),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }
}

class _RaiseTicketBanner extends StatelessWidget {
  const _RaiseTicketBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      background: AppColors.ink,
      borderColor: AppColors.ink,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x16,
        vertical: AppSpace.x14,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.onDarkTile,
              borderRadius: BorderRadius.circular(AppRadii.avatar),
            ),
            child: const Icon(
              Icons.support_agent_rounded,
              color: AppColors.surface,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpace.x12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Raise a ticket',
                  style: AppText.cardTitle.copyWith(
                    color: AppColors.surface,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Assign teammates, set priority & due date',
                  style: AppText.meta.copyWith(color: AppColors.onDark2),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x12,
              vertical: AppSpace.x8,
            ),
            decoration: BoxDecoration(
              color: AppColors.brandStrong,
              borderRadius: BorderRadius.circular(AppRadii.chip),
            ),
            child: Text(
              'New',
              style: AppText.meta.copyWith(
                color: AppColors.surface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchBarField extends StatelessWidget {
  const _SearchBarField({
    required this.controller,
    required this.hasQuery,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool hasQuery;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: kMinHitTarget),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.x14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.field),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 19, color: AppColors.ink4),
          const SizedBox(width: AppSpace.x10),
          Expanded(
            child: TextField(
              controller: controller,
              style: AppText.body.copyWith(color: AppColors.ink),
              cursorColor: AppColors.brandStrong,
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: 'Search by title, person, or #number…',
                hintStyle: AppText.body.copyWith(color: AppColors.ink4),
              ),
            ),
          ),
          if (hasQuery)
            IconButton(
              onPressed: onClear,
              icon: const Icon(Icons.close_rounded, size: 18),
              color: AppColors.ink3,
              tooltip: 'Clear search',
            ),
        ],
      ),
    );
  }
}

class _MiniStatusPill extends StatelessWidget {
  const _MiniStatusPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandTint : AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.chip),
            border: Border.all(
              color: selected ? AppColors.brandTintBorder : Colors.transparent,
            ),
          ),
          child: Text(
            label,
            style: AppText.meta.copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? AppColors.brandTintInk : AppColors.ink3,
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({
    required this.ticket,
    required this.showRequester,
    required this.busy,
    required this.onOpen,
    this.onQuickStatus,
    this.onPickStatus,
  });

  final SupportTicket ticket;
  final bool showRequester;
  final bool busy;
  final VoidCallback onOpen;
  final Future<void> Function(String status)? onQuickStatus;
  final VoidCallback? onPickStatus;

  @override
  Widget build(BuildContext context) {
    final subtitle = showRequester
        ? 'From ${ticket.employeeName}'
        : (ticket.assignees.isEmpty
              ? 'Assigned to ${ticket.assigneeName}'
              : '${ticket.assignees.length} ${ticket.assignees.length == 1 ? 'assignee' : 'assignees'}');

    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.all(AppSpace.x16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '#${ticket.id} · ${ticket.category.toUpperCase()}',
                      style: AppText.eyebrow,
                    ),
                    const SizedBox(height: AppSpace.x4),
                    Text(
                      ticket.title,
                      style: AppText.cardTitle.copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.meta),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusChip(
                    ticket.statusLabel,
                    tone: ticketStatusTone(ticket.status),
                  ),
                  const SizedBox(height: AppSpace.x6),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.ink4,
                  ),
                ],
              ),
            ],
          ),
          if (ticket.description.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x8),
            Text(
              ticket.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(color: AppColors.ink2),
            ),
          ],
          const SizedBox(height: AppSpace.x10),
          TicketMetaBadges(ticket: ticket),
          if (ticket.assignees.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x10),
            AssigneeChipStrip(assignees: ticket.assignees),
          ],
          if (onQuickStatus != null) ...[
            const SizedBox(height: AppSpace.x12),
            const Divider(height: 1, color: AppColors.line2),
            const SizedBox(height: AppSpace.x10),
            Row(
              children: [
                if (ticket.myStatus == 'new') ...[
                  Expanded(
                    child: AppButton(
                      label: busy ? 'Saving…' : 'Start work',
                      compact: true,
                      tone: AppButtonTone.quiet,
                      onPressed: busy
                          ? null
                          : () => onQuickStatus!('in_progress'),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                ],
                Expanded(
                  child: AppButton(
                    label: busy ? 'Saving…' : 'Mark complete',
                    compact: true,
                    onPressed: busy ? null : () => onQuickStatus!('resolved'),
                  ),
                ),
                if (onPickStatus != null) ...[
                  const SizedBox(width: AppSpace.x6),
                  IconButton(
                    onPressed: busy ? null : onPickStatus,
                    icon: const Icon(Icons.more_horiz_rounded),
                    color: AppColors.ink3,
                    tooltip: 'More status options',
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _EmptyQueueCard extends StatelessWidget {
  const _EmptyQueueCard({
    required this.queue,
    required this.filtered,
    required this.onClearFilters,
    required this.onRaise,
  });

  final _TicketQueue queue;
  final bool filtered;
  final VoidCallback onClearFilters;
  final VoidCallback onRaise;

  @override
  Widget build(BuildContext context) {
    final message = filtered
        ? 'No tickets match your current search or status filter.'
        : switch (queue) {
            _TicketQueue.assigned => 'There are no tickets assigned to you.',
            _TicketQueue.mine =>
              'Tickets you submit will appear here with progress and replies.',
            _TicketQueue.company => 'No company tickets found.',
          };

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x20),
      child: Column(
        children: [
          const EmptyStateIllustration(kind: EmptyStateKind.emptyRequests),
          const SizedBox(height: AppSpace.x10),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.ink2),
          ),
          const SizedBox(height: AppSpace.x14),
          if (filtered)
            AppButton(
              label: 'Clear filters',
              compact: true,
              tone: AppButtonTone.quiet,
              expand: false,
              onPressed: onClearFilters,
            )
          else if (queue == _TicketQueue.mine)
            AppButton(
              label: 'Raise a ticket',
              compact: true,
              expand: false,
              onPressed: onRaise,
            ),
        ],
      ),
    );
  }
}

class _RaiseTicketSheet extends ConsumerStatefulWidget {
  const _RaiseTicketSheet({required this.inbox});

  final SupportInbox inbox;

  @override
  ConsumerState<_RaiseTicketSheet> createState() => _RaiseTicketSheetState();
}

class _RaiseTicketSheetState extends ConsumerState<_RaiseTicketSheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();

  String? _category;
  String _priority = 'normal';
  DateTime? _dueDate;
  final Set<int> _assigneeIds = <int>{};

  String? _categoryError;
  String? _titleError;
  String? _descriptionError;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.inbox.categories.length == 1) {
      _category = widget.inbox.categories.keys.first;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickCategory() async {
    HapticFeedback.selectionClick();
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (sheetContext) => SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.7,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x20,
              0,
              AppSpace.x20,
              AppSpace.x20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Choose a category',
                  style: AppText.appBarTitle.copyWith(fontSize: 18),
                ),
                const SizedBox(height: AppSpace.x12),
                for (final entry in widget.inbox.categories.entries) ...[
                  HelpdeskSheetChoiceRow(
                    label: entry.value,
                    selected: _category == entry.key,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.of(sheetContext).pop(entry.key);
                    },
                  ),
                  const SizedBox(height: AppSpace.x6),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _category = picked;
        _categoryError = null;
      });
    }
  }

  Future<void> _pickDueDate() async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365 * 2)),
    );
    if (picked != null && mounted) {
      setState(() => _dueDate = picked);
    }
  }

  Future<void> _pickAssignees(List<ColleagueOption> colleagues) async {
    HapticFeedback.selectionClick();
    final selected = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
      builder: (_) => _AssigneeMultiPickerSheet(
        colleagues: colleagues,
        initialSelected: _assigneeIds,
      ),
    );
    if (selected != null && mounted) {
      setState(() {
        _assigneeIds
          ..clear()
          ..addAll(selected);
      });
    }
  }

  Future<void> _submit() async {
    final title = _title.text.trim();
    final description = _description.text.trim();
    setState(() {
      _error = null;
      _categoryError = _category == null ? 'Choose a category.' : null;
      _titleError = title.isEmpty ? 'Enter a subject.' : null;
      _descriptionError = description.isEmpty ? 'Enter the details.' : null;
    });
    if (_categoryError != null ||
        _titleError != null ||
        _descriptionError != null) {
      return;
    }

    setState(() => _saving = true);
    try {
      final created = await ref
          .read(helpdeskApiProvider)
          .createTicket(
            category: _category!,
            title: title,
            description: description,
            priority: _priority,
            dueDate: _dueDate,
            assigneeIds: _assigneeIds.toList(),
          );
      if (!mounted) return;
      Navigator.of(context).pop(created);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final colleagues = widget.inbox.colleagues.isNotEmpty
        ? widget.inbox.colleagues
        : _directoryColleagues(ref);
    final selectedColleagues = colleagues
        .where((c) => _assigneeIds.contains(c.id))
        .toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpace.x20,
            0,
            AppSpace.x20,
            AppSpace.x20 + bottomInset,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Raise a ticket',
                style: AppText.appBarTitle.copyWith(fontSize: 19),
              ),
              const SizedBox(height: AppSpace.x4),
              Text(
                'Send a request to teammates or get help with attendance and HR.',
                style: AppText.meta,
              ),
              const SizedBox(height: AppSpace.x14),
              if (_error != null) ...[
                AppCard(
                  background: AppColors.dangerBg,
                  borderColor: AppColors.dangerBorder,
                  padding: const EdgeInsets.all(AppSpace.x12),
                  child: Text(
                    _error!,
                    style: AppText.body.copyWith(color: AppColors.danger),
                  ),
                ),
                const SizedBox(height: AppSpace.x12),
              ],
              _SheetPickerTile(
                eyebrow: 'CATEGORY',
                value: _category == null
                    ? null
                    : widget.inbox.categories[_category],
                placeholder: 'Choose a category',
                errorText: _categoryError,
                onTap: _saving || widget.inbox.categories.isEmpty
                    ? null
                    : _pickCategory,
              ),
              const SizedBox(height: AppSpace.x12),
              const EyebrowLabel('Priority'),
              const SizedBox(height: AppSpace.x6),
              Row(
                children: [
                  for (final entry in widget.inbox.priorities.entries) ...[
                    if (entry.key != widget.inbox.priorities.keys.first)
                      const SizedBox(width: AppSpace.x8),
                    Expanded(
                      child: _PrioritySegment(
                        label: entry.value,
                        priorityKey: entry.key,
                        selected: _priority == entry.key,
                        onTap: _saving
                            ? null
                            : () {
                                HapticFeedback.selectionClick();
                                setState(() => _priority = entry.key);
                              },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: AppSpace.x12),
              _SheetPickerTile(
                eyebrow: 'DUE DATE (OPTIONAL)',
                value: _dueDate == null ? null : formatShortDate(_dueDate!),
                placeholder: 'No due date',
                trailingIcon: _dueDate != null
                    ? Icons.close_rounded
                    : Icons.calendar_today_outlined,
                onTrailingTap: _dueDate != null && !_saving
                    ? () => setState(() => _dueDate = null)
                    : null,
                onTap: _saving ? null : _pickDueDate,
              ),
              const SizedBox(height: AppSpace.x12),
              _SheetPickerTile(
                eyebrow: 'ASSIGN TO (CHOOSE 1 OR MORE · OPTIONAL)',
                value: selectedColleagues.isEmpty
                    ? null
                    : selectedColleagues.map((c) => c.name).join(', '),
                placeholder: colleagues.isEmpty
                    ? 'Default support contact'
                    : 'Default support contact',
                trailingIcon: Icons.group_add_outlined,
                onTap: _saving || colleagues.isEmpty
                    ? null
                    : () => _pickAssignees(colleagues),
              ),
              if (selectedColleagues.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x8),
                Wrap(
                  spacing: AppSpace.x6,
                  runSpacing: AppSpace.x6,
                  children: [
                    for (final c in selectedColleagues)
                      AppFilterChip(
                        label: '${c.name} ×',
                        selected: true,
                        onTap: _saving
                            ? () {}
                            : () => setState(() => _assigneeIds.remove(c.id)),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpace.x4),
              Text(
                colleagues.isEmpty
                    ? 'Leave blank to send to default support, or wait for teammate list to load.'
                    : 'Choose one or more teammates. Everyone selected must mark their part complete.',
                style: AppText.meta,
              ),
              const SizedBox(height: AppSpace.x12),
              AppInsetField(
                label: 'Subject',
                controller: _title,
                hintText: 'Short summary of the issue',
                errorText: _titleError,
              ),
              const SizedBox(height: AppSpace.x12),
              _MultilineInsetField(
                label: 'What happened?',
                controller: _description,
                hintText: 'Include steps, device, or dates…',
                errorText: _descriptionError,
                enabled: !_saving,
              ),
              const SizedBox(height: AppSpace.x16),
              AppButton(
                label: _saving ? 'Submitting…' : 'Submit ticket',
                onPressed: _saving ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<ColleagueOption> _directoryColleagues(WidgetRef ref) {
    final selfId = ref.watch(sessionProvider)?.user.id;
    final entries = ref.watch(directoryProvider).value ?? const [];
    return entries
        .where((e) => e.id != selfId && e.fullName.trim().isNotEmpty)
        .map((e) => ColleagueOption(id: e.id, name: e.fullName.trim()))
        .toList(growable: false);
  }
}

class _AssigneeMultiPickerSheet extends StatefulWidget {
  const _AssigneeMultiPickerSheet({
    required this.colleagues,
    required this.initialSelected,
  });

  final List<ColleagueOption> colleagues;
  final Set<int> initialSelected;

  @override
  State<_AssigneeMultiPickerSheet> createState() =>
      _AssigneeMultiPickerSheetState();
}

class _AssigneeMultiPickerSheetState extends State<_AssigneeMultiPickerSheet> {
  final _filter = TextEditingController();
  late final Set<int> _selected = Set<int>.from(widget.initialSelected);
  String _query = '';

  @override
  void initState() {
    super.initState();
    _filter.addListener(() {
      if (_filter.text != _query) {
        setState(() => _query = _filter.text.trim().toLowerCase());
      }
    });
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final visible = widget.colleagues
        .where((c) => _query.isEmpty || c.name.toLowerCase().contains(_query))
        .toList();

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.x20,
            0,
            AppSpace.x20,
            AppSpace.x16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Assign teammates',
                      style: AppText.appBarTitle.copyWith(fontSize: 18),
                    ),
                  ),
                  if (_selected.isNotEmpty)
                    TopBarAction(
                      label: 'Clear',
                      onTap: () => setState(() => _selected.clear()),
                    ),
                ],
              ),
              const SizedBox(height: AppSpace.x8),
              _SearchBarField(
                controller: _filter,
                hasQuery: _query.isNotEmpty,
                onClear: () => _filter.clear(),
              ),
              const SizedBox(height: AppSpace.x10),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: visible.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpace.x6),
                  itemBuilder: (_, index) {
                    final person = visible[index];
                    final checked = _selected.contains(person.id);
                    return HelpdeskSheetChoiceRow(
                      label: person.name,
                      selected: checked,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          if (checked) {
                            _selected.remove(person.id);
                          } else {
                            _selected.add(person.id);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpace.x12),
              AppButton(
                label: _selected.isEmpty
                    ? 'Use default support'
                    : 'Done (${_selected.length} selected)',
                onPressed: () => Navigator.of(context).pop(_selected),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrioritySegment extends StatelessWidget {
  const _PrioritySegment({
    required this.label,
    required this.priorityKey,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String priorityKey;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (bg, border, fg) = switch ((selected, priorityKey)) {
      (true, 'urgent') => (
        AppColors.dangerBg,
        AppColors.dangerBorder,
        AppColors.danger,
      ),
      (true, 'high') => (
        AppColors.warningBg,
        AppColors.warningBorder,
        AppColors.warningInk,
      ),
      (true, _) => (AppColors.ink, AppColors.ink, AppColors.surface),
      (false, _) => (AppColors.bg2, Colors.transparent, AppColors.ink2),
    };

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadii.tile),
            border: Border.all(color: border),
          ),
          child: Text(
            label,
            style: AppText.cardTitle.copyWith(fontSize: 13, color: fg),
          ),
        ),
      ),
    );
  }
}

class _SheetPickerTile extends StatelessWidget {
  const _SheetPickerTile({
    required this.eyebrow,
    required this.value,
    required this.placeholder,
    required this.onTap,
    this.errorText,
    this.trailingIcon = Icons.expand_more,
    this.onTrailingTap,
  });

  final String eyebrow;
  final String? value;
  final String placeholder;
  final VoidCallback? onTap;
  final String? errorText;
  final IconData trailingIcon;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: onTap != null,
          label: '$eyebrow: ${value ?? placeholder}',
          excludeSemantics: true,
          child: Pressable(
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: kMinHitTarget),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x16,
                vertical: AppSpace.x12,
              ),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.field + 2),
                border: Border.all(
                  color: errorText == null ? AppColors.bg : AppColors.danger,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(eyebrow, style: AppText.eyebrow),
                        const SizedBox(height: AppSpace.x6),
                        Text(
                          value ?? placeholder,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.cardTitle.copyWith(
                            fontSize: 15,
                            fontWeight: value == null
                                ? FontWeight.w400
                                : FontWeight.w500,
                            color: value == null
                                ? AppColors.ink4
                                : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  GestureDetector(
                    onTap: onTrailingTap,
                    child: Icon(trailingIcon, color: AppColors.ink3, size: 20),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (errorText != null) ...[
          const SizedBox(height: AppSpace.x6),
          Text(
            errorText!,
            style: AppText.meta.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}

class _MultilineInsetField extends StatefulWidget {
  const _MultilineInsetField({
    required this.label,
    required this.controller,
    required this.hintText,
    required this.enabled,
    this.errorText,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final bool enabled;
  final String? errorText;

  @override
  State<_MultilineInsetField> createState() => _MultilineInsetFieldState();
}

class _MultilineInsetFieldState extends State<_MultilineInsetField> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final border = _focused ? AppColors.brandStrong : AppColors.bg;
    final labelColor = _focused ? AppColors.brandStrong : AppColors.ink4;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Focus(
          onFocusChange: (focused) => setState(() => _focused = focused),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpace.x16,
              vertical: AppSpace.x12,
            ),
            decoration: BoxDecoration(
              color: AppColors.bg,
              borderRadius: BorderRadius.circular(AppRadii.field + 2),
              border: Border.all(
                color: widget.errorText == null ? border : AppColors.danger,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.label.toUpperCase(),
                  style: AppText.eyebrow.copyWith(color: labelColor),
                ),
                const SizedBox(height: AppSpace.x6),
                TextField(
                  controller: widget.controller,
                  enabled: widget.enabled,
                  minLines: 2,
                  maxLines: 5,
                  maxLength: 1000,
                  style: AppText.body.copyWith(
                    fontSize: 14,
                    color: AppColors.ink,
                  ),
                  cursorColor: AppColors.brandStrong,
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    hintText: widget.hintText,
                    hintStyle: AppText.body.copyWith(
                      fontSize: 14,
                      color: AppColors.ink4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.errorText != null) ...[
          const SizedBox(height: AppSpace.x6),
          Text(
            widget.errorText!,
            style: AppText.meta.copyWith(color: AppColors.danger),
          ),
        ],
      ],
    );
  }
}
