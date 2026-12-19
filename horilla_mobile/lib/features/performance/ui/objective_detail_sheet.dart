import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/toast.dart';
import '../data/performance_api.dart';
import '../data/performance_models.dart';
import 'performance_screen.dart';

Future<void> showObjectiveDetailSheet(
  BuildContext context,
  EmployeeObjectiveItem objective,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.card)),
    ),
    builder: (context) => _ObjectiveDetailSheet(objective: objective),
  );
}

class _ObjectiveDetailSheet extends ConsumerStatefulWidget {
  const _ObjectiveDetailSheet({required this.objective});

  final EmployeeObjectiveItem objective;

  @override
  ConsumerState<_ObjectiveDetailSheet> createState() =>
      _ObjectiveDetailSheetState();
}

class _ObjectiveDetailSheetState extends ConsumerState<_ObjectiveDetailSheet> {
  final _commentController = TextEditingController();
  bool _postingComment = false;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _postComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _postingComment) return;
    setState(() => _postingComment = true);
    try {
      await ref
          .read(performanceApiProvider)
          .addComment(widget.objective.id, text);
      _commentController.clear();
      ref.invalidate(objectiveCommentsProvider(widget.objective.id));
      if (mounted) {
        ref.read(toastProvider.notifier).show('Comment added.');
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _postingComment = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyResults = ref.watch(
      objectiveKeyResultsProvider(widget.objective.id),
    );
    final comments = ref.watch(objectiveCommentsProvider(widget.objective.id));

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(
              AppSpace.screen,
              AppSpace.x12,
              AppSpace.screen,
              AppSpace.x28,
            ),
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.line,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.x14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      widget.objective.title,
                      style: AppText.appBarTitle.copyWith(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  StatusChip(
                    widget.objective.status,
                    tone: performanceStatusTone(widget.objective.status),
                  ),
                ],
              ),
              if (widget.objective.description.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x6),
                Text(widget.objective.description, style: AppText.body),
              ],
              const SizedBox(height: AppSpace.x16),
              const EyebrowLabel('Key Results'),
              const SizedBox(height: AppSpace.x8),
              _buildKeyResults(keyResults),
              const SizedBox(height: AppSpace.x20),
              const EyebrowLabel('Check-in Notes'),
              const SizedBox(height: AppSpace.x8),
              _buildComments(comments),
              const SizedBox(height: AppSpace.x12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _commentController,
                      minLines: 1,
                      maxLines: 3,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _postComment(),
                      decoration: InputDecoration(
                        hintText: 'Add a progress note...',
                        hintStyle: AppText.meta,
                        filled: true,
                        fillColor: AppColors.bg2,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x12,
                          vertical: AppSpace.x10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.field),
                          borderSide: const BorderSide(color: AppColors.line),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadii.field),
                          borderSide: const BorderSide(color: AppColors.line),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  IconButton.filled(
                    onPressed: _postingComment ? null : _postComment,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.brandStrong,
                      foregroundColor: AppColors.surface,
                    ),
                    icon: _postingComment
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.surface,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildKeyResults(AsyncValue<List<EmployeeKeyResultItem>> asyncKrs) {
    final items = asyncKrs.value;
    if (items == null) {
      if (asyncKrs.error != null) {
        final err = asyncKrs.error;
        return ErrorStateCard(
          failure: err is ApiFailure ? err : const ApiUnknown(),
          onRetry: () =>
              ref.invalidate(objectiveKeyResultsProvider(widget.objective.id)),
        );
      }
      return AppCard(
        child: Container(
          height: 54,
          decoration: BoxDecoration(
            color: AppColors.line2,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return AppCard(
        child: Text(
          'No key results linked to this objective yet.',
          style: AppText.meta,
        ),
      );
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x8),
          _KeyResultTile(
            keyResult: items[i],
            onUpdate: () => _openUpdateKrDialog(items[i]),
          ),
        ],
      ],
    );
  }

  Widget _buildComments(AsyncValue<List<ObjectiveCommentItem>> asyncComments) {
    final items = asyncComments.value;
    if (items == null) {
      if (asyncComments.error != null) {
        return Text('Could not load comments.', style: AppText.meta);
      }
      return AppCard(
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: AppColors.line2,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Text('No notes yet.', style: AppText.meta);
    }

    return Column(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.x8),
          AppCard(
            padding: const EdgeInsets.all(AppSpace.x12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (items[i].authorName.isNotEmpty) ...[
                  Text(
                    items[i].authorName,
                    style: AppText.meta.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink2,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(items[i].comment, style: AppText.body),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _openUpdateKrDialog(EmployeeKeyResultItem kr) async {
    final updated = await showDialog<bool>(
      context: context,
      builder: (context) => _UpdateKeyResultDialog(
        keyResult: kr,
        objectiveId: widget.objective.id,
      ),
    );
    if (updated == true && mounted) {
      ref.invalidate(objectiveKeyResultsProvider(widget.objective.id));
      ref.invalidate(performanceOverviewProvider);
    }
  }
}

class _KeyResultTile extends StatelessWidget {
  const _KeyResultTile({required this.keyResult, required this.onUpdate});

  final EmployeeKeyResultItem keyResult;
  final VoidCallback onUpdate;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  keyResult.title,
                  style: AppText.cardTitle.copyWith(fontSize: 14),
                ),
              ),
              const SizedBox(width: AppSpace.x8),
              StatusChip(
                keyResult.status,
                tone: performanceStatusTone(keyResult.status),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x8),
          Row(
            children: [
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: (keyResult.progressPercentage / 100).clamp(0.0, 1.0),
                    minHeight: 6,
                    backgroundColor: AppColors.line2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      performanceStatusColor(keyResult.status),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpace.x10),
              Text(
                '${keyResult.currentValue}/${keyResult.targetValue} ${keyResult.unitLabel}',
                style: AppText.mono.copyWith(
                  fontSize: 11,
                  color: AppColors.ink2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.x8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: onUpdate,
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                foregroundColor: AppColors.brandStrong,
              ),
              child: const Text('Update progress'),
            ),
          ),
        ],
      ),
    );
  }
}

class _UpdateKeyResultDialog extends ConsumerStatefulWidget {
  const _UpdateKeyResultDialog({
    required this.keyResult,
    required this.objectiveId,
  });

  final EmployeeKeyResultItem keyResult;
  final int objectiveId;

  @override
  ConsumerState<_UpdateKeyResultDialog> createState() =>
      _UpdateKeyResultDialogState();
}

class _UpdateKeyResultDialogState
    extends ConsumerState<_UpdateKeyResultDialog> {
  static const _statuses = [
    'Not Started',
    'On Track',
    'Behind',
    'At Risk',
    'Closed',
  ];

  late double _currentValue;
  late String _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final maxVal = widget.keyResult.targetValue > 0
        ? widget.keyResult.targetValue
        : 100;
    _currentValue = widget.keyResult.currentValue.toDouble().clamp(
      0,
      maxVal.toDouble(),
    );
    _status = _statuses.contains(widget.keyResult.status)
        ? widget.keyResult.status
        : 'On Track';
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final target = widget.keyResult.targetValue > 0
        ? widget.keyResult.targetValue
        : 100;
    final pct = ((_currentValue / target) * 100).round().clamp(0, 100);
    try {
      await ref
          .read(performanceApiProvider)
          .updateKeyResult(
            widget.keyResult.id,
            currentValue: _currentValue.round(),
            status: _status,
            progressPercentage: pct,
          );
      if (mounted) {
        ref.read(toastProvider.notifier).show('Key result updated.');
        Navigator.of(context).pop(true);
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxVal = widget.keyResult.targetValue > 0
        ? widget.keyResult.targetValue.toDouble()
        : 100.0;

    return AlertDialog(
      backgroundColor: AppColors.surface,
      title: Text(
        widget.keyResult.title,
        style: AppText.cardTitle.copyWith(fontSize: 16),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Current: ${_currentValue.round()} / ${maxVal.round()} ${widget.keyResult.unitLabel}',
            style: AppText.mono.copyWith(fontSize: 13, color: AppColors.ink),
          ),
          Slider(
            value: _currentValue,
            min: 0,
            max: maxVal,
            divisions: maxVal.round().clamp(1, 100),
            activeColor: AppColors.brandStrong,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              setState(() => _currentValue = v);
            },
          ),
          const SizedBox(height: AppSpace.x8),
          DropdownButtonFormField<String>(
            initialValue: _status,
            decoration: const InputDecoration(
              labelText: 'Status',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: _statuses
                .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                .toList(growable: false),
            onChanged: (v) {
              if (v != null) setState(() => _status = v);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: _saving ? 'Saving...' : 'Save',
          compact: true,
          expand: false,
          onPressed: _saving ? null : _save,
        ),
      ],
    );
  }
}
