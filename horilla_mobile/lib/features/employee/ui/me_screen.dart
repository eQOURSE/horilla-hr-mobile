import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/auth/biometric_lock.dart';
import '../../../core/auth/session.dart';
import '../../../core/scope.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/utils/external_links.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/profile_api.dart';

final _appVersionProvider = FutureProvider<String>((ref) async {
  final info = await PackageInfo.fromPlatform();
  return '${info.version} (${info.buildNumber})';
});

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final version = ref.watch(_appVersionProvider).value;
    final canEdit = ref.watch(canEditProfileProvider);
    final biometricAvailable =
        ref.watch(biometricAvailableProvider).value ?? false;
    final biometricEnabled = ref.watch(biometricEnabledProvider);

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Me',
            trailing: canEdit
                ? TopBarAction(
                    label: 'Edit',
                    onTap: () => context.push('/me/personal-information'),
                  )
                : null,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.screen,
                AppSpace.x6,
                AppSpace.screen,
                AppSpace.scrollBottom,
              ),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      AppAvatar(name: session?.user.fullName ?? '?', size: 56),
                      const SizedBox(width: AppSpace.x14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              session?.user.fullName ?? 'Signed out',
                              style: AppText.appBarTitle.copyWith(
                                fontSize: 18,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: AppSpace.x4),
                            Text(
                              _roleLabel(session?.capabilities.role),
                              style: AppText.meta,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                if (session != null && session.isCleartext) ...[
                  const SizedBox(height: AppSpace.x12),
                  // Never invisible: an unencrypted connection stays visible
                  // for as long as it is in use, not just at sign-in.
                  AppCard(
                    background: AppColors.warningBg,
                    borderColor: AppColors.warningBorder,
                    padding: const EdgeInsets.all(AppSpace.x12),
                    child: Text(
                      'This connection is not encrypted.',
                      style: AppText.meta.copyWith(
                        color: AppColors.warningInk,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: AppSpace.x14),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: [
                      _Row(
                        label: 'Personal information',
                        // Offered only when the server says self-service
                        // editing is on. A form that always fails is worse
                        // than no form.
                        value: canEdit ? null : 'HR-owned',
                        onTap: canEdit
                            ? () => context.push('/me/personal-information')
                            : null,
                      ),
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: 'Notifications',
                        onTap: () => context.go('/home/notifications'),
                      ),
                      if (Modules.performance) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _Row(
                          label: 'Performance & OKRs',
                          onTap: () => context.push('/me/performance'),
                        ),
                      ],
                      if (Modules.project) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _Row(
                          label: 'Projects',
                          onTap: () => context.push('/me/projects'),
                        ),
                      ],
                      if (session != null && session.faceDetectionEnabled) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _Row(
                          label: 'Face ID enrolment',
                          onTap: () => context.push('/me/face-enrolment'),
                        ),
                      ],
                      if (biometricAvailable) ...[
                        const Divider(height: 1, color: AppColors.line2),
                        _SwitchRow(
                          label: 'Biometric unlock',
                          value: biometricEnabled,
                          onChanged: (value) => ref
                              .read(biometricEnabledProvider.notifier)
                              .set(value),
                        ),
                      ],
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: 'Server',
                        value: _hostOnly(session?.host) ?? '—',
                      ),
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: 'Privacy Policy',
                        onTap: () async {
                          final opened = await openPrivacyPolicy();
                          if (!opened && context.mounted) {
                            ref
                                .read(toastProvider.notifier)
                                .show('Could not open Privacy Policy.');
                          }
                        },
                      ),
                      const Divider(height: 1, color: AppColors.line2),
                      _Row(
                        label: 'Sign out',
                        valueColor: AppColors.danger,
                        onTap: () => _confirmSignOut(context, ref),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x20),
                // Honest about what this build does and does not do, rather
                // than leaving someone hunting for a tab that is not there.
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowLabel('In this version'),
                      const SizedBox(height: AppSpace.x8),
                      Text(
                        'Attendance, leave, payslips, requests, helpdesk '
                        'tickets, performance (OKRs, feedback & 1-on-1s) and '
                        'your team directory.',
                        style: AppText.body,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: AppSpace.x20),
                Center(
                  child: Text(
                    // The host is already a row above; the footer names only
                    // the app and its build.
                    ['eQOURSE Work', ?version].join(' · '),
                    textAlign: TextAlign.center,
                    style: AppText.mono.copyWith(
                      fontSize: 11,
                      color: AppColors.ink4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// "https://hr.acme.com" -> "hr.acme.com", for the footer caption.
  static String? _hostOnly(String? host) =>
      host == null ? null : Uri.tryParse(host)?.host;

  String _roleLabel(String? role) => switch (role) {
    'hrexec' => 'HR executive',
    'manager' => 'Manager',
    _ => 'Employee',
  };

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppRadii.hero),
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          AppSpace.x20,
          AppSpace.x14,
          AppSpace.x20,
          MediaQuery.paddingOf(sheetContext).bottom + AppSpace.x20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
              const SizedBox(height: AppSpace.x18),
              Text(
                'Sign out?',
                style: AppText.appBarTitle.copyWith(fontSize: 19),
              ),
              const SizedBox(height: AppSpace.x8),
              Text(
                'You will need to sign in again to access attendance, leave '
                'and payslips.',
                style: AppText.body.copyWith(color: AppColors.ink2),
              ),
              const SizedBox(height: AppSpace.x20),
              AppButton(
                label: 'Sign out',
                tone: AppButtonTone.danger,
                onPressed: () => Navigator.of(sheetContext).pop(true),
              ),
              const SizedBox(height: AppSpace.x10),
              AppButton(
                label: 'Cancel',
                tone: AppButtonTone.quiet,
                onPressed: () => Navigator.of(sheetContext).pop(false),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed == true) {
      await ref.read(sessionProvider.notifier).signOut();
    }
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: AppColors.surface,
            activeTrackColor: AppColors.brandStrong,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, this.value, this.valueColor, this.onTap});

  final String label;
  final String? value;
  final Color? valueColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final row = Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: AppSpace.x14,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.body.copyWith(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: valueColor ?? AppColors.ink,
              ),
            ),
          ),
          if (value != null)
            Flexible(
              // Align, or the value sits at the start of its half of the row:
              // an Expanded label and a Flexible value split the width evenly.
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Text(
                  value!,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.meta.copyWith(fontSize: 13),
                ),
              ),
            ),
          if (onTap != null && value == null)
            const Icon(Icons.chevron_right, size: 18, color: AppColors.ink4),
        ],
      ),
    );
    if (onTap == null) return row;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: Pressable(scale: 0.99, onTap: onTap, child: row),
    );
  }
}
