/// Capture and review the reference photo used to match attendance punches.
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/api/api_failure.dart';
import '../../../core/auth/session.dart';
import '../../../core/theme/tokens.dart';
import '../../../shared/utils/external_links.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_primitives.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/biometric_frame.dart';
import '../../../shared/widgets/pressable.dart';
import '../../../shared/widgets/toast.dart';
import '../data/facedetection_api.dart';

enum _Status { consent, initializing, ready, denied, unavailable, reviewing }

class FaceEnrolmentScreen extends ConsumerStatefulWidget {
  const FaceEnrolmentScreen({super.key, this.onSaved});

  final VoidCallback? onSaved;

  @override
  ConsumerState<FaceEnrolmentScreen> createState() =>
      _FaceEnrolmentScreenState();
}

class _FaceEnrolmentScreenState extends ConsumerState<FaceEnrolmentScreen> {
  CameraController? _controller;
  _Status _status = _Status.consent;
  bool _agreed = false;
  Uint8List? _captured;
  bool _uploading = false;
  String? _error;

  void _acceptConsent() {
    if (!_agreed) return;
    setState(() {
      _error = null;
      _status = _Status.initializing;
    });
    _init();
  }

  Future<void> _init() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _status = _Status.unavailable);
        return;
      }
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _status = _Status.ready;
      });
    } on CameraException {
      if (mounted) setState(() => _status = _Status.denied);
    } catch (_) {
      if (mounted) setState(() => _status = _Status.unavailable);
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (controller == null) return;
    try {
      final file = await controller.takePicture();
      final bytes = await File(file.path).readAsBytes();
      if (mounted) {
        setState(() {
          _captured = bytes;
          _error = null;
          _status = _Status.reviewing;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not take the photo. Try again.');
      }
    }
  }

  void _retake() {
    setState(() {
      _captured = null;
      _error = null;
      _status = _Status.ready;
    });
  }

  Future<void> _confirm() async {
    final bytes = _captured;
    final session = ref.read(sessionProvider);
    if (bytes == null || session == null) return;

    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await ref
          .read(facedetectionApiProvider)
          .uploadReference(session.host, bytes);
      ref.read(toastProvider.notifier).show('Reference photo saved');
      if (!mounted) return;
      final onSaved = widget.onSaved;
      if (onSaved == null) {
        context.pop(true);
      } else {
        onSaved();
      }
    } on ApiFailure catch (failure) {
      if (mounted) setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Column(
        children: [
          AppTopBar(
            title: 'Attendance photo',
            onBack: widget.onSaved == null ? () => context.pop() : null,
          ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    switch (_status) {
      case _Status.consent:
        return _consentView();
      case _Status.initializing:
        return const Center(child: CircularProgressIndicator());
      case _Status.ready:
        final controller = _controller!;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x20,
                AppSpace.x10,
                AppSpace.x20,
                AppSpace.x12,
              ),
              child: Text(
                'Look straight at the camera in good light. Make sure you’re '
                'the only person in the photo. This photo will be uploaded '
                'and stored on the server to match your face at check-in and '
                'check-out.',
                textAlign: TextAlign.center,
                style: AppText.meta,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x16),
                child: Center(
                  child: BiometricFrame(
                    captured: false,
                    child: BiometricCameraPreview(controller: controller),
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x20),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.danger),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.x20),
                child: AppButton(label: 'Take photo', onPressed: _capture),
              ),
            ),
          ],
        );
      case _Status.reviewing:
        return Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.x20),
                child: Center(
                  child: BiometricFrame(
                    captured: true,
                    child: Image.memory(_captured!, fit: BoxFit.cover),
                  ),
                ),
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.x20),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: AppText.body.copyWith(color: AppColors.danger),
                ),
              ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.all(AppSpace.x20),
                child: Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Retake',
                        tone: AppButtonTone.quiet,
                        onPressed: _uploading ? null : _retake,
                      ),
                    ),
                    const SizedBox(width: AppSpace.x12),
                    Expanded(
                      child: AppButton(
                        label: _uploading ? 'Saving…' : 'Use this photo',
                        onPressed: _uploading ? null : _confirm,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      case _Status.denied:
        return _fallback(
          'Camera access is off for eQOURSE Work. Turn it on in Settings to '
          'enrol a reference photo.',
        );
      case _Status.unavailable:
        return _fallback('No usable camera was found on this device.');
    }
  }

  Widget _consentView() {
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpace.screen),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppCard(
                  padding: const EdgeInsets.all(AppSpace.x18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EyebrowLabel('How your photo is used'),
                      const SizedBox(height: AppSpace.x10),
                      Text(
                        'Before taking your photo',
                        style: AppText.appBarTitle.copyWith(
                          fontSize: 18,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: AppSpace.x8),
                      Text(
                        'Your reference photo will be uploaded over HTTPS and '
                        'stored on the server for attendance face matching when '
                        'you check in and check out. Live check-in and '
                        'check-out photos are compared against this saved photo '
                        'and are not stored.',
                        style: AppText.body.copyWith(color: AppColors.ink2),
                      ),
                      const SizedBox(height: AppSpace.x12),
                      Semantics(
                        button: true,
                        label: 'Read Privacy Policy',
                        excludeSemantics: true,
                        child: Pressable(
                          onTap: () async {
                            final opened = await openPrivacyPolicy();
                            if (!opened && mounted) {
                              ref
                                  .read(toastProvider.notifier)
                                  .show('Could not open Privacy Policy.');
                            }
                          },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: kMinHitTarget,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Read Privacy Policy',
                                style: AppText.meta.copyWith(
                                  color: AppColors.brandStrong,
                                  fontWeight: FontWeight.w600,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.x14),
                AppCard(
                  padding: EdgeInsets.zero,
                  child: Semantics(
                    checked: _agreed,
                    label:
                        'I agree to upload and store my photo on the server for '
                        'attendance face matching.',
                    child: Pressable(
                      onTap: () => setState(() => _agreed = !_agreed),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.x14,
                          vertical: AppSpace.x12,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Checkbox(
                              value: _agreed,
                              activeColor: AppColors.brandStrong,
                              onChanged: (value) =>
                                  setState(() => _agreed = value ?? false),
                            ),
                            const SizedBox(width: AppSpace.x8),
                            Expanded(
                              child: Text(
                                'I agree to my photo being uploaded and stored '
                                'on the server for attendance face matching.',
                                style: AppText.body.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.x20),
            child: AppButton(
              label: 'Continue to camera',
              onPressed: _agreed ? _acceptConsent : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _fallback(String message) {
    return Padding(
      padding: const EdgeInsets.all(AppSpace.screen),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(message, textAlign: TextAlign.center, style: AppText.body),
            const SizedBox(height: AppSpace.x16),
            AppButton(
              label: 'Try again',
              tone: AppButtonTone.quiet,
              onPressed: () {
                setState(() => _status = _Status.initializing);
                _init();
              },
            ),
          ],
        ),
      ),
    );
  }
}
