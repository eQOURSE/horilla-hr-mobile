import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_filter_chip.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/empty_state_illustration.dart';
import '../../../shared/widgets/error_state_card.dart';
import '../../../shared/widgets/pressable.dart';
import '../data/request_models.dart';
import '../data/requests_api.dart';

enum _Filter { all, pending, closed }

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  _Filter _filter = _Filter.all;

  @override
  Widget build(BuildContext context) {
    final inbox = ref.watch(requestInboxProvider);
    ref.watch(canRequestFlexibleWfhProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Requests',
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TopBarAction(
                  label: 'Payslips',
                  onTap: () => context.push('/requests/payslips'),
                ),
                const SizedBox(width: AppSpace.x4),
                _NewRequestButton(onTap: () => _openCreateSheet(context)),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              color: AppColors.brandStrong,
              onRefresh: () => Future.wait([
                ref.refresh(canRequestFlexibleWfhProvider.future),
                ref.refresh(requestInboxProvider.future),
              ]),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeOutCubic,
                child: _body(inbox),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body(AsyncValue<RequestInbox> inbox) {
    final data = inbox.value;
    if (data == null) {
      final error = inbox.error;
      if (error != null) {
        return ErrorStateCard(
          key: const ValueKey('error'),
          failure: error is ApiFailure ? error : const ApiUnknown(),
          onRetry: () => ref.invalidate(requestInboxProvider),
        );
      }
      return _RequestsSkeleton(
        key: const ValueKey('skeleton'),
        onTicketsTap: () => context.push('/requests/helpdesk'),
      );
    }

    final visible = switch (_filter) {
      _Filter.all => data.requests,
      _Filter.pending => data.open,
      _Filter.closed => data.closed,
    };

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
        _TicketsShortcut(onTap: () => context.push('/requests/helpdesk')),
        const SizedBox(height: AppSpace.x14),
        Wrap(
          spacing: AppSpace.x8,
          runSpacing: AppSpace.x8,
          children: [
            AppFilterChip(
              label: 'All ${data.requests.length}',
              selected: _filter == _Filter.all,
              onTap: () => setState(() => _filter = _Filter.all),
            ),
            AppFilterChip(
              label: 'Pending ${data.open.length}',
              selected: _filter == _Filter.pending,
              onTap: () => setState(() => _filter = _Filter.pending),
            ),
            AppFilterChip(
              label: 'Closed ${data.closed.length}',
              selected: _filter == _Filter.closed,
              onTap: () => setState(() => _filter = _Filter.closed),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.x16),
        if (visible.isEmpty)
          _EmptyRequests(filter: _filter)
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var i = 0; i < visible.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: AppColors.line2),
                  _RequestRow(request: visible[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }

  void _openCreateSheet(BuildContext context) {
    showModalBottomSheet<void>(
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
            maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.x20,
              0,
              AppSpace.x20,
              AppSpace.x20,
            ),
            child: Consumer(
              builder: (sheetContext, ref, _) {
                final canRequestWfh =
                    ref.watch(canRequestFlexibleWfhProvider).value ?? false;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'What do you need?',
                      style: AppText.appBarTitle.copyWith(fontSize: 18),
                    ),
                    const SizedBox(height: AppSpace.x16),
                    _CreateOption(
                      icon: Icons.schedule_outlined,
                      title: 'Shift / work type',
                      subtitle: 'Swap or change your work type',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/requests/shift-request');
                      },
                    ),
                    if (canRequestWfh) ...[
                      const SizedBox(height: AppSpace.x10),
                      _CreateOption(
                        icon: Icons.more_time,
                        title: 'Flexible WFH hours',
                        subtitle: 'Request a different work window',
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          context.push('/requests/flexible-wfh');
                        },
                      ),
                    ],
                    const SizedBox(height: AppSpace.x10),
                    _CreateOption(
                      icon: Icons.coffee_outlined,
                      title: 'Short break',
                      subtitle: 'Request a break outside lunch',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/requests/short-breaks');
                      },
                    ),
                    const SizedBox(height: AppSpace.x10),
                    _CreateOption(
                      icon: Icons.receipt_long_outlined,
                      title: 'Reimbursement',
                      subtitle: 'Claim an expense',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/requests/reimburse');
                      },
                    ),
                    const SizedBox(height: AppSpace.x10),
                    _CreateOption(
                      icon: Icons.devices_outlined,
                      title: 'Asset',
                      subtitle: 'Laptop, monitor…',
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        context.push('/requests/asset');
                      },
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TicketsShortcut extends StatelessWidget {
  const _TicketsShortcut({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Tickets, Helpdesk and IT support',
      excludeSemantics: true,
      child: AppCard(
        onTap: onTap,
        padding: const EdgeInsets.all(AppSpace.x14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.brandTint,
                borderRadius: BorderRadius.circular(AppRadii.avatar),
              ),
              child: const Icon(
                Icons.support_agent_outlined,
                size: 20,
                color: AppColors.brandStrong,
              ),
            ),
            const SizedBox(width: AppSpace.x12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tickets',
                    style: AppText.cardTitle.copyWith(fontSize: 14),
                  ),
                  const SizedBox(height: 2),
                  Text('Helpdesk & IT support', style: AppText.meta),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.ink4),
          ],
        ),
      ),
    );
  }
}

class _RequestsSkeleton extends StatelessWidget {
  const _RequestsSkeleton({super.key, required this.onTicketsTap});

  final VoidCallback onTicketsTap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.screen,
        AppSpace.x6,
        AppSpace.screen,
        AppSpace.scrollBottom,
      ),
      children: [
        _TicketsShortcut(onTap: onTicketsTap),
        const SizedBox(height: AppSpace.x16),
        const AppCard.skeleton(height: 120),
        const SizedBox(height: AppSpace.x12),
        const AppCard.skeleton(height: 120),
      ],
    );
  }
}

class _NewRequestButton extends StatelessWidget {
  const _NewRequestButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'New request',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: SizedBox(
          width: kMinHitTarget,
          height: kMinHitTarget,
          child: Center(
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.brandStrong,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.add, size: 18, color: AppColors.surface),
            ),
          ),
        ),
      ),
    );
  }
}

class _CreateOption extends StatelessWidget {
  const _CreateOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: '$title, $subtitle',
      excludeSemantics: true,
      child: Pressable(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: kMinHitTarget),
          padding: const EdgeInsets.all(AppSpace.x14),
          decoration: BoxDecoration(
            color: AppColors.bg2,
            borderRadius: BorderRadius.circular(AppRadii.card),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.avatar),
                ),
                child: Icon(icon, size: 20, color: AppColors.brandStrong),
              ),
              const SizedBox(width: AppSpace.x12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppText.cardTitle.copyWith(fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(subtitle, style: AppText.meta),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppColors.ink4),
            ],
          ),
        ),
      ),
    );
  }
}

class _RequestRow extends StatelessWidget {
  const _RequestRow({required this.request});

  final WorkRequest request;

  @override
  Widget build(BuildContext context) {
    final meta = [
      if (request.date != null) DateFormat('d MMM').format(request.date!),
      if (request.detail != null) request.detail!,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.x16,
        vertical: AppSpace.x12,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EyebrowLabel(request.kind.label),
                const SizedBox(height: AppSpace.x6),
                Text(
                  request.title,
                  style: AppText.cardTitle.copyWith(fontSize: 14),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.x4),
                  Text(meta, style: AppText.meta),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpace.x8),
          StatusChip(request.state.label, tone: _tone(request.state)),
        ],
      ),
    );
  }

  StatusTone _tone(RequestState state) => switch (state) {
    RequestState.approved => StatusTone.success,
    RequestState.rejected => StatusTone.danger,
    RequestState.cancelled => StatusTone.neutral,
    RequestState.pending => StatusTone.warning,
  };
}

class _EmptyRequests extends StatelessWidget {
  const _EmptyRequests({required this.filter});

  final _Filter filter;

  @override
  Widget build(BuildContext context) {
    final message = switch (filter) {
      _Filter.pending => 'Nothing is waiting on anyone.',
      _Filter.closed => 'No closed requests yet.',
      _Filter.all => 'You have not raised any requests.',
    };

    return AppCard(
      padding: const EdgeInsets.all(AppSpace.x20),
      child: Column(
        children: [
          const EmptyStateIllustration(kind: EmptyStateKind.emptyRequests),
          const SizedBox(height: AppSpace.x12),
          Text(message, textAlign: TextAlign.center, style: AppText.body),
        ],
      ),
    );
  }
}
