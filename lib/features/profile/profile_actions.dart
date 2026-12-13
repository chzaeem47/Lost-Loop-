import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'user_service.dart';

class ProfileActions {
  Future<String?> pickAndUpload(ImageSource source, {required bool Function() isActive}) async {
      final XFile? pickedImage = await ImagePicker().pickImage(
        source: source,
      );
      if (pickedImage == null || !isActive()) return null;

      final CroppedFile? croppedImage = await ImageCropper().cropImage(
        sourcePath: pickedImage.path,
        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: 'Crop Profile Picture',
            lockAspectRatio: true,
            hideBottomControls: false,
          ),
          IOSUiSettings(
            title: 'Crop Profile Picture',
            aspectRatioLockEnabled: true,
          ),
        ],
      );
      if (croppedImage == null || !isActive()) return null;

      final imageFile = File(croppedImage.path);
      return UserService().uploadProfilePicture(imageFile);
  }
}
