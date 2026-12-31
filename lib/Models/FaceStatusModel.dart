class FaceStatusModel {
  bool registered = false;
  bool changePending = false;

  FaceStatusModel();

  factory FaceStatusModel.fromJson(Map<String, dynamic> json) {
    FaceStatusModel face = FaceStatusModel();
    face.registered = json['registered'];
    face.changePending = json['changePending'];
    return face;
  }
}
