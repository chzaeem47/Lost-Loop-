import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class CreateListing extends StatefulWidget {
  const CreateListing({super.key});

  @override
  State<CreateListing> createState() => _CreateListingState();
}

class _CreateListingState extends State<CreateListing> {

  // Theme colors
  static const Color primaryColor = Color(0xFF07076C);
  static const Color secondaryColor = Color(0xFF143DF4);

  //IMAGE PICKER
  final ImagePicker imagePicker = ImagePicker();

  //IMAGE PICKS ARRAY
  final List<File> selectedImages = [];

  //MAX 2 IMAGES SELECTED
  static const int maxImages = 2;
  //INITIALLY PICK IMAGE FALSE
  bool isPickingImages = false;

  // Form key
  final GlobalKey<FormState> _formKey =
  GlobalKey<FormState>();

  // Text controllers
  final TextEditingController titleController =
  TextEditingController();

  final TextEditingController descriptionController =
  TextEditingController();

  final TextEditingController locationController =
  TextEditingController();

  // Selected values
  String selectedType = 'lost';
  String? selectedCategory;
  DateTime? selectedDate;

  // Available categories
  final List<String> categories = [
    'Electronics',
    'Bags',
    'Wallets',
    'Keys',
    'Documents',
    'Clothing',
    'Accessories',
    'Books',
    'Other',
  ];

  // DATE PICKER
  Future<void> selectDate() async {

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );

    if (pickedDate != null && mounted) {
      setState(() {
        selectedDate = pickedDate;
      });
    }
  }

  // FORM VALIDATION
  void publishListing() {

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a date'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Temporary testing
    debugPrint('Title: ${titleController.text.trim()}');
    debugPrint('Type: $selectedType');
    debugPrint('Category: $selectedCategory');
    debugPrint('Location: ${locationController.text.trim()}');
    debugPrint('Description: ${descriptionController.text.trim()}');
    debugPrint('Date: $selectedDate');

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Form validated successfully!'),
        backgroundColor: Colors.green,
      ),
    );
  }

  // REUSABLE FIELD LABEL
  Widget fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: GoogleFonts.tinos(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: primaryColor,
        ),
      ),
    );
  }

  // REUSABLE INPUT DECORATION
  InputDecoration fieldDecoration(
      String hint,
      IconData icon,
      ) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(
        icon,
        color: secondaryColor,
      ),
      filled: true,
      fillColor: Colors.grey.shade50,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Colors.grey.shade300,
        ),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(
          color: Colors.grey.shade300,
        ),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: secondaryColor,
          width: 1.5,
        ),
      ),
    );
  }

  // LOST / FOUND BUTTON
  Widget typeButton(
      String type,
      String label,
      IconData icon,
      ) {

    final bool isSelected = selectedType == type;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          setState(() {
            selectedType = type;
          });
        },

        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(
            vertical: 15,
          ),

          decoration: BoxDecoration(
            color: isSelected
                ? secondaryColor
                : Colors.grey.shade100,

            borderRadius: BorderRadius.circular(12),

            border: Border.all(
              color: isSelected
                  ? secondaryColor
                  : Colors.grey.shade300,
            ),
          ),

          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                color: isSelected
                    ? Colors.white
                    : primaryColor,
              ),

              const SizedBox(width: 8),

              Text(
                label,
                style: GoogleFonts.tinos(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: isSelected
                      ? Colors.white
                      : primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //CROP IMAGE FUNCTION
  Future<File?> cropListingImage(String imagePath) async {

    final CroppedFile? croppedImage =
    await ImageCropper().cropImage(

      sourcePath: imagePath,

      compressQuality: 80,

      maxWidth: 1600,
      maxHeight: 1600,

      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Crop Item Photo',
          toolbarColor: primaryColor,
          toolbarWidgetColor: Colors.white,
          lockAspectRatio: false,
        ),

        IOSUiSettings(
          title: 'Crop Item Photo',
          aspectRatioLockEnabled: false,
        ),
      ],
    );

    if (croppedImage == null) {
      return null;
    }

    return File(croppedImage.path);
  }

  //IMAGE PICK FROM GALLERY
  Future<void> pickImagesFromGallery() async {

    if (isPickingImages ||
        selectedImages.length >= maxImages) {
      return;
    }

    setState(() {
      isPickingImages = true;
    });

    try {

      final int remainingSlots =
          maxImages - selectedImages.length;

      final List<XFile> pickedImages =
      await imagePicker.pickMultiImage(
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (!mounted || pickedImages.isEmpty) {
        return;
      }

      for (final image
      in pickedImages.take(remainingSlots)) {

        if (!mounted) return;

        final File? croppedImage =
        await cropListingImage(image.path);

        if (!mounted) return;

        if (croppedImage != null) {
          setState(() {
            selectedImages.add(croppedImage);
          });
        }
      }

      if (pickedImages.length > remainingSlots &&
          mounted) {

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'You can add a maximum of 3 images',
            ),
          ),
        );
      }

    } catch (e) {

      debugPrint('GALLERY IMAGE ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to select images'),
          backgroundColor: Colors.red,
        ),
      );

    } finally {

      if (mounted) {
        setState(() {
          isPickingImages = false;
        });
      }
    }
  }

  //CAPTURE IMG FROM CAMERA
  Future<void> takeListingPhoto() async {

    if (isPickingImages ||
        selectedImages.length >= maxImages) {
      return;
    }

    setState(() {
      isPickingImages = true;
    });

    try {

      final XFile? pickedImage =
      await imagePicker.pickImage(

        source: ImageSource.camera,
        imageQuality: 85,
        maxWidth: 1600,
        maxHeight: 1600,
      );

      if (pickedImage == null || !mounted) {
        return;
      }

      final File? croppedImage =
      await cropListingImage(pickedImage.path);

      if (croppedImage == null || !mounted) {
        return;
      }

      setState(() {
        selectedImages.add(croppedImage);
      });

    } catch (e) {

      debugPrint('CAMERA IMAGE ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Unable to capture image'),
          backgroundColor: Colors.red,
        ),
      );

    } finally {

      if (mounted) {
        setState(() {
          isPickingImages = false;
        });
      }
    }
  }

  //BOTTOM POPUP FOR DIFF ACTION SELECTION OF IMAGES
  void showImageOptions() {

    if (isPickingImages ||
        selectedImages.length >= maxImages) {
      return;
    }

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
            padding: const EdgeInsets.all(20),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [

                Text(
                  'Add Item Photos',
                  style: GoogleFonts.tinos(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),

                const SizedBox(height: 15),

                ListTile(
                  leading: const Icon(
                    Icons.photo_library_outlined,
                    color: secondaryColor,
                  ),

                  title: const Text(
                    'Choose from gallery',
                  ),

                  onTap: () {
                    Navigator.pop(sheetContext);
                    pickImagesFromGallery();
                  },
                ),

                ListTile(
                  leading: const Icon(
                    Icons.camera_alt_outlined,
                    color: secondaryColor,
                  ),

                  title: const Text('Take a photo'),

                  onTap: () {
                    Navigator.pop(sheetContext);
                    takeListingPhoto();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  //IMAGE REMOVAL
  void removeImage(int index) {

    if (isPickingImages) return;

    setState(() {
      selectedImages.removeAt(index);
    });
  }

  //REUSABLE IMAGE PICKER WIDGET
  Widget buildImageSection() {

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [

        Row(
          mainAxisAlignment:
          MainAxisAlignment.spaceBetween,

          children: [

            fieldLabel('Item Photos'),

            Text(
              '${selectedImages.length}/$maxImages',

              style: const TextStyle(
                color: secondaryColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),

        const SizedBox(height: 5),

        Wrap(
          spacing: 10,
          runSpacing: 10,

          children: [

            // DISPLAY SELECTED IMAGES
            ...List.generate(
              selectedImages.length,
                  (index) {

                return Stack(
                  children: [

                    ClipRRect(
                      borderRadius:
                      BorderRadius.circular(12),

                      child: Image.file(
                        selectedImages[index],
                        width: 95,
                        height: 110,
                        fit: BoxFit.cover,
                      ),
                    ),

                    // REMOVE IMAGE BUTTON
                    Positioned(
                      top: 4,
                      right: 4,

                      child: GestureDetector(
                        onTap: isPickingImages
                            ? null
                            : () => removeImage(index),

                        child: Container(
                          padding: const EdgeInsets.all(5),

                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),

                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 17,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),

            // ADD MORE IMAGES BUTTON
            if (selectedImages.length < maxImages)

              InkWell(
                onTap: isPickingImages
                    ? null
                    : showImageOptions,

                borderRadius: BorderRadius.circular(12),

                child: Container(
                  width: 95,
                  height: 110,

                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FF),

                    borderRadius:
                    BorderRadius.circular(12),

                    border: Border.all(
                      color: secondaryColor.withValues(
                        alpha: 0.4,
                      ),
                    ),
                  ),

                  child: Column(
                    mainAxisAlignment:
                    MainAxisAlignment.center,

                    children: [

                      if (isPickingImages)

                        const SizedBox(
                          width: 25,
                          height: 25,

                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: secondaryColor,
                          ),
                        )

                      else ...[

                        const Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 32,
                          color: secondaryColor,
                        ),

                        const SizedBox(height: 5),

                        const Text(
                          'Add Photo',
                          style: TextStyle(
                            color: secondaryColor,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 10),

        const Text(
          'You can upload up to 3 photos',
          style: TextStyle(
            color: Colors.grey,
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {

    final bool isLost = selectedType == 'lost';

    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        centerTitle: true,
        elevation: 0,

        title: Text(
          'Create Listing',
          style: GoogleFonts.tinos(
            fontSize: 25,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [

                // REPORT TYPE
                fieldLabel('What would you like to report?'),

                Row(
                  children: [
                    typeButton(
                      'lost',
                      'Lost Item',
                      Icons.search,
                    ),

                    const SizedBox(width: 12),

                    typeButton(
                      'found',
                      'Found Item',
                      Icons.inventory_2_outlined,
                    ),
                  ],
                ),

                const SizedBox(height: 25),

                // IMAGE SECTION
                buildImageSection(),

                const SizedBox(height: 25),

                // ITEM NAME
                fieldLabel('Item Name'),

                TextFormField(
                  controller: titleController,
                  maxLength: 100,

                  decoration: fieldDecoration(
                    'e.g. Black Backpack',
                    Icons.inventory_2_outlined,
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter the item name';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 15),

                // CATEGORY
                fieldLabel('Category'),

                DropdownButtonFormField<String>(
                  initialValue: selectedCategory,
                  isExpanded: true,

                  decoration: fieldDecoration(
                    'Select category',
                    Icons.category_outlined,
                  ),

                  items: categories.map((category) {
                    return DropdownMenuItem<String>(
                      value: category,
                      child: Text(category),
                    );
                  }).toList(),

                  onChanged: (value) {
                    setState(() {
                      selectedCategory = value;
                    });
                  },

                  validator: (value) {
                    if (value == null) {
                      return 'Please select a category';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // LOCATION
                fieldLabel(
                  isLost ? 'Lost Location' : 'Found Location',
                ),

                TextFormField(
                  controller: locationController,
                  maxLength: 150,

                  decoration: fieldDecoration(
                    isLost
                        ? 'Where did you lose the item?'
                        : 'Where did you find the item?',
                    Icons.location_on_outlined,
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter the location';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 15),

                // INCIDENT DATE
                fieldLabel(
                  isLost ? 'Date Lost' : 'Date Found',
                ),

                InkWell(
                  onTap: selectDate,
                  borderRadius: BorderRadius.circular(12),

                  child: InputDecorator(
                    decoration: fieldDecoration(
                      'Select date',
                      Icons.calendar_month_outlined,
                    ),

                    child: Text(
                      selectedDate == null
                          ? 'Select date'
                          : '${selectedDate!.day}/'
                          '${selectedDate!.month}/'
                          '${selectedDate!.year}',

                      style: TextStyle(
                        fontSize: 16,
                        color: selectedDate == null
                            ? Colors.grey
                            : Colors.black,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // DESCRIPTION
                fieldLabel('Description'),

                TextFormField(
                  controller: descriptionController,
                  maxLines: 5,
                  maxLength: 1000,

                  decoration: fieldDecoration(
                    isLost
                        ? 'Describe your missing item...'
                        : 'Describe the item you found...',
                    Icons.description_outlined,
                  ),

                  validator: (value) {
                    if (value == null ||
                        value.trim().isEmpty) {
                      return 'Please enter a description';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // PUBLISH BUTTON
                SizedBox(
                  width: double.infinity,
                  height: 55,

                  child: ElevatedButton(
                    onPressed: isPickingImages ? null : publishListing,

                    style: ElevatedButton.styleFrom(
                      backgroundColor: primaryColor,
                      foregroundColor: Colors.white,

                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                    ),

                    child: Text(
                      'Publish Listing',
                      style: GoogleFonts.tinos(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    locationController.dispose();

    super.dispose();
  }
}
