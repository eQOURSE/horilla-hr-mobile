import 'dart:async';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_top_bar.dart';
import '../../../shared/widgets/biometric_frame.dart';

/// A photo captured for attendance. The server checks for exactly one face
/// and matches it against the signed-in employee's approved photo.
class PunchPhotoCaptureResult {
  const PunchPhotoCaptureResult({
    required this.jpegBytes,
    required this.capturedAt,
  });

  final Uint8List jpegBytes;
  final DateTime capturedAt;
}

class PunchPhotoCaptureScreen extends StatefulWidget {
  const PunchPhotoCaptureScreen({super.key});

  @override
  State<PunchPhotoCaptureScreen> createState() =>
      _PunchPhotoCaptureScreenState();
}

class _PunchPhotoCaptureScreenState extends State<PunchPhotoCaptureScreen> {
  CameraController? _camera;
  PunchPhotoCaptureResult? _photo;
  String? _error;
  bool _initializing = true;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  Future<void> _startCamera() async {
    setState(() {
      _initializing = true;
      _error = null;
    });
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (!mounted) return;
      if (cameras.isEmpty) {
        setState(() => _error = 'No camera is available on this device.');
        return;
      }
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) return;
      _camera = controller;
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _error =
            const {
              'CameraAccessDenied',
              'CameraAccessDeniedWithoutPrompt',
              'CameraAccessRestricted',
            }.contains(error.code)
            ? 'Allow camera access in your phone settings, then retry.'
            : 'The camera could not open. Please try again.';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'The camera could not open. Please try again.');
      }
    } finally {
      if (controller != null && !identical(_camera, controller)) {
        unawaited(controller.dispose());
      }
      if (mounted) setState(() => _initializing = false);
    }
  }

  Future<void> _takePhoto() async {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized || _capturing) return;
    setState(() {
      _capturing = true;
      _error = null;
    });
    try {
      final file = await camera.takePicture();
      final capturedAt = DateTime.now().toUtc();
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        setState(() => _error = 'The photo was empty. Please take it again.');
        return;
      }
      setState(() {
        _photo = PunchPhotoCaptureResult(
          jpegBytes: bytes,
          capturedAt: capturedAt,
        );
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'The photo could not be taken. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  @override
  void dispose() {
    unawaited(_camera?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final photo = _photo;
    final message =
        _error ??
        (photo == null
            ? 'Take a clear photo with only your face in the frame.'
            : 'Review your photo before submitting it for a face match.');
    return Scaffold(
      backgroundColor: AppColors.ink,
      body: Column(
        children: [
          AppTopBar(
            title: 'Confirm your face',
            onDark: true,
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.x16,
                AppSpace.x8,
                AppSpace.x16,
                AppSpace.x20,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: BiometricFrame(
                        captured: photo != null,
                        child: photo != null
                            ? Image.memory(photo.jpegBytes, fit: BoxFit.cover)
                            : _initializing
                            ? const ColoredBox(
                                color: Color(0xFF232323),
                                child: Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.surface,
                                  ),
                                ),
                              )
                            : camera == null
                            ? const ColoredBox(color: Color(0xFF232323))
                            : BiometricCameraPreview(controller: camera),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.x16),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppText.body.copyWith(
                      color: _error == null
                          ? AppColors.onDark2
                          : AppColors.warning,
                    ),
                  ),
                  const SizedBox(height: AppSpace.x16),
                  SafeArea(
                    top: false,
                    child: camera == null
                        ? AppButton(
                            label: _initializing
                                ? 'Opening camera…'
                                : 'Retry camera',
                            tone: AppButtonTone.onDark,
                            onPressed: _initializing ? null : _startCamera,
                          )
                        : photo == null
                        ? AppButton(
                            label: _capturing ? 'Taking photo…' : 'Take Photo',
                            tone: AppButtonTone.onDark,
                            onPressed: _capturing ? null : _takePhoto,
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: AppButton(
                                  label: 'Retake',
                                  tone: AppButtonTone.onDark,
                                  onPressed: () =>
                                      setState(() => _photo = null),
                                ),
                              ),
                              const SizedBox(width: AppSpace.x12),
                              Expanded(
                                child: AppButton(
                                  label: 'Submit',
                                  onPressed: () =>
                                      Navigator.of(context).pop(photo),
                                ),
                              ),
                            ],
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
