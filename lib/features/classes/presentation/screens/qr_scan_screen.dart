import 'dart:async';
import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_barcode_scanning/google_mlkit_barcode_scanning.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/attendance_logic.dart';

/// AI feature (P6): on-device ML Kit barcode scanning.
///
/// The student scans the teacher's class join QR code. Recognition runs
/// entirely on the phone (no network, no API key), the detected join
/// code is shown in the UI, and the student confirms before joining.
/// Camera permission is requested only when this screen opens, and
/// manual code entry stays available as a fallback.
class QrScanScreen extends StatefulWidget {
  const QrScanScreen({super.key});

  @override
  State<QrScanScreen> createState() => _QrScanScreenState();
}

class _QrScanScreenState extends State<QrScanScreen> {
  final BarcodeScanner _barcodeScanner = BarcodeScanner(
    formats: [BarcodeFormat.qrCode],
  );

  CameraController? _cameraController;
  String? _errorMessage;
  String? _detectedCode;
  bool _isProcessing = false;
  int _framesScanned = 0;
  String? _lastFrameError;
  DateTime _lastScanAttempt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    _startCamera();
  }

  Future<void> _startCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        setState(() => _errorMessage = 'No camera found on this device.');
        return;
      }
      final camera = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        // Higher resolution makes small/distant QR codes readable.
        ResolutionPreset.high,
        enableAudio: false,
        // ML Kit on Android expects NV21 bytes. The old code requested
        // yuv420 and then sent only the first (luma) plane, so ML Kit
        // received a malformed image and never detected anything.
        // iOS delivers bgra8888, which ML Kit accepts as-is.
        imageFormatGroup: Platform.isAndroid
            ? ImageFormatGroup.nv21
            : ImageFormatGroup.bgra8888,
      );
      _cameraController = controller;
      await controller.initialize();
      await controller.startImageStream(_processCameraImage);
      if (mounted) setState(() {});
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.code == 'CameraAccessDenied'
            ? 'Camera permission denied. Allow camera access to scan, '
                  'or enter the join code manually.'
            : 'Camera error: ${e.description ?? e.code}';
      });
    } catch (e) {
      if (mounted) {
        setState(() => _errorMessage = 'Could not start the camera: $e');
      }
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    // Throttle frames so ML Kit never blocks the UI (NFR1).
    final now = DateTime.now();
    if (_isProcessing ||
        _detectedCode != null ||
        now.difference(_lastScanAttempt).inMilliseconds < 300) {
      return;
    }
    _lastScanAttempt = now;
    _isProcessing = true;

    try {
      final inputImage = _inputImageFromCameraImage(image);
      if (inputImage == null) return;

      final barcodes = await _barcodeScanner.processImage(inputImage);
      for (final barcode in barcodes) {
        final code = parseJoinCodeFromQr(barcode.rawValue ?? '');
        if (code != null && mounted) {
          // AI result shown in the UI before joining (P6).
          setState(() => _detectedCode = code);
          break;
        }
      }
      if (mounted) {
        setState(() {
          _framesScanned++;
          _lastFrameError = null;
        });
      }
    } catch (e) {
      // A single bad frame must never crash the scanner (NFR3), but
      // keep the reason visible so a broken pipeline is diagnosable
      // instead of silently never detecting.
      if (mounted) setState(() => _lastFrameError = '$e');
    } finally {
      _isProcessing = false;
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    final controller = _cameraController;
    if (controller == null || image.planes.isEmpty) return null;

    // Rotation compensation: sensor orientation minus device
    // orientation (front cameras are mirrored). Using the raw sensor
    // orientation alone leaves many phones rotated 90 degrees off.
    final camera = controller.description;
    final deviceOrientation = controller.value.deviceOrientation;
    final rotationCompensation = _orientationDegrees[deviceOrientation] ?? 0;
    int rotationDegrees;
    if (Platform.isIOS) {
      rotationDegrees = camera.sensorOrientation;
    } else if (camera.lensDirection == CameraLensDirection.front) {
      rotationDegrees = (camera.sensorOrientation + rotationCompensation) % 360;
    } else {
      rotationDegrees =
          (camera.sensorOrientation - rotationCompensation + 360) % 360;
    }
    final rotation = InputImageRotationValue.fromRawValue(rotationDegrees);
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (rotation == null || format == null) return null;

    // Concatenate ALL planes. NV21/bgra8888 arrive as one plane, but
    // any multi-plane format must be sent whole; sending only the
    // first plane was the original no-detection bug.
    final bytes = BytesBuilder(copy: false);
    for (final plane in image.planes) {
      bytes.add(plane.bytes);
    }

    return InputImage.fromBytes(
      bytes: bytes.takeBytes(),
      metadata: InputImageMetadata(
        size: Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
  }

  static const _orientationDegrees = {
    DeviceOrientation.portraitUp: 0,
    DeviceOrientation.landscapeLeft: 90,
    DeviceOrientation.portraitDown: 180,
    DeviceOrientation.landscapeRight: 270,
  };

  Future<void> _scanAgain() async {
    setState(() => _detectedCode = null);
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _barcodeScanner.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan Class QR Code'),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: _errorMessage != null
                ? _buildError()
                : controller == null || !controller.value.isInitialized
                ? const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      CameraPreview(controller),
                      Center(
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: _detectedCode == null
                                  ? Colors.white
                                  : AppColors.secondary,
                              width: 3,
                            ),
                            borderRadius: BorderRadius.circular(24),
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            color: Colors.white,
            child: SafeArea(
              top: false,
              child: _detectedCode == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Scanning… point the camera at the QR code',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _lastFrameError == null
                              ? 'Recognition runs on this device '
                                    '($_framesScanned frames checked).'
                              : 'Scanner error: $_lastFrameError',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _lastFrameError == null
                                ? AppColors.textSecondary
                                : AppColors.error,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.check_circle,
                          color: AppColors.secondary,
                          size: 36,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Detected join code: $_detectedCode',
                          key: const Key('detectedJoinCode'),
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: _scanAgain,
                                child: const Text('Scan Again'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () =>
                                    Navigator.pop(context, _detectedCode),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                ),
                                child: const Text(
                                  'Join Class',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.camera_alt_outlined,
              color: Colors.white,
              size: 64,
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 16),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              // Fallback: return without a code, manual entry stays open.
              onPressed: () => Navigator.pop(context),
              child: const Text('Enter Code Manually'),
            ),
          ],
        ),
      ),
    );
  }
}
