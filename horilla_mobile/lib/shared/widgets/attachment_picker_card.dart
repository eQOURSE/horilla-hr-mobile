import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/tokens.dart';
import '../utils/attachment_picker.dart';
import 'app_button.dart';
import 'app_card.dart';
import 'app_primitives.dart';

/// Clean v2 card for attaching a photo or PDF document to a leave or expense
/// request, with animated transitions and dynamic text-scale wrapping.
class AttachmentPickerCard extends StatelessWidget {
  const AttachmentPickerCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.attachment,
    required this.onPickFile,
    required this.onCapturePhoto,
    required this.onRemove,
    this.requiredField = false,
    this.busy = false,
    this.errorText,
  });

  final String title;
  final String subtitle;
  final PickedAttachment? attachment;
  final VoidCallback onPickFile;
  final VoidCallback onCapturePhoto;
  final VoidCallback onRemove;
  final bool requiredField;
  final bool busy;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackButtons = textScale > 1.35;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppCard(
          borderColor: errorText != null
              ? AppColors.danger
              : AppColors.cardBorder,
          child: AnimatedSize(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: EyebrowLabel(title)),
                    const SizedBox(width: AppSpace.x8),
                    StatusChip(
                      requiredField ? 'Required' : 'Optional',
                      tone: requiredField
                          ? StatusTone.warning
                          : StatusTone.neutral,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.x6),
                Text(subtitle, style: AppText.meta),
                const SizedBox(height: AppSpace.x12),
                AnimatedSwitcher(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  child: attachment == null
                      ? _EmptyPickerControls(
                          key: const ValueKey('empty-attachment'),
                          stackButtons: stackButtons,
                          busy: busy,
                          onPickFile: () {
                            HapticFeedback.selectionClick();
                            onPickFile();
                          },
                          onCapturePhoto: () {
                            HapticFeedback.selectionClick();
                            onCapturePhoto();
                          },
                        )
                      : _SelectedAttachmentPill(
                          key: ValueKey(attachment!.path),
                          attachment: attachment!,
                          onRemove: () {
                            HapticFeedback.selectionClick();
                            onRemove();
                          },
                        ),
                ),
              ],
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

class _EmptyPickerControls extends StatelessWidget {
  const _EmptyPickerControls({
    super.key,
    required this.stackButtons,
    required this.busy,
    required this.onPickFile,
    required this.onCapturePhoto,
  });

  final bool stackButtons;
  final bool busy;
  final VoidCallback onPickFile;
  final VoidCallback onCapturePhoto;

  @override
  Widget build(BuildContext context) {
    if (stackButtons) {
      return Column(
        children: [
          AppButton(
            label: busy ? 'Opening...' : 'Choose file / PDF',
            icon: Icons.attach_file_rounded,
            tone: AppButtonTone.quiet,
            compact: true,
            onPressed: busy ? null : onPickFile,
          ),
          const SizedBox(height: AppSpace.x8),
          AppButton(
            label: 'Take photo',
            icon: Icons.photo_camera_outlined,
            tone: AppButtonTone.quiet,
            compact: true,
            onPressed: busy ? null : onCapturePhoto,
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: busy ? 'Opening...' : 'Choose file',
            icon: Icons.attach_file_rounded,
            tone: AppButtonTone.quiet,
            compact: true,
            onPressed: busy ? null : onPickFile,
          ),
        ),
        const SizedBox(width: AppSpace.x10),
        Expanded(
          child: AppButton(
            label: 'Take photo',
            icon: Icons.photo_camera_outlined,
            tone: AppButtonTone.quiet,
            compact: true,
            onPressed: busy ? null : onCapturePhoto,
          ),
        ),
      ],
    );
  }
}

class _SelectedAttachmentPill extends StatelessWidget {
  const _SelectedAttachmentPill({
    super.key,
    required this.attachment,
    required this.onRemove,
  });

  final PickedAttachment attachment;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.x12,
        AppSpace.x10,
        AppSpace.x6,
        AppSpace.x10,
      ),
      decoration: BoxDecoration(
        color: AppColors.bg2,
        borderRadius: BorderRadius.circular(AppRadii.tile),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.brandTint,
              borderRadius: BorderRadius.circular(AppRadii.avatar),
            ),
            child: Icon(
              attachment.isPdf
                  ? Icons.picture_as_pdf_outlined
                  : Icons.image_outlined,
              size: 18,
              color: AppColors.brandStrong,
            ),
          ),
          const SizedBox(width: AppSpace.x10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  attachment.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.cardTitle.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 2),
                Text(attachment.formattedSize, style: AppText.meta),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove attachment',
            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: AppColors.ink3,
            ),
            onPressed: onRemove,
          ),
        ],
      ),
    );
  }
}
