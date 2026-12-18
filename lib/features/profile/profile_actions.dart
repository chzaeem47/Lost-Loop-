import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'user_service.dart';

class ProfileActions {
  Future<String?> pickAndUpload(
      ImageSource source, {
        required bool Function() isActive,
      }) => _pickCropUpload(source, isActive: isActive, cover: false);

  Future<String?> pickAndUploadCover(
      ImageSource source, {
        required bool Function() isActive,
      }) => _pickCropUpload(source, isActive: isActive, cover: true);

  Future<String?> _pickCropUpload(
      ImageSource source, {
        required bool Function() isActive,
        required bool cover,
      }) async {
    final picked = await ImagePicker().pickImage(source: source);
    if (picked == null || !isActive()) return null;

    final title = cover ? 'Crop Cover Photo' : 'Crop Profile Picture';
    final cropped = await ImageCropper().cropImage(
      sourcePath: picked.path,
      aspectRatio: CropAspectRatio(ratioX: cover ? 5.0 : 1.0,
          ratioY: cover ? 2.0 : 1.0),
      compressQuality: 88,
      maxWidth: cover ? 1600 : 900,
      maxHeight: cover ? 640 : 900,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: title,
          lockAspectRatio: true,
          hideBottomControls: false,
        ),
        IOSUiSettings(title: title, aspectRatioLockEnabled: true),
      ],
    );
    if (cropped == null || !isActive()) return null;
    final file = File(cropped.path);
    final service = UserService();
    return cover ? service.uploadCoverPhoto(file) : service.uploadProfilePicture(file);
  }
}
