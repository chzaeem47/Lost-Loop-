import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/AppBar/AppBar.dart';
import 'package:semes_project/screens/Home.dart';
import 'package:semes_project/bottomNavigation/bottom_navigation.dart';
import 'package:semes_project/screens/MyListings.dart';
import 'package:semes_project/features/profile/data/services/user_service.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';

import '../../auth/presentation/actions/signout_action.dart';

class Profile extends StatefulWidget {
  const Profile({super.key});

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  // Stores the profile information retrieved from Firestore
  Map<String, dynamic>? userProfile;

  // Controls the loading indicator
  bool isLoading = true;
  //holds the cropped image temporarily on the device
  File? selectedProfileImage;
  bool isUploadingImage = false;

  // Retrieves the current user's profile
  Future<void> loadProfile() async {
    try {
      final profile = await UserService().getCurrentUserProfile();

      if (!mounted) return;

      setState(() {
        userProfile = profile;
        isLoading = false;
      });
    } catch (e) {
      debugPrint('PROFILE ERROR: $e');

      if (!mounted) return;

      setState(() {
        isLoading = false;
      });
    }
  }

  //EDIT NAME THROUGH FIRESTORE .update()
  Future<void> editName() async {
    final newName = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return EditNameDialog(initialName: userProfile?['name'] ?? '');
      },
    );

    if (newName == null || newName.trim().isEmpty) return;

    try {
      await UserService().updateUserName(newName);

      if (!mounted) return;

      setState(() {
        userProfile!['name'] = newName.trim();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Name updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update name: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  //VIEW FULL PROFILE PIC
  void viewProfilePicture() {

    final String? photoURL =
    userProfile?['photoURL']?.toString();

    // Check if the user has a profile picture.
    if (photoURL == null || photoURL.isEmpty) {
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(

          backgroundColor: Colors.black,

          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(
              'Profile Picture',
              style: GoogleFonts.tinos(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),

          body: Center(
            child: InteractiveViewer(

              minScale: 1.0,
              maxScale: 5.0,

              child: Image.network(
                photoURL,
                width: double.infinity,
                fit: BoxFit.contain,

                // Show loading indicator.
                loadingBuilder: (context, child, progress) {

                  if (progress == null) {
                    return child;
                  }

                  return const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  );
                },

                // Handle image loading errors.
                errorBuilder: (context, error, stackTrace) {
                  return const Text(
                    'Unable to load profile picture',
                    style: TextStyle(color: Colors.white),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  //SHOW BOTTOM POPUP FOR IMAGE PICKER
  void showProfilePictureOptions() {
    if (isUploadingImage) return;

    final photoURL = userProfile?['photoURL'];

    final bool hasPhoto =
        photoURL != null && photoURL.toString().isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(25),
        ),
      ),

      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(15),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [

                // Bottom sheet handle
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),

                const SizedBox(height: 20),

                // Heading
                Text(
                  'Profile Picture',
                  style: GoogleFonts.tinos(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF07076C),
                  ),
                ),

                const SizedBox(height: 15),

                // Gallery option
                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: Color(0xFF143DF4),
                  ),
                  title: const Text('Choose from gallery'),

                  onTap: () {
                    Navigator.pop(sheetContext);
                    pickAndCropProfileImage(ImageSource.gallery);
                  },
                ),

                // Camera option
                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: Color(0xFF143DF4),
                  ),
                  title: const Text('Take a photo'),
                  onTap: (){
                    Navigator.pop(sheetContext);
                    pickAndCropProfileImage(ImageSource.camera);
                  },
                ),

                if (hasPhoto) ...[

                  // View picture option
                  ListTile(
                    leading: const Icon(
                      Icons.visibility_outlined,
                      color: Color(0xFF143DF4),
                    ),
                    title: const Text('View profile picture'),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      viewProfilePicture();
                    },
                  ),

                  const Divider(),

                  // Remove picture option
                  ListTile(
                    leading: const Icon(
                      Icons.delete_outline,
                      color: Colors.red,
                    ),
                    title: const Text(
                      'Remove profile picture',
                      style: TextStyle(color: Colors.red),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      removeProfilePicture();
                    },
                  ),

                ],
              ],
            ),
          ),
        );
      },
    );
  }

  // Remove the saved profile picture after confirmation.
  Future<void> removeProfilePicture() async {
    if (isUploadingImage) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove Profile Picture?'),
        content: const Text(
          'Are you sure you want to remove your profile picture?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Remove', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true || isUploadingImage) return;
    setState(() => isUploadingImage = true);

    try {
      await UserService().removeProfilePicture();
      if (!mounted) return;
      setState(() {
        selectedProfileImage = null;
        userProfile?.remove('photoURL');
        userProfile?.remove('photoPublicId');
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture removed successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to remove profile picture: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => isUploadingImage = false);
    }
  }

  // Select, crop and upload a profile image.
  Future<void> pickAndCropProfileImage(ImageSource source) async {
    if (isUploadingImage) return;
    setState(() => isUploadingImage = true);

    try {
      final XFile? pickedImage = await ImagePicker().pickImage(
        source: source,
      );
      if (pickedImage == null || !mounted) return;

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
      if (croppedImage == null || !mounted) return;

      final imageFile = File(croppedImage.path);
      final downloadURL = await UserService().uploadProfilePicture(imageFile);
      if (!mounted) return;

      // Keep the previous picture until the upload succeeds.
      setState(() {
        selectedProfileImage = null;
        userProfile?['photoURL'] = downloadURL;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile picture updated successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      debugPrint('PROFILE IMAGE ERROR: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to update picture: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => isUploadingImage = false);
    }
  }

  Widget buildMyListingsButton() {
    return Container(
      margin: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 8,
      ),

      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(15),
      ),

      child: ListTile(
        leading: const Icon(
          Icons.inventory_2_outlined,
          color: Color(0xFF143DF4),
          size: 28,
        ),

        title: Text(
          'My Listings',
          style: GoogleFonts.tinos(
            fontSize: 19,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF07076C),
          ),
        ),

        subtitle: const Text(
          'View and manage your published items',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),

        trailing: const Icon(
          Icons.arrow_forward_ios_rounded,
          size: 16,
          color: Color(0xFF143DF4),
        ),

        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const MyListings(),
            ),
          );
        },
      ),
    );
  }

  @override
  void initState() {
    super.initState();

    // Load profile when screen opens
    loadProfile();
  }

  @override
  Widget build(BuildContext context) {
    final name = userProfile?['name'] ?? 'No name available';
    final email = userProfile?['email'] ?? 'No email available';
    final photoURL = userProfile?['photoURL'];

    return Scaffold(
      appBar: const AppbarWidget(),

      body: Center(
        child: isLoading
            ? const CircularProgressIndicator()
            : userProfile == null
            ? const Text('Unable to load profile')
            : Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Profile picture
            Stack(
              children: [
                CircleAvatar(
                  radius: 50,
                  backgroundImage: selectedProfileImage != null
                      ? FileImage(selectedProfileImage!)
                      : photoURL != null && photoURL.toString().isNotEmpty
                      ? NetworkImage(photoURL.toString())
                      : null,
                  child:
                  selectedProfileImage == null &&
                      (photoURL == null ||
                          photoURL.toString().isEmpty)
                      ? const Icon(Icons.person, size: 50)
                      : null,
                ),

                if (isUploadingImage)
                  Positioned.fill(
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 3,
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.orangeAccent,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      icon: const Icon(
                        Icons.camera_alt,
                        color: Colors.white,
                        size: 18,
                      ),
                      onPressed: isUploadingImage
                          ? null
                          : showProfilePictureOptions,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // User name
            Text(
              name,
              style: GoogleFonts.tinos(
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 8),

            // User email
            Text(
              email,
              style: GoogleFonts.tinos(fontSize: 16, color: Colors.grey),
            ),

            TextButton.icon(
              onPressed: editName,
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit Name'),
            ),

            const SizedBox(height: 40),

            buildMyListingsButton(),

            const SizedBox(height: 15),
            // Existing Signout button
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(25),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: const Color(0xFFF4F6FD),
                  foregroundColor: const Color(0xFF6B7280),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                    side: const BorderSide(
                      color: Color(0xFFE2E8F0),
                      width: 1,
                    ),
                  ),
                ),
                onPressed: () async {
                  await signOutUser(context);
                },
                child: Text(
                  "Signout",
                  style: GoogleFonts.tinos(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF6B7280),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),

      bottomNavigationBar: CustomBottomNavigation(
        selectedIndex: 4,
        onTabSelected: (index) {
          if (index == 0) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(builder: (context) => const Home()),
            );
          }
        },
      ),
    );
  }
}

//EDIT NAME POPUP:

class EditNameDialog extends StatefulWidget {
  final String initialName;

  const EditNameDialog({super.key, required this.initialName});

  @override
  State<EditNameDialog> createState() => _EditNameDialogState();
}

class _EditNameDialogState extends State<EditNameDialog> {
  late TextEditingController controller;

  @override
  void initState() {
    super.initState();

    controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit Name'),

      content: TextField(
        controller: controller,
        decoration: const InputDecoration(
          labelText: 'Enter your name',
          border: OutlineInputBorder(),
        ),
      ),

      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(context);
          },
          child: const Text('Cancel'),
        ),

        ElevatedButton(
          onPressed: () {
            Navigator.pop(context, controller.text.trim());
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
