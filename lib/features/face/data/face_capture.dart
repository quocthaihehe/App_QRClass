import 'dart:io';

import 'package:camera/camera.dart';
import 'package:face_detection_tflite/face_detection_tflite.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class FaceCapture {
  FaceCapture._();
  static final instance = FaceCapture._();

  FaceDetector? _detector;
  List<double>? lastVector;

  List<double>? takeVector() {
    final value = lastVector;
    lastVector = null;
    return value;
  }

  Future<FaceDetector> _model() async {
    if (_detector != null) return _detector!;
    final models = FaceModels.download();
    await models.download(FaceDetector.modelFilesFor(withEmbedding: true));
    return _detector = await FaceDetector.create(models: models);
  }

  Future<List<double>?> capture(BuildContext context) async {
    lastVector = null;
    final vector = await showDialog<List<double>>(
      context: context,
      builder: (_) => const Dialog.fullscreen(child: _FaceCameraView()),
    );
    lastVector = vector;
    return vector;
  }
}

class _FaceCameraView extends StatefulWidget {
  const _FaceCameraView();

  @override
  State<_FaceCameraView> createState() => _FaceCameraViewState();
}

class _FaceCameraViewState extends State<_FaceCameraView>
    with WidgetsBindingObserver {
  CameraController? _controller;
  bool _busy = false;
  String? _error;
  int _cameraGeneration = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _openCamera();
  }

  Future<void> _openCamera() async {
    final generation = ++_cameraGeneration;
    final oldController = _controller;
    _controller = null;
    await oldController?.dispose();
    if (!mounted || generation != _cameraGeneration) return;
    setState(() => _error = null);
    CameraController? controller;
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) throw StateError('Thiết bị không có camera.');
      final front = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted || generation != _cameraGeneration) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } catch (e) {
      await controller?.dispose();
      if (mounted && generation == _cameraGeneration) {
        setState(() => _error = 'Không mở được camera: $e');
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      ++_cameraGeneration;
      final controller = _controller;
      _controller = null;
      controller?.dispose();
      if (mounted) setState(() {});
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _openCamera();
    }
  }

  Future<void> _capture() async {
    final controller = _controller;
    if (_busy || controller == null || !controller.value.isInitialized) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    XFile? photo;
    try {
      photo = await controller.takePicture();
      final bytes = await photo.readAsBytes();
      final detector = await FaceCapture.instance._model();
      final faces = await detector.detectFacesFromBytes(
        bytes,
        mode: FaceDetectionMode.fast,
      );
      if (faces.length != 1) {
        throw StateError('Cần đúng một khuôn mặt rõ nét trong khung hình.');
      }
      final embedding = await detector.getFaceEmbedding(faces.single, bytes);
      if (!mounted) return;
      Navigator.of(context).pop(embedding.map((v) => v.toDouble()).toList());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (photo != null) {
        try {
          await File(photo.path).delete();
        } catch (_) {}
      }
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ++_cameraGeneration;
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.black,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            if (controller != null)
              LayoutBuilder(
                builder: (context, constraints) {
                  final previewSize = controller.value.previewSize;
                  if (previewSize == null) return CameraPreview(controller);
                  final portrait =
                      MediaQuery.orientationOf(context) == Orientation.portrait;
                  return ClipRect(
                    child: FittedBox(
                      fit: BoxFit.cover,
                      child: SizedBox(
                        width: portrait ? previewSize.height : previewSize.width,
                        height: portrait ? previewSize.width : previewSize.height,
                        child: CameraPreview(controller),
                      ),
                    ),
                  );
                },
              )
            else
              Center(
                child: _error == null
                    ? const CircularProgressIndicator()
                    : TextButton(
                        onPressed: _openCamera,
                        child: const Text('Thử mở camera lại'),
                      ),
              ),
            if (controller != null)
              IgnorePointer(
                child: Center(
                  child: FractionallySizedBox(
                    widthFactor: 0.76,
                    heightFactor: 0.48,
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 2),
                        borderRadius: const BorderRadius.all(
                          Radius.elliptical(180, 260),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x99000000),
                      Color(0x00000000),
                      Color(0x00000000),
                      Color(0xB3000000),
                    ],
                    stops: [0, 0.25, 0.65, 1],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close),
                          color: Colors.white,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 8),
                        const Text(
                          'Chụp khuôn mặt',
                          style: TextStyle(color: Colors.white, fontSize: 20),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                    child: Column(
                      children: [
                        Text(
                          _error ??
                              'Đặt một khuôn mặt trong khung, nhìn thẳng vào camera.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _error == null
                                ? Colors.white
                                : Colors.orangeAccent,
                          ),
                        ),
                        const SizedBox(height: 20),
                        IconButton.filled(
                          onPressed:
                              controller == null || _busy ? null : _capture,
                          icon: _busy
                              ? const SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.black,
                                  ),
                                )
                              : const Icon(Icons.camera_alt_rounded, size: 32),
                          iconSize: 44,
                          padding: const EdgeInsets.all(16),
                          tooltip: 'Chụp khuôn mặt',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
