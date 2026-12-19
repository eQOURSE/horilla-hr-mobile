import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/utils/pdf_file_actions.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/toast.dart';
import '../data/payroll_api.dart';
import '../data/payroll_models.dart';

enum _PdfAction { download, share, open }

class PayslipDetailScreen extends ConsumerWidget {
  const PayslipDetailScreen({super.key, required this.payslipId});

  final int payslipId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final payslip = ref.watch(payslipProvider(payslipId));
    final symbol = ref.watch(currencySymbolProvider);
    final loaded = payslip.value;

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: loaded == null
                ? 'Payslip'
                : DateFormat('MMMM yyyy').format(loaded.summary.endDate),
            onBack: () => context.pop(),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () async =>
                  ref.refresh(payslipProvider(payslipId).future),
              child: _body(context, ref, payslip, symbol),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<PayslipDetail> payslip,
    String? symbol,
  ) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final data = payslip.value;
    final Widget child;
    final Key key;
    if (data != null) {
      key = const ValueKey('payslip-data');
      child = _DetailBody(detail: data, symbol: symbol);
    } else if (payslip.error != null) {
      final error = payslip.error;
      key = const ValueKey('payslip-error');
      child = ErrorStateCard(
        failure: error is ApiFailure ? error : const ApiUnknown(),
        onRetry: () => ref.invalidate(payslipProvider(payslipId)),
      );
    } else {
      key = const ValueKey('payslip-loading');
      child = const _DetailSkeleton();
    }

    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(key: key, child: child),
    );
  }
}

class _DetailBody extends ConsumerStatefulWidget {
  const _DetailBody({required this.detail, required this.symbol});

  final PayslipDetail detail;
  final String? symbol;

  @override
  ConsumerState<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends ConsumerState<_DetailBody> {
  _PdfAction? _busyAction;
  String? _cachedFilePath;
  String? _savedLocation;

  @override
  void didUpdateWidget(covariant _DetailBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.detail, widget.detail)) {
      _cachedFilePath = null;
      _savedLocation = null;
    }
  }

  String get _fileName {
    final period = DateFormat('yyyy-MM').format(widget.detail.summary.endDate);
    return sanitizePdfFileName('payslip-$period-${widget.detail.summary.id}');
  }

  String get _shareSubject {
    final month = DateFormat('MMMM yyyy').format(widget.detail.summary.endDate);
    return 'eQOURSE Work Payslip — $month';
  }

  Future<String> _ensureTempPdf() async {
    final existing = _cachedFilePath;
    if (existing != null) return existing;

    final bytes = await ref
        .read(payrollApiProvider)
        .fetchPayslipPdf(widget.detail.summary.id);
    final path = await ref
        .read(pdfFileActionsProvider)
        .writeTempPdf(bytes: bytes, fileName: _fileName);
    if (mounted) {
      setState(() => _cachedFilePath = path);
    }
    return path;
  }

  Future<void> _downloadPdf() async {
    if (_busyAction != null) return;
    HapticFeedback.selectionClick();
    setState(() => _busyAction = _PdfAction.download);
    try {
      final path = await _ensureTempPdf();
      final location = await ref
          .read(pdfFileActionsProvider)
          .saveToDownloads(filePath: path, fileName: _fileName);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() => _savedLocation = location);
      ref.read(toastProvider.notifier).show('Saved PDF ($location).');
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    } catch (_) {
      if (mounted) {
        ref
            .read(toastProvider.notifier)
            .show('Could not save payslip PDF.', tone: ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _sharePdf() async {
    if (_busyAction != null) return;
    HapticFeedback.selectionClick();
    setState(() => _busyAction = _PdfAction.share);
    try {
      final path = await _ensureTempPdf();
      await ref
          .read(pdfFileActionsProvider)
          .sharePdf(filePath: path, subject: _shareSubject);
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    } catch (_) {
      if (mounted) {
        ref
            .read(toastProvider.notifier)
            .show('Could not share payslip PDF.', tone: ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _openPdf() async {
    if (_busyAction != null) return;
    HapticFeedback.selectionClick();
    setState(() => _busyAction = _PdfAction.open);
    try {
      final path = await _ensureTempPdf();
      final actions = ref.read(pdfFileActionsProvider);
      final opened = await actions.openPdf(filePath: path);
      if (!opened && mounted) {
        await actions.sharePdf(filePath: path, subject: _shareSubject);
      }
    } on ApiFailure catch (e) {
      if (mounted) {
        ref.read(toastProvider.notifier).show(e.message, tone: ToastTone.error);
      }
    } catch (_) {
      if (mounted) {
        ref
            .read(toastProvider.notifier)
            .show('Could not open payslip PDF.', tone: ToastTone.error);
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = widget.detail.summary;
    final symbol = widget.symbol;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x18,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const EyebrowLabel('Net pay'),
              const SizedBox(height: AppSpace.x10),
              Text(
                Money(summary.netPay, symbol: symbol).formatted,
                style: AppText.heroNumber,
              ),
              if (summary.daysLine != null || summary.bankLast4 != null) ...[
                const SizedBox(height: AppSpace.x6),
                Text(
                  [
                    if (summary.daysLine != null) summary.daysLine!,
                    if (summary.bankLast4 != null) '••${summary.bankLast4}',
                  ].join(' · '),
                  style: AppText.meta,
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: AppSpace.x12),
        _PayslipPdfActionCard(
          busyAction: _busyAction,
          savedLocation: _savedLocation,
          reduceMotion: reduceMotion,
          onDownload: _downloadPdf,
          onShare: _sharePdf,
          onOpen: _openPdf,
        ),

        if (widget.detail.earnings.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          _ComponentCard(
            label: 'Earnings',
            labelColor: AppColors.success,
            components: widget.detail.earnings,
            total: summary.grossPay,
            totalLabel: 'Gross pay',
            symbol: symbol,
          ),
        ],

        if (widget.detail.deductions.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x12),
          _ComponentCard(
            label: 'Deductions',
            labelColor: AppColors.danger,
            components: widget.detail.deductions,
            total: summary.deduction,
            totalLabel: 'Total deductions',
            symbol: symbol,
          ),
        ],

        const SizedBox(height: AppSpace.x16),
        Text(
          'Paid days are derived from your hour account. If something looks '
          'wrong, raise it with payroll in Helpdesk.',
          style: AppText.meta,
        ),
        const SizedBox(height: AppSpace.x12),
        AppButton(
          label: 'Ask payroll in Helpdesk',
          tone: AppButtonTone.quiet,
          icon: Icons.support_agent_outlined,
          onPressed: () => context.push('/requests/helpdesk'),
        ),
      ],
    );
  }
}

class _PayslipPdfActionCard extends StatelessWidget {
  const _PayslipPdfActionCard({
    required this.busyAction,
    required this.savedLocation,
    required this.reduceMotion,
    required this.onDownload,
    required this.onShare,
    required this.onOpen,
  });

  final _PdfAction? busyAction;
  final String? savedLocation;
  final bool reduceMotion;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final isBusy = busyAction != null;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final stackButtons = textScale > 1.35;

    return AppCard(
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
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.brandTint,
                    borderRadius: BorderRadius.circular(AppRadii.avatar),
                  ),
                  child: const Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 20,
                    color: AppColors.brandStrong,
                  ),
                ),
                const SizedBox(width: AppSpace.x12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Official payslip PDF', style: AppText.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        'Save a copy to your phone or share it cleanly.',
                        style: AppText.meta,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            AnimatedSwitcher(
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              child: savedLocation == null
                  ? const SizedBox.shrink()
                  : Padding(
                      key: ValueKey(savedLocation),
                      padding: const EdgeInsets.only(top: AppSpace.x12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x12,
                          vertical: AppSpace.x10,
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
                                'Saved to $savedLocation',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.meta.copyWith(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpace.x8),
                            TextButton(
                              onPressed: isBusy ? null : onOpen,
                              style: TextButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                foregroundColor: AppColors.success,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpace.x8,
                                ),
                              ),
                              child: Text(
                                busyAction == _PdfAction.open
                                    ? 'Opening...'
                                    : 'Open',
                                style: AppText.meta.copyWith(
                                  color: AppColors.success,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: AppSpace.x14),
            if (stackButtons) ...[
              AppButton(
                label: busyAction == _PdfAction.download
                    ? 'Downloading...'
                    : 'Download PDF',
                icon: Icons.download_rounded,
                compact: true,
                onPressed: isBusy ? null : onDownload,
              ),
              const SizedBox(height: AppSpace.x8),
              AppButton(
                label: busyAction == _PdfAction.share
                    ? 'Preparing...'
                    : 'Share PDF',
                icon: Icons.ios_share_rounded,
                tone: AppButtonTone.quiet,
                compact: true,
                onPressed: isBusy ? null : onShare,
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: busyAction == _PdfAction.download
                          ? 'Downloading...'
                          : 'Download PDF',
                      icon: Icons.download_rounded,
                      compact: true,
                      onPressed: isBusy ? null : onDownload,
                    ),
                  ),
                  const SizedBox(width: AppSpace.x10),
                  Expanded(
                    child: AppButton(
                      label: busyAction == _PdfAction.share
                          ? 'Preparing...'
                          : 'Share PDF',
                      icon: Icons.ios_share_rounded,
                      tone: AppButtonTone.quiet,
                      compact: true,
                      onPressed: isBusy ? null : onShare,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ComponentCard extends StatelessWidget {
  const _ComponentCard({
    required this.label,
    required this.labelColor,
    required this.components,
    required this.total,
    required this.totalLabel,
    required this.symbol,
  });

  final String label;
  final Color labelColor;
  final List<PayComponent> components;
  final double total;
  final String totalLabel;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          EyebrowLabel(label, color: labelColor),
          const SizedBox(height: AppSpace.x12),
          for (final component in components)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.x10),
              child: Row(
                children: [
                  Expanded(child: Text(component.title, style: AppText.body)),
                  Text(
                    Money(component.amount, symbol: symbol).formatted,
                    style: AppText.mono.copyWith(fontSize: 12.5),
                  ),
                ],
              ),
            ),
          const Divider(height: AppSpace.x12, color: AppColors.line2),
          Row(
            children: [
              Expanded(
                child: Text(
                  totalLabel,
                  style: AppText.cardTitle.copyWith(fontSize: 13.5),
                ),
              ),
              Text(
                Money(total, symbol: symbol).formatted,
                style: AppText.mono.copyWith(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DetailSkeleton extends StatelessWidget {
  const _DetailSkeleton();

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x18,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: const [
        AppCard.skeleton(height: 130),
        SizedBox(height: AppSpace.x16),
        AppCard.skeleton(height: 180),
      ],
    );
  }
}
