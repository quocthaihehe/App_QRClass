import 'dart:io';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:face_detection_tflite/face_detection_tflite.dart';
import 'package:flutter/material.dart';

import '../../../data/remote/demo_api.dart';

/// Mô hình nhận diện khuôn mặt. Tải nặng nên chỉ tạo một lần rồi dùng lại.
FaceDetector? _detector;

/// Lấy mô hình; lần đầu sẽ tải về nên cần có mạng.
Future<FaceDetector> _loadDetector() async {
  if (_detector == null) {
    final models = FaceModels.download();
    await models.download(FaceDetector.modelFilesFor(withEmbedding: true)); // tải về máy
    _detector = await FaceDetector.create(models: models);
  }
  return _detector!;
}

/// Mở camera trước để chụp khuôn mặt.
///
/// Trả về 256 số đặc trưng của khuôn mặt, hoặc null nếu người dùng đóng camera.
/// Hai ảnh của cùng một người cho hai dãy số gần giống nhau, nhờ vậy máy chủ so được.
Future<List<double>?> captureFace(BuildContext context) {
  return showDialog<List<double>>(
    context: context,
    builder: (_) => const Dialog.fullscreen(child: _FaceCamera()),
  );
}

/// Màn hình camera chụp khuôn mặt.
class _FaceCamera extends StatefulWidget {
  const _FaceCamera();

  @override
  State<_FaceCamera> createState() => _FaceCameraState();
}

// WidgetsBindingObserver giúp biết khi nào app bị ẩn hoặc mở lại
class _FaceCameraState extends State<_FaceCamera> with WidgetsBindingObserver {
  CameraController? _camera; // null là camera chưa sẵn sàng
  bool _opening = false; // đang mở camera
  bool _busy = false; // đang xử lý ảnh vừa chụp
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // bắt đầu theo dõi trạng thái app
    _openCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _camera?.dispose(); // tắt camera
    super.dispose();
  }

  /// App bị ẩn thì tắt camera cho app khác dùng, mở lại app thì bật camera lên.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) _closeCamera();
    if (state == AppLifecycleState.resumed) _openCamera();
  }

  void _closeCamera() {
    final old = _camera;
    if (old == null) return;
    setState(() => _camera = null); // bỏ khung hình trước rồi mới tắt camera
    old.dispose();
  }

  Future<void> _openCamera() async {
    if (_opening) return; // tránh mở hai lần cùng lúc
    _opening = true;
    _closeCamera();
    CameraController? camera;
    String? error;
    try {
      final cameras = await availableCameras(); // các camera của điện thoại
      // Ưu tiên camera trước, không có thì lấy camera đầu tiên
      final front = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      camera = CameraController(front, ResolutionPreset.medium, enableAudio: false);
      await camera.initialize(); // lần đầu Android sẽ hỏi quyền dùng camera
    } catch (e) {
      camera?.dispose();
      camera = null;
      error = 'Không mở được camera. Hãy kiểm tra quyền dùng camera của app.';
    }
    _opening = false;
    if (!mounted) {
      camera?.dispose(); // người dùng đã đóng màn hình trong lúc chờ
      return;
    }
    setState(() {
      _camera = camera;
      _error = error;
    });
  }

  /// Chụp ảnh rồi đổi khuôn mặt trong ảnh thành 256 số.
  Future<void> _capture() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      final photo = await _camera!.takePicture(); // chụp
      final bytes = await photo.readAsBytes(); // đọc ảnh vào bộ nhớ
      await File(photo.path).delete(); // xóa file ảnh, không giữ lại trên máy
      final face = await _readFace(bytes);
      if (mounted) Navigator.pop(context, face); // đóng camera và trả kết quả
    } on AppException catch (e) {
      error = e.message;
    } catch (e) {
      error = 'Chưa xử lý được ảnh, hãy thử lại. Lần đầu dùng cần có mạng để tải mô hình.';
      debugPrint('Lỗi nhận diện khuôn mặt: $e'); // ghi chi tiết ra log để tìm lỗi
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  /// Tìm khuôn mặt trong ảnh và tính dãy số đặc trưng.
  Future<List<double>> _readFace(Uint8List bytes) async {
    final detector = await _loadDetector();
    final faces = await detector.detectFacesFromBytes(bytes, mode: FaceDetectionMode.fast);
    if (faces.length != 1) {
      throw const AppException('Cần đúng một khuôn mặt rõ nét trong khung hình.');
    }
    final embedding = await detector.getFaceEmbedding(faces.first, bytes);
    return [for (final value in embedding) value.toDouble()];
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final canCapture = camera != null && !_busy;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Chụp khuôn mặt'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context), // đóng mà không chụp
        ),
      ),
      body: Column(
        children: [
          // Hình từ camera, có khung bầu dục để canh khuôn mặt
          Expanded(
            child: Center(
              child: camera == null ? _waiting() : CameraPreview(camera, child: _oval()),
            ),
          ),
          // Lời hướng dẫn hoặc thông báo lỗi
          Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              _error ?? 'Đặt một khuôn mặt trong khung, nhìn thẳng vào camera.',
              textAlign: TextAlign.center,
              style: TextStyle(color: _error == null ? Colors.white : Colors.orangeAccent),
            ),
          ),
          // Nút chụp, khi đang xử lý thì hiện vòng xoay
          Padding(
            padding: const EdgeInsets.only(bottom: 36),
            child: IconButton.filled(
              onPressed: canCapture ? _capture : null,
              tooltip: 'Chụp khuôn mặt',
              padding: const EdgeInsets.all(18),
              icon: _busy
                  ? const SizedBox(width: 36, height: 36, child: CircularProgressIndicator())
                  : const Icon(Icons.camera_alt_rounded, size: 36),
            ),
          ),
        ],
      ),
    );
  }

  /// Hiện khi camera chưa sẵn sàng: vòng xoay, hoặc nút thử lại nếu bị lỗi.
  Widget _waiting() {
    if (_error == null) return const CircularProgressIndicator();
    return TextButton(onPressed: _openCamera, child: const Text('Thử mở camera lại'));
  }

  /// Khung bầu dục màu trắng.
  Widget _oval() {
    return FractionallySizedBox(
      widthFactor: 0.7, // rộng 70% khung hình
      heightFactor: 0.65, // cao 65% khung hình
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Colors.white, width: 2),
          borderRadius: const BorderRadius.all(Radius.elliptical(180, 260)),
        ),
      ),
    );
  }
}
