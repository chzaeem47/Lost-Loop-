
import 'dart:io';
import 'dart:convert';
import 'package:http/http.dart' as http;

class CloudinaryService {

  static const String cloudName = 'f78ev84w';

  // Existing profile picture preset
  static const String uploadPreset =
      'lost-loop-profile-img';

  // New listing image preset
  static const String listingUploadPreset =
      'lost-loop-listing-img';


  // COMMON IMAGE UPLOAD METHOD
  Future<Map<String, String>> _uploadImage(
      File imageFile,
      String preset,
      ) async {

    final url = Uri.parse(
      'https://api.cloudinary.com/v1_1/$cloudName/image/upload',
    );

    final request = http.MultipartRequest(
      'POST',
      url,
    );

    request.fields['upload_preset'] = preset;

    request.files.add(
      await http.MultipartFile.fromPath(
        'file',
        imageFile.path,
      ),
    );

    final response = await request.send();

    final responseBody =
    await response.stream.bytesToString();

    final data = jsonDecode(responseBody);

    if (response.statusCode == 200) {

      return {
        'secure_url': data['secure_url'] as String,
        'public_id': data['public_id'] as String,
      };

    } else {

      throw Exception(
        data['error']?['message'] ??
            'Image upload failed',
      );
    }
  }


  // EXISTING PROFILE PICTURE UPLOAD
  Future<Map<String, String>> uploadImage(
      File imageFile,
      ) async {

    return _uploadImage(
      imageFile,
      uploadPreset,
    );
  }


  // UPLOAD ONE LISTING IMAGE
  Future<Map<String, String>> uploadListingImage(
      File imageFile,
      ) async {

    return _uploadImage(
      imageFile,
      listingUploadPreset,
    );
  }


  // UPLOAD MULTIPLE LISTING IMAGES
  Future<List<Map<String, String>>> uploadListingImages(
      List<File> images, {
        void Function(int completed, int total)? onProgress,
      }) async {

    if (images.length > 2) {
      throw Exception(
        'Maximum 2 images are allowed',
      );
    }

    final List<Map<String, String>> results = [];

    for (int i = 0; i < images.length; i++) {

      final result = await uploadListingImage(
        images[i],
      );

      results.add(result);

      onProgress?.call(
        i + 1,
        images.length,
      );
    }

    return results;
  }
}

