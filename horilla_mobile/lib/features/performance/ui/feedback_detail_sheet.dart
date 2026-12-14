import 'package:flutter/material.dart';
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

Future<void> showFeedbackDetailSheet(
  BuildContext context,
  FeedbackItem feedback,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadii.card)),
    ),
    builder: (context) => _FeedbackDetailSheet(feedback: feedback),
  );
}

class _FeedbackDetailSheet extends ConsumerStatefulWidget {
  const _FeedbackDetailSheet({required this.feedback});

  final FeedbackItem feedback;

  @override
  ConsumerState<_FeedbackDetailSheet> createState() =>
      _FeedbackDetailSheetState();
}

class _FeedbackDetailSheetState extends ConsumerState<_FeedbackDetailSheet> {
  final Map<int, TextEditingController> _controllers = {};
  int? _submittingQuestionId;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(int questionId) =>
      _controllers.putIfAbsent(questionId, TextEditingController.new);

  Future<void> _submitAnswer(int questionId) async {
    final text = _controllerFor(questionId).text.trim();
    if (text.isEmpty || _submittingQuestionId != null) return;
    setState(() => _submittingQuestionId = questionId);
    try {
      await ref
          .read(performanceApiProvider)
          .submitFeedbackAnswer(
            feedbackId: widget.feedback.id,
            questionId: questionId,
            answer: text,
          );
      _controllerFor(questionId).clear();
      ref.invalidate(
        feedbackDetailProvider((
          feedbackId: widget.feedback.id,
          templateId: widget.feedback.questionTemplateId,
        )),
      );
      if (mounted) {
        ref.read(toastProvider.notifier).show('Response submitted.');
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _submittingQuestionId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final args = (
      feedbackId: widget.feedback.id,
      templateId: widget.feedback.questionTemplateId,
    );
    final detail = ref.watch(feedbackDetailProvider(args));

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
                      widget.feedback.reviewCycle,
                      style: AppText.appBarTitle.copyWith(fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: AppSpace.x8),
                  StatusChip(
                    widget.feedback.status,
                    tone: performanceStatusTone(widget.feedback.status),
                  ),
                ],
              ),
              if (widget.feedback.questionTemplateTitle.isNotEmpty) ...[
                const SizedBox(height: AppSpace.x4),
                Text(
                  widget.feedback.questionTemplateTitle,
                  style: AppText.meta,
                ),
              ],
              const SizedBox(height: AppSpace.x16),
              _buildBody(detail, args),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody(
    AsyncValue<FeedbackDetailData> detail,
    ({int feedbackId, int? templateId}) args,
  ) {
    final data = detail.value;
    if (data == null) {
      if (detail.error != null) {
        final err = detail.error;
        return ErrorStateCard(
          failure: err is ApiFailure ? err : const ApiUnknown(),
          onRetry: () => ref.invalidate(feedbackDetailProvider(args)),
        );
      }
      return AppCard(
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: AppColors.line2,
            borderRadius: BorderRadius.circular(AppRadii.tile),
          ),
        ),
      );
    }

    if (data.questions.isEmpty && data.answers.isEmpty) {
      return AppCard(
        child: Text(
          'No questions or responses recorded for this feedback cycle yet.',
          style: AppText.meta,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (data.questions.isNotEmpty) ...[
          const EyebrowLabel('Questions'),
          const SizedBox(height: AppSpace.x8),
          for (var i = 0; i < data.questions.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.x10),
            _QuestionCard(
              question: data.questions[i],
              answers: data.answers
                  .where((a) => a.questionId == data.questions[i].id)
                  .toList(growable: false),
              canRespond: !widget.feedback.isClosed,
              controller: _controllerFor(data.questions[i].id),
              submitting: _submittingQuestionId == data.questions[i].id,
              onSubmit: () => _submitAnswer(data.questions[i].id),
            ),
          ],
        ] else ...[
          const EyebrowLabel('Responses'),
          const SizedBox(height: AppSpace.x8),
          for (var i = 0; i < data.answers.length; i++) ...[
            if (i > 0) const SizedBox(height: AppSpace.x8),
            AppCard(
              padding: const EdgeInsets.all(AppSpace.x12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (data.answers[i].questionText.isNotEmpty) ...[
                    Text(
                      data.answers[i].questionText,
                      style: AppText.cardTitle.copyWith(fontSize: 13),
                    ),
                    const SizedBox(height: AppSpace.x4),
                  ],
                  Text(data.answers[i].answerText, style: AppText.body),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.answers,
    required this.canRespond,
    required this.controller,
    required this.submitting,
    required this.onSubmit,
  });

  final FeedbackQuestionItem question;
  final List<FeedbackAnswerItem> answers;
  final bool canRespond;
  final TextEditingController controller;
  final bool submitting;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            question.question,
            style: AppText.cardTitle.copyWith(fontSize: 14),
          ),
          if (answers.isNotEmpty) ...[
            const SizedBox(height: AppSpace.x8),
            for (final a in answers) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: AppSpace.x6),
                padding: const EdgeInsets.all(AppSpace.x10),
                decoration: BoxDecoration(
                  color: AppColors.bg2,
                  borderRadius: BorderRadius.circular(AppRadii.field),
                  border: Border.all(color: AppColors.line2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (a.employeeName.isNotEmpty) ...[
                      Text(
                        a.employeeName,
                        style: AppText.meta.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(a.answerText, style: AppText.body),
                  ],
                ),
              ),
            ],
          ],
          if (canRespond) ...[
            const SizedBox(height: AppSpace.x8),
            TextField(
              controller: controller,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'Write your response...',
                hintStyle: AppText.meta,
                filled: true,
                fillColor: AppColors.bg2,
                contentPadding: const EdgeInsets.all(AppSpace.x10),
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
            const SizedBox(height: AppSpace.x8),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: submitting ? 'Submitting...' : 'Submit',
                compact: true,
                expand: false,
                onPressed: submitting ? null : onSubmit,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
