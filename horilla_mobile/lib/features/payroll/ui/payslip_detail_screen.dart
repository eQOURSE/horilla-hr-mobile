import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../data/payroll_api.dart';
import '../data/payroll_models.dart';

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

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail, required this.symbol});

  final PayslipDetail detail;
  final String? symbol;

  @override
  Widget build(BuildContext context) {
    final summary = detail.summary;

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

        if (detail.earnings.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x16),
          _ComponentCard(
            label: 'Earnings',
            labelColor: AppColors.success,
            components: detail.earnings,
            total: summary.grossPay,
            totalLabel: 'Gross pay',
            symbol: symbol,
          ),
        ],

        if (detail.deductions.isNotEmpty) ...[
          const SizedBox(height: AppSpace.x12),
          _ComponentCard(
            label: 'Deductions',
            labelColor: AppColors.danger,
            components: detail.deductions,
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
