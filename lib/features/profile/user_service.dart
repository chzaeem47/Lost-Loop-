import 'dart:io';
import 'package:semes_project/core/services/cloudinary_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class UserService {

  Future<Map<String, dynamic>?> getCurrentUserProfile() async {

    // Step 1: Get the currently logged-in user
    final user = FirebaseAuth.instance.currentUser;

    // Step 2: Check whether a user is logged in
    if (user == null) {
      return null;
    }

    // Step 3: Find this user's document in Firestore
    final document = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();

    // Step 4: Check whether the document exists
    if (!document.exists) {
      return null;
    }

    // Step 5: Return the user's profile information
    return document.data();
  }

  Future<void> updateUserName(String newName) async {

    // Step 1: Get currently logged-in user
    final user = FirebaseAuth.instance.currentUser;

    // Step 2: Check if user is logged in
    if (user == null) {
      throw Exception('No user is currently logged in');
    }

    // Step 3: Remove unnecessary spaces
    final name = newName.trim();

    // Step 4: Validate name
    if (name.isEmpty) {
      throw Exception('Name cannot be empty');
    }

    // Step 5: Update name in Firestore
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({
      'name': name,
    });

    // Step 6: Update Firebase Authentication display name
    await user.updateDisplayName(name);
  }


  Future<String> uploadProfilePicture(File imageFile) async {

    // 1. Get the currently logged-in user.
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('No user is currently logged in');
    }

    // 2. Upload the image to Cloudinary.
    final result = await CloudinaryService().uploadImage(imageFile);

    // 3. Extract the image URL and public ID.
    final downloadURL = result['secure_url']!;
    final publicId = result['public_id']!;

    // 4. Save image information in Firestore.
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({
      'photoURL': downloadURL,
      'photoPublicId': publicId,
    });

    // 5. Update Firebase Authentication profile picture.
    await user.updatePhotoURL(downloadURL);

    // 6. Return the image URL to profile_screen.dart.
    return downloadURL;
  }

  Future<void> removeProfilePicture() async {

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw Exception('No user is currently logged in');
    }

    // Remove image information from Firestore.
    await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .update({
      'photoURL': FieldValue.delete(),
      'photoPublicId': FieldValue.delete(),
    });

    // Remove profile picture from Firebase Authentication.
    await user.updatePhotoURL(null);
  }

  Future<void> initializeGoogleProfile(User user) async {

    // 1. Get the user's document reference.
    final userRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid);

    // 2. Check whether the profile exists.
    final profile = await FirebaseFirestore.instance
        .runTransaction<Map<String, dynamic>>(
          (transaction) async {

        final document = await transaction.get(userRef);

        // 3. Create profile only for a new user.
        if (!document.exists) {

          final newProfile = <String, dynamic>{
            'name': user.displayName ?? '',
            'email': user.email ?? '',
            'photoURL': user.photoURL ?? '',
            'role': 'user',
            'createdAt': FieldValue.serverTimestamp(),
          };

          transaction.set(userRef, newProfile);

          return newProfile;
        }

        // 4. Return existing profile without modifying it.
        return document.data()!;
      },
    );

    // 5. Retrieve the saved name and picture.
    final savedName = profile['name']?.toString() ?? '';

    final savedPhotoURL =
    profile['photoURL']?.toString();

    final String? photoURL =
    savedPhotoURL == null || savedPhotoURL.isEmpty
        ? null
        : savedPhotoURL;

    // 6. Synchronize Firebase Authentication.
    if (user.displayName != savedName) {
      await user.updateDisplayName(savedName);
    }

    if (user.photoURL != photoURL) {
      await user.updatePhotoURL(photoURL);
    }
  }

  // Cover photos are independent of Firebase Auth's avatar.
  // Reuse the existing Cloudinary image upload preset.
  Future<String> uploadCoverPhoto(File imageFile) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No user is currently logged in');

    final result = await CloudinaryService().uploadImage(imageFile);
    final url = result['secure_url'];
    final publicId = result['public_id'];
    if (url == null || url.isEmpty || publicId == null || publicId.isEmpty) {
      throw StateError('Invalid cover photo upload response');
    }
    if (FirebaseAuth.instance.currentUser?.uid != user.uid) {
      throw StateError('Your session has changed');
    }
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'coverPhotoURL': url,
      'coverPhotoPublicId': publicId,
    });
    return url;
  }

  // Unlink the image from the account. Cloudinary deletion requires a
  // trusted backend; never put an API secret in the Flutter application.
  Future<void> removeCoverPhoto() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('No user is currently logged in');
    await FirebaseFirestore.instance.collection('users').doc(user.uid).update({
      'coverPhotoURL': FieldValue.delete(),
      'coverPhotoPublicId': FieldValue.delete(),
    });
  }
}
