/// Helpdesk v2 Ticket Detail & Reply Conversation Thread screen.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/helpdesk_api.dart';
import '../data/helpdesk_models.dart';
import 'helpdesk_widgets.dart';

class TicketDetailScreen extends ConsumerStatefulWidget {
  const TicketDetailScreen({
    super.key,
    required this.ticketId,
    this.initialTicket,
  });

  final int ticketId;
  final SupportTicket? initialTicket;

  @override
  ConsumerState<TicketDetailScreen> createState() => _TicketDetailScreenState();
}

class _TicketDetailScreenState extends ConsumerState<TicketDetailScreen> {
  final _replyController = TextEditingController();
  bool _sendingReply = false;
  bool _updatingStatus = false;

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  Future<void> _sendReply() async {
    final text = _replyController.text.trim();
    if (text.isEmpty || _sendingReply) return;
    HapticFeedback.selectionClick();
    setState(() => _sendingReply = true);
    try {
      await ref.read(helpdeskApiProvider).sendReply(widget.ticketId, text);
      if (!mounted) return;
      _replyController.clear();
      ref.invalidate(ticketDetailProvider(widget.ticketId));
      ref.invalidate(supportInboxProvider);
      ref
          .read(toastProvider.notifier)
          .show('Reply sent', tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _sendingReply = false);
    }
  }

  Future<void> _updateStatus(String status) async {
    if (_updatingStatus) return;
    HapticFeedback.selectionClick();
    setState(() => _updatingStatus = true);
    try {
      await ref.read(helpdeskApiProvider).updateStatus(widget.ticketId, status);
      if (!mounted) return;
      ref.invalidate(ticketDetailProvider(widget.ticketId));
      ref.invalidate(supportInboxProvider);
      ref
          .read(toastProvider.notifier)
          .show('Ticket updated', tone: ToastTone.success);
    } on ApiFailure catch (e) {
      if (!mounted) return;
      ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _updatingStatus = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final detailAsync = ref.watch(ticketDetailProvider(widget.ticketId));
    final fallback = widget.initialTicket;
    final detail =
        detailAsync.value ??
        (detailAsync.error is ApiNotFound && fallback != null
            ? TicketDetailData(
                ticket: fallback,
                replies: const [],
                isAssignee: fallback.isAssignee,
                personalStatus: fallback.myStatus,
                threadUnsupported: true,
              )
            : null);

    final ticket = detail?.ticket ?? fallback;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Ticket #${widget.ticketId}',
            subtitle: ticket == null || ticket.category.isEmpty
                ? null
                : ticket.category.toUpperCase(),
            onBack: () => context.canPop()
                ? context.pop()
                : context.go('/requests/helpdesk'),
            trailing: ticket == null
                ? null
                : StatusChip(
                    ticket.statusLabel,
                    tone: ticketStatusTone(ticket.status),
                  ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(ticketDetailProvider(widget.ticketId).future),
              child: _body(detailAsync, detail),
            ),
          ),
          if (detail != null && !detail.threadUnsupported)
            _ReplyComposerBar(
              controller: _replyController,
              sending: _sendingReply,
              onSend: _sendReply,
            ),
        ],
      ),
    );
  }

  Widget _body(
    AsyncValue<TicketDetailData> detailAsync,
    TicketDetailData? detail,
  ) {
    if (detail != null) {
      return _DetailBody(
        detail: detail,
        updatingStatus: _updatingStatus,
        onStatusSelected: _updateStatus,
      );
    }
    final error = detailAsync.error;
    if (error != null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpace.screen),
        children: [
          ErrorStateCard(
            failure: error is ApiFailure ? error : const ApiUnknown(),
            onRetry: () =>
                ref.invalidate(ticketDetailProvider(widget.ticketId)),
          ),
        ],
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 170),
        SizedBox(height: AppSpace.x14),
        AppCard.skeleton(height: 140),
        SizedBox(height: AppSpace.x14),
        AppCard.skeleton(height: 120),
      ],
    );
  }
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({
    required this.detail,
    required this.updatingStatus,
    required this.onStatusSelected,
  });

  final TicketDetailData detail;
  final bool updatingStatus;
  final Future<void> Function(String status) onStatusSelected;

  @override
  Widget build(BuildContext context) {
    final ticket = detail.ticket;
    final assignees = ticket.assignees;
    final multiAssigned = assignees.length > 1;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ticket.title,
                style: AppText.cardTitle.copyWith(fontSize: 17, height: 1.25),
              ),
              const SizedBox(height: AppSpace.x6),
              Text(
                ticket.createdAt != null
                    ? 'Raised by ${ticket.employeeName} · ${formatDateTime(ticket.createdAt!)}'
                    : 'Raised by ${ticket.employeeName}',
                style: AppText.meta,
              ),
              const SizedBox(height: AppSpace.x10),
              TicketMetaBadges(
                ticket: ticket,
                showNormalPriority: true,
                showReplyCount: false,
              ),
              const SizedBox(height: AppSpace.x12),
              const Divider(height: 1, color: AppColors.line2),
              const SizedBox(height: AppSpace.x12),
              SelectableText(
                ticket.description,
                style: AppText.body.copyWith(color: AppColors.ink),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x14),
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(child: EyebrowLabel('Progress')),
                  if (detail.isAssignee)
                    Pressable(
                      onTap: updatingStatus
                          ? null
                          : () async {
                              final picked = await showTicketStatusSheet(
                                context,
                                statuses: defaultTicketStatuses,
                                currentStatus: detail.personalStatus,
                              );
                              if (picked != null) {
                                await onStatusSelected(picked);
                              }
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        child: Text(
                          'Change status',
                          style: AppText.meta.copyWith(
                            color: AppColors.brandStrong,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              if (multiAssigned) ...[
                const SizedBox(height: AppSpace.x4),
                Text(
                  'Everyone assigned gets a notification. The ticket stays open until each person marks their part complete.',
                  style: AppText.meta,
                ),
              ],
              const SizedBox(height: AppSpace.x12),
              if (assignees.isEmpty)
                _AssigneeProgressRow(
                  name: ticket.assigneeName.isEmpty
                      ? 'Support contact'
                      : ticket.assigneeName,
                  status: ticket.status,
                  statusLabel: ticket.statusLabel,
                )
              else
                for (var i = 0; i < assignees.length; i++) ...[
                  if (i > 0) const SizedBox(height: AppSpace.x8),
                  _AssigneeProgressRow(
                    name: assignees[i].name,
                    status: assignees[i].status,
                    statusLabel: assignees[i].statusLabel,
                    completedAt: assignees[i].completedAt,
                  ),
                ],
              if (detail.isAssignee && detail.personalStatus != 'resolved') ...[
                const SizedBox(height: AppSpace.x14),
                Row(
                  children: [
                    if (detail.personalStatus == 'new') ...[
                      Expanded(
                        child: AppButton(
                          label: updatingStatus ? 'Saving…' : 'Start work',
                          compact: true,
                          tone: AppButtonTone.quiet,
                          onPressed: updatingStatus
                              ? null
                              : () => onStatusSelected('in_progress'),
                        ),
                      ),
                      const SizedBox(width: AppSpace.x10),
                    ],
                    Expanded(
                      child: AppButton(
                        label: updatingStatus ? 'Saving…' : 'Mark complete',
                        compact: true,
                        onPressed: updatingStatus
                            ? null
                            : () => onStatusSelected('resolved'),
                      ),
                    ),
                  ],
                ),
              ] else if (detail.isAssignee &&
                  detail.personalStatus == 'resolved') ...[
                const SizedBox(height: AppSpace.x12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpace.x12,
                    vertical: AppSpace.x8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.successBg,
                    borderRadius: BorderRadius.circular(AppRadii.tile),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                        color: AppColors.success,
                      ),
                      const SizedBox(width: AppSpace.x8),
                      Expanded(
                        child: Text(
                          'You completed your part.',
                          style: AppText.meta.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.x20),
        EyebrowLabel(
          detail.threadUnsupported
              ? 'Conversation'
              : 'Conversation (${detail.replies.length})',
        ),
        const SizedBox(height: AppSpace.x10),
        if (detail.threadUnsupported)
          AppCard(
            background: AppColors.warningBg,
            borderColor: AppColors.warningBorder,
            padding: const EdgeInsets.all(AppSpace.x14),
            child: Text(
              'Live replies require the latest server update. Update the server to read and post replies here.',
              style: AppText.body.copyWith(color: AppColors.warningInk),
            ),
          )
        else if (detail.replies.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x16),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppColors.bg2,
                    borderRadius: BorderRadius.circular(AppRadii.avatar),
                  ),
                  child: const Icon(
                    Icons.forum_outlined,
                    size: 18,
                    color: AppColors.ink3,
                  ),
                ),
                const SizedBox(width: AppSpace.x12),
                Expanded(
                  child: Text(
                    'No replies yet. Send a message below to update everyone on this ticket.',
                    style: AppText.body.copyWith(color: AppColors.ink3),
                  ),
                ),
              ],
            ),
          )
        else
          for (final reply in detail.replies) ...[
            _ReplyBubble(reply: reply),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }
}

class _AssigneeProgressRow extends StatelessWidget {
  const _AssigneeProgressRow({
    required this.name,
    required this.status,
    required this.statusLabel,
    this.completedAt,
  });

  final String name;
  final String status;
  final String statusLabel;
  final DateTime? completedAt;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.avatar - 2),
          ),
          child: Text(
            employeeInitials(name),
            style: AppText.meta.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.ink2,
            ),
          ),
        ),
        const SizedBox(width: AppSpace.x10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: AppText.cardTitle.copyWith(fontSize: 13.5)),
              if (completedAt != null)
                Text(
                  'Completed ${formatDateTime(completedAt!)}',
                  style: AppText.meta,
                ),
            ],
          ),
        ),
        const SizedBox(width: AppSpace.x8),
        StatusChip(statusLabel, tone: ticketStatusTone(status)),
      ],
    );
  }
}

class _ReplyBubble extends StatelessWidget {
  const _ReplyBubble({required this.reply});

  final TicketReply reply;

  @override
  Widget build(BuildContext context) {
    final mine = reply.isMine;
    return AppCard(
      background: mine ? AppColors.brandTint : AppColors.surface,
      borderColor: mine ? AppColors.brandTintBorder : AppColors.cardBorder,
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: mine ? AppColors.brandStrong : AppColors.bg2,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  employeeInitials(reply.authorName),
                  style: AppText.meta.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: mine ? AppColors.surface : AppColors.ink2,
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              Expanded(
                child: Text(
                  mine ? '${reply.authorName} · You' : reply.authorName,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 13,
                    color: mine ? AppColors.brandTintInk : AppColors.ink,
                  ),
                ),
              ),
              if (reply.createdAt != null)
                Text(
                  formatDateTime(reply.createdAt!),
                  style: AppText.meta.copyWith(fontSize: 11),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.x8),
          SelectableText(
            reply.message,
            style: AppText.body.copyWith(color: AppColors.ink),
          ),
        ],
      ),
    );
  }
}

class _ReplyComposerBar extends StatefulWidget {
  const _ReplyComposerBar({
    required this.controller,
    required this.sending,
    required this.onSend,
  });

  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  State<_ReplyComposerBar> createState() => _ReplyComposerBarState();
}

class _ReplyComposerBarState extends State<_ReplyComposerBar> {
  bool _hasText = false;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.trim().isNotEmpty;
    widget.controller.addListener(_onChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    final next = widget.controller.text.trim().isNotEmpty;
    if (next != _hasText) setState(() => _hasText = next);
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _hasText && !widget.sending;
    return Container(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.line2)),
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x10,
        AppSpace.screen,
        AppSpace.x10 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpace.x14,
                vertical: AppSpace.x10,
              ),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(AppRadii.field),
                border: Border.all(color: AppColors.line),
              ),
              child: TextField(
                controller: widget.controller,
                enabled: !widget.sending,
                minLines: 1,
                maxLines: 4,
                maxLength: 2000,
                textInputAction: TextInputAction.newline,
                style: AppText.body.copyWith(color: AppColors.ink),
                cursorColor: AppColors.brandStrong,
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  hintText: 'Write a reply…',
                  hintStyle: AppText.body.copyWith(color: AppColors.ink4),
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpace.x10),
          Semantics(
            button: true,
            enabled: canSend,
            label: 'Send reply',
            excludeSemantics: true,
            child: Pressable(
              onTap: canSend ? widget.onSend : null,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: kMinHitTarget,
                height: kMinHitTarget,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: canSend ? AppColors.brandStrong : AppColors.bg2,
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                child: widget.sending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.surface,
                        ),
                      )
                    : Icon(
                        Icons.send_rounded,
                        size: 20,
                        color: canSend ? AppColors.surface : AppColors.ink4,
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
