import 'dart:io';
import 'package:face_detection_tflite/face_detection_tflite.dart';
import 'package:image_picker/image_picker.dart';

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

  Future<List<double>?> capture() async {
    lastVector = null;
    final photo = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 95);
    if (photo == null) return null;
    try {
      final bytes = await photo.readAsBytes();
      final detector = await _model();
      final faces = await detector.detectFacesFromBytes(bytes, mode: FaceDetectionMode.fast);
      if (faces.length != 1) throw StateError('Cần đúng một khuôn mặt trong khung hình.');
      final vector = await detector.getFaceEmbedding(faces.single, bytes);
      return lastVector = vector.map((v) => v.toDouble()).toList();
    } finally {
      try { await File(photo.path).delete(); } catch (_) {}
    }
  }
}
