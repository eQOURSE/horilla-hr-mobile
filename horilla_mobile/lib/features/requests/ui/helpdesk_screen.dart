import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_inset_field.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';

const _path = '/helpdesk/support/';
const _statuses = {
  'new': 'New',
  'in_progress': 'In progress',
  'resolved': 'Resolved',
};

final _supportProvider = FutureProvider.autoDispose<Map<String, dynamic>>((
  ref,
) async {
  try {
    final response = await ref
        .watch(apiClientProvider)
        .dio
        .get<Map<String, dynamic>>(_path);
    return response.data ?? const {};
  } on DioException catch (e) {
    final failure = e.error;
    throw failure is ApiFailure ? failure : const ApiUnknown();
  }
});

class HelpdeskScreen extends ConsumerStatefulWidget {
  const HelpdeskScreen({super.key});

  @override
  ConsumerState<HelpdeskScreen> createState() => _HelpdeskScreenState();
}

class _HelpdeskScreenState extends ConsumerState<HelpdeskScreen> {
  final _title = TextEditingController();
  final _description = TextEditingController();

  String? _category;
  String? _categoryError;
  String? _titleError;
  String? _descriptionError;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save(String path, Map<String, String> data) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(apiClientProvider).dio.post<dynamic>(path, data: data);
      if (!mounted) return;
      if (path == _path) {
        _title.clear();
        _description.clear();
        setState(() {
          _category = null;
          _categoryError = null;
          _titleError = null;
          _descriptionError = null;
        });
      }
      ref.invalidate(_supportProvider);
      ref
          .read(toastProvider.notifier)
          .show(
            path == _path ? 'Ticket created' : 'Ticket updated',
            tone: ToastTone.success,
          );
    } on DioException catch (error) {
      if (!mounted) return;
      final message = _extractError(error);
      setState(() => _error = message);
      ref.read(toastProvider.notifier).show(message, tone: ToastTone.error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _extractError(DioException error) {
    final body = error.response?.data;
    final errors = body is Map ? body['errors'] : null;
    if (errors is Map && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) return first.first.toString();
    }
    final failure = error.error;
    if (failure is ApiFailure) return failure.message;
    return 'Could not save the ticket. Please try again.';
  }

  void _submitTicket() {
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

    _save(_path, {
      'category': _category!,
      'title': title,
      'description': description,
    });
  }

  Future<void> _pickCategory(Map<String, String> categories) async {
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
                for (final entry in categories.entries) ...[
                  _SheetChoiceRow(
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

  Future<void> _pickStatus(int ticketId, String? currentStatus) async {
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
                'Update status',
                style: AppText.appBarTitle.copyWith(fontSize: 18),
              ),
              const SizedBox(height: AppSpace.x12),
              for (final status in _statuses.entries) ...[
                _SheetChoiceRow(
                  label: status.value,
                  selected: currentStatus == status.key,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    Navigator.of(sheetContext).pop(status.key);
                  },
                ),
                const SizedBox(height: AppSpace.x6),
              ],
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      await _save('$_path$ticketId/status/', {'status': picked});
    }
  }

  @override
  Widget build(BuildContext context) {
    final queue = ref.watch(_supportProvider);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Tickets',
            onBack: () =>
                context.canPop() ? context.pop() : context.go('/requests'),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async => ref.refresh(_supportProvider.future),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(queue),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<Map<String, dynamic>> queue) {
    final data = queue.value;
    if (data != null) return _queue(data);

    final error = queue.error;
    if (error != null) {
      return ErrorStateCard(
        key: const ValueKey('error'),
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(_supportProvider),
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
        AppCard.skeleton(height: 220),
        SizedBox(height: AppSpace.x20),
        AppCard.skeleton(height: 110),
        SizedBox(height: AppSpace.x12),
        AppCard.skeleton(height: 110),
      ],
    );
  }

  Widget _queue(Map<String, dynamic> data) {
    final rawCategories = data['categories'];
    final categories = rawCategories is Map
        ? rawCategories.map((k, v) => MapEntry('$k', '$v'))
        : const <String, String>{};
    final own = (data['tickets'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final assigned = (data['assigned'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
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
          const SizedBox(height: AppSpace.x14),
        ],
        AppCard(
          padding: const EdgeInsets.all(AppSpace.x16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Raise a ticket',
                style: AppText.cardTitle.copyWith(fontSize: 15.5),
              ),
              const SizedBox(height: AppSpace.x14),
              _CategoryPicker(
                label: _category == null ? null : categories[_category],
                errorText: _categoryError,
                onTap: _saving || categories.isEmpty
                    ? null
                    : () => _pickCategory(categories),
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
                onPressed: _saving ? null : _submitTicket,
              ),
            ],
          ),
        ),
        if (assigned.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x20),
          const EyebrowLabel('Assigned to me'),
          const SizedBox(height: AppSpace.x10),
          for (final ticket in assigned) ...[
            _TicketCard(
              ticket: ticket,
              assigned: true,
              busy: _saving,
              onUpdateStatus: ticket['id'] is int
                  ? () => _pickStatus(
                      ticket['id'] as int,
                      ticket['status']?.toString(),
                    )
                  : null,
            ),
            const SizedBox(height: AppSpace.x10),
          ],
        ],
        const SizedBox(height: AppSpace.x20),
        const EyebrowLabel('My tickets'),
        const SizedBox(height: AppSpace.x10),
        if (own.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: Column(
              children: [
                const EmptyStateIllustration(
                  kind: EmptyStateKind.emptyRequests,
                ),
                const SizedBox(height: AppSpace.x10),
                Text('You have no tickets yet.', style: AppText.body),
              ],
            ),
          )
        else
          for (final ticket in own) ...[
            _TicketCard(ticket: ticket, assigned: false, busy: _saving),
            const SizedBox(height: AppSpace.x10),
          ],
      ],
    );
  }
}

class _CategoryPicker extends StatelessWidget {
  const _CategoryPicker({
    required this.label,
    required this.errorText,
    required this.onTap,
  });

  final String? label;
  final String? errorText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: onTap != null,
          label: 'Category: ${label ?? 'Choose a category'}',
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
                        Text('CATEGORY', style: AppText.eyebrow),
                        const SizedBox(height: AppSpace.x6),
                        Text(
                          label ?? 'Choose a category',
                          style: AppText.cardTitle.copyWith(
                            fontSize: 16,
                            fontWeight: label == null
                                ? FontWeight.w400
                                : FontWeight.w500,
                            color: label == null
                                ? AppColors.ink4
                                : AppColors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.expand_more, color: AppColors.ink3),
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

class _SheetChoiceRow extends StatelessWidget {
  const _SheetChoiceRow({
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
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpace.x14,
            vertical: AppSpace.x10,
          ),
          decoration: BoxDecoration(
            color: selected ? AppColors.brandTint : AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppText.cardTitle.copyWith(
                    fontSize: 14,
                    color: selected ? AppColors.brandTintInk : AppColors.ink,
                  ),
                ),
              ),
              if (selected)
                const Icon(Icons.check, size: 18, color: AppColors.brandStrong),
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketCard extends StatefulWidget {
  const _TicketCard({
    required this.ticket,
    required this.assigned,
    required this.busy,
    this.onUpdateStatus,
  });

  final Map<String, dynamic> ticket;
  final bool assigned;
  final bool busy;
  final VoidCallback? onUpdateStatus;

  @override
  State<_TicketCard> createState() => _TicketCardState();
}

class _TicketCardState extends State<_TicketCard> {
  bool _expanded = false;

  StatusTone _tone(String? status) => switch (status?.toLowerCase()) {
    'resolved' => StatusTone.success,
    'in_progress' => StatusTone.info,
    _ => StatusTone.warning,
  };

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;
    final id = ticket['id'];
    final title = '${ticket['title'] ?? ''}';
    final statusLabel = '${ticket['status_label'] ?? 'New'}';
    final category = '${ticket['category'] ?? ''}';
    final description = '${ticket['description'] ?? ''}';
    final person = widget.assigned
        ? 'From ${ticket['employee_name']}'
        : 'Assigned to ${ticket['assignee_name']}';

    return AppCard(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _expanded = !_expanded);
      },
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
                      '#$id · ${category.toUpperCase()}',
                      style: AppText.eyebrow,
                    ),
                    const SizedBox(height: AppSpace.x4),
                    Text(
                      title,
                      style: AppText.cardTitle.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 2),
                    Text(person, style: AppText.meta),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              StatusChip(
                statusLabel,
                tone: _tone(ticket['status']?.toString()),
              ),
              const SizedBox(width: AppSpace.x4),
              AnimatedRotation(
                turns: _expanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                child: const Icon(
                  Icons.expand_more,
                  size: 20,
                  color: AppColors.ink4,
                ),
              ),
            ],
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Padding(
                    padding: const EdgeInsets.only(top: AppSpace.x12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(height: 1, color: AppColors.line2),
                        const SizedBox(height: AppSpace.x12),
                        Text(description, style: AppText.body),
                        if (widget.assigned &&
                            widget.onUpdateStatus != null) ...[
                          const SizedBox(height: AppSpace.x12),
                          AppButton(
                            label: 'Update status',
                            compact: true,
                            tone: AppButtonTone.quiet,
                            onPressed: widget.busy
                                ? null
                                : widget.onUpdateStatus,
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
