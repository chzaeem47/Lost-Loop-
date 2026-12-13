import 'dart:io';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'create_listing_actions.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/features/listings/listing_model.dart';

class CreateListing extends StatefulWidget {
  final ListingModel? existingListing;

  const CreateListing({super.key, this.existingListing});

  @override
  State<CreateListing> createState() => _CreateListingState();
}

class _CreateListingState extends State<CreateListing> {
  // Theme colors
  static const Color primaryColor = Color(0xFF07076C);
  static const Color secondaryColor = Color(0xFF143DF4);

  //IMAGE PICKER
  final CreateListingActions _actions = CreateListingActions();

  //IMAGE PICKS ARRAY
  final List<File> selectedImages = [];
  final List<String> existingImageUrls = [];
  final List<String> existingImagePublicIds = [];

  bool get isEditMode => widget.existingListing != null;
  int get totalImages => existingImageUrls.length + selectedImages.length;

  @override
  void initState() {
    super.initState();
    final listing = widget.existingListing;
    if (listing == null) return;
    titleController.text = listing.title;
    descriptionController.text = listing.description;
    locationController.text = listing.location;
    selectedType = listing.type;
    selectedCategory = categories.contains(listing.category)
        ? listing.category
        : null;
    selectedDate = listing.incidentDate;
    existingImageUrls.addAll(listing.imageUrls);
    existingImagePublicIds.addAll(listing.imagePublicIds);
  }

  void removeExistingImage(int index) {
    if (isPickingImages || isPublishing) return;
    setState(() {
      existingImageUrls.removeAt(index);
      existingImagePublicIds.removeAt(index);
    });
  }

  //MAX 2 IMAGES SELECTED
  static const int maxImages = 2;
  //INITIALLY PICK IMAGE FALSE
  bool isPickingImages = false;

  bool isPublishing = false;
  // GPS location state
  bool isGettingLocation = false;

  Position? capturedPosition;

  String? locationError;

  bool get hasCapturedLocation => capturedPosition != null;

  int uploadedImages = 0;

  String publishingMessage = '';

  // Form key
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  // Text controllers
  final TextEditingController titleController = TextEditingController();

  final TextEditingController descriptionController = TextEditingController();

  final TextEditingController locationController = TextEditingController();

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

  Widget buildLocationCaptureSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        SizedBox(
          width: double.infinity,
          height: 52,

          child: OutlinedButton.icon(
            onPressed: isGettingLocation || isPublishing || isPickingImages
                ? null
                : getCurrentLocation,

            icon: isGettingLocation
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: secondaryColor,
                    ),
                  )
                : Icon(
                    hasCapturedLocation ? Icons.refresh : Icons.my_location,
                    size: 21,
                  ),

            label: Text(
              isGettingLocation
                  ? 'Getting Location...'
                  : hasCapturedLocation
                  ? 'Refresh Current Location'
                  : 'Get Current Location',

              style: GoogleFonts.ibmPlexSans(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),

            style: OutlinedButton.styleFrom(
              foregroundColor: secondaryColor,

              backgroundColor: secondaryColor.withValues(alpha: 0.04),

              side: const BorderSide(color: secondaryColor, width: 1.3),

              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),

        const SizedBox(height: 10),

        // SUCCESS STATE
        if (hasCapturedLocation)
          const Row(
            children: [
              Icon(Icons.check_circle, color: Colors.green, size: 19),

              SizedBox(width: 7),

              Expanded(
                child: Text(
                  'Location captured successfully',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          )
        // ERROR STATE
        else if (locationError != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 19),

              const SizedBox(width: 7),

              Expanded(
                child: Text(
                  locationError!,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),
            ],
          )
        // INITIAL STATE
        else
          const Text(
            'Capture your location within 1 km of COMSATS.',
            style: TextStyle(color: Colors.black54, fontSize: 12),
          ),
      ],
    );
  }

  Future<void> getCurrentLocation() async {
    // Prevent duplicate requests.
    if (isGettingLocation || isPublishing || isPickingImages) {
      return;
    }

    // Start loading and clear previous results.
    setState(() {
      isGettingLocation = true;
      capturedPosition = null;
      locationError = null;
    });

    try {
      final position = await _actions.captureCurrentLocation();

      if (!mounted) return;

      // Store the validated position.
      setState(() {
        capturedPosition = position;
      });

      // Temporary debugging for testing.
      debugPrint('Captured Latitude: ${position.latitude}');

      debugPrint('Captured Longitude: ${position.longitude}');

      debugPrint('GPS Accuracy: ${position.accuracy} meters');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        capturedPosition = null;

        locationError = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() {
          isGettingLocation = false;
        });
      }
    }
  }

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

  Future<void> publishListing() async {
    // Prevent duplicate submissions
    if (isPublishing ||
        isPickingImages ||
        isGettingLocation) {
      return;
    }

    // Validate form
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // Validate date
    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a date'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    // Verify authentication
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please sign in first'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final original = widget.existingListing;
    if (original != null && original.ownerId != user.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You can only edit your own listings')),
      );
      return;
    }
    if (totalImages > maxImages ||
        existingImageUrls.length != existingImagePublicIds.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Invalid images. Please check your photos.'),
        ),
      );
      return;
    }
    final retainedUrls = List<String>.of(existingImageUrls);
    final retainedIds = List<String>.of(existingImagePublicIds);
    // Capture form values before asynchronous operations
    final title = titleController.text.trim();
    final description = descriptionController.text.trim();
    final location = locationController.text.trim();
    final category = selectedCategory!;
    final type = selectedType;
    final incidentDate = selectedDate!;
    final images = List<File>.from(selectedImages);

    // Close keyboard
    FocusScope.of(context).unfocus();

    // Start publishing
    setState(() {
      isPublishing = true;
      uploadedImages = 0;
      publishingMessage = 'Preparing listing...';
    });

    try {
      await _actions.publish(
        ownerId: user.uid,
        original: original,
        title: title,
        description: description,
        location: location,
        category: category,
        type: type,
        incidentDate: incidentDate,
        images: images,
        retainedUrls: retainedUrls,
        retainedIds: retainedIds,
        isActive: () => mounted,
        onMessage: (message) {
          if (mounted) setState(() => publishingMessage = message);
        },
        onProgress: (completed, total) {
          if (!mounted) return;
          setState(() {
            uploadedImages = completed;
            publishingMessage = 'Uploading images: $completed/$total';
          });
        },
      );

      if (!mounted) return;

      // STEP 7: Show success message
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditMode
                ? 'Listing updated successfully!'
                : 'Listing published successfully!',
          ),
          backgroundColor: Colors.green,
        ),
      );

      setState(() {
        isPublishing = false;
      });

      // Return to previous screen
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      debugPrint('PUBLISH LISTING ERROR: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isEditMode
                ? 'Unable to update listing. Please try again.'
                : 'Unable to publish listing. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isPublishing = false;
          uploadedImages = 0;
          publishingMessage = '';
        });
      }
    }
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
  InputDecoration fieldDecoration(String hint, IconData icon) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: secondaryColor),
      filled: true,
      fillColor: Colors.grey.shade50,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: secondaryColor, width: 1.5),
      ),
    );
  }

  // LOST / FOUND BUTTON
  Widget typeButton(String type, String label, IconData icon) {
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
          padding: const EdgeInsets.symmetric(vertical: 15),

          decoration: BoxDecoration(
            color: isSelected ? secondaryColor : Colors.grey.shade100,

            borderRadius: BorderRadius.circular(12),

            border: Border.all(
              color: isSelected ? secondaryColor : Colors.grey.shade300,
            ),
          ),

          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: isSelected ? Colors.white : primaryColor),

              const SizedBox(width: 8),

              Text(
                label,
                style: GoogleFonts.tinos(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: isSelected ? Colors.white : primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //PUBLISH ITEMS PROGRESSING
  Widget buildPublishingOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black54,

        child: Center(
          child: Container(
            width: 280,
            padding: const EdgeInsets.all(25),

            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),

            child: Column(
              mainAxisSize: MainAxisSize.min,

              children: [
                const CircularProgressIndicator(color: secondaryColor),

                const SizedBox(height: 20),

                Text(
                  isEditMode ? 'Saving Changes' : 'Publishing Listing',

                  style: GoogleFonts.tinos(
                    fontSize: 23,
                    fontWeight: FontWeight.bold,
                    color: primaryColor,
                  ),
                ),

                const SizedBox(height: 12),

                Text(
                  publishingMessage,
                  textAlign: TextAlign.center,

                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                ),

                if (selectedImages.isNotEmpty) ...[
                  const SizedBox(height: 20),

                  LinearProgressIndicator(
                    value: uploadedImages / selectedImages.length,

                    color: secondaryColor,
                    backgroundColor: Colors.grey.shade200,
                  ),

                  const SizedBox(height: 8),

                  Text(
                    '$uploadedImages/'
                    '${selectedImages.length} images uploaded',
                  ),
                ],

                const SizedBox(height: 15),

                const Text(
                  'Please wait...',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  //CROP IMAGE FUNCTION
  //IMAGE PICK FROM GALLERY
  Future<void> pickImagesFromGallery() async {
    if (isPublishing || isPickingImages || totalImages >= maxImages) {
      return;
    }

    setState(() {
      isPickingImages = true;
    });

    try {
      final int remainingSlots = maxImages - totalImages;

      final List<XFile> pickedImages = await _actions.pickGallery();

      if (!mounted || pickedImages.isEmpty) {
        return;
      }

      for (final image in pickedImages.take(remainingSlots)) {
        if (!mounted) return;

        final File? croppedImage = await _actions.cropListingImage(image.path);

        if (!mounted) return;

        if (croppedImage != null) {
          setState(() {
            selectedImages.add(croppedImage);
          });
        }
      }

      if (pickedImages.length > remainingSlots && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('You can add a maximum of $maxImages images'),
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
    if (isPublishing || isPickingImages || totalImages >= maxImages) {
      return;
    }

    setState(() {
      isPickingImages = true;
    });

    try {
      final XFile? pickedImage = await _actions.takePhoto();

      if (pickedImage == null || !mounted) {
        return;
      }

      final File? croppedImage = await _actions.cropListingImage(
        pickedImage.path,
      );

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
    if (isPublishing || isPickingImages || totalImages >= maxImages) {
      return;
    }

    showModalBottomSheet(
      context: context,

      backgroundColor: Colors.white,

      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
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

                  title: const Text('Choose from gallery'),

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
    if (isPickingImages || isPublishing) return;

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
          mainAxisAlignment: MainAxisAlignment.spaceBetween,

          children: [
            fieldLabel('Item Photos'),

            Text(
              '$totalImages/$maxImages',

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
            // DISPLAY RETAINED CLOUDINARY IMAGES
            ...List.generate(existingImageUrls.length, (index) {
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      existingImageUrls[index],
                      width: 95,
                      height: 110,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        width: 95,
                        height: 110,
                        color: const Color(0xFFF0F2F8),
                        child: const Icon(Icons.image_not_supported_outlined),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: GestureDetector(
                      onTap: isPickingImages || isPublishing
                          ? null
                          : () => removeExistingImage(index),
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
            }),

            // DISPLAY SELECTED IMAGES
            ...List.generate(selectedImages.length, (index) {
              return Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),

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
                      onTap: isPickingImages ? null : () => removeImage(index),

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
            }),

            // ADD MORE IMAGES BUTTON
            if (totalImages < maxImages)
              InkWell(
                onTap: isPickingImages ? null : showImageOptions,

                borderRadius: BorderRadius.circular(12),

                child: Container(
                  width: 95,
                  height: 110,

                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F7FF),

                    borderRadius: BorderRadius.circular(12),

                    border: Border.all(
                      color: secondaryColor.withValues(alpha: 0.4),
                    ),
                  ),

                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,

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
                          style: TextStyle(color: secondaryColor, fontSize: 12),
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
          'You can upload up to $maxImages photos',
          style: TextStyle(color: Colors.grey, fontSize: 12),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isLost = selectedType == 'lost';

    return PopScope(
      canPop: !isPublishing,
      child: Scaffold(
        backgroundColor: Colors.white,

        appBar: AppBar(
          automaticallyImplyLeading: !isPublishing,
          backgroundColor: primaryColor,
          foregroundColor: Colors.white,
          centerTitle: true,
          elevation: 0,

          title: Text(
            isEditMode ? 'Edit Listing' : 'Create Listing',
            style: GoogleFonts.tinos(fontSize: 25, fontWeight: FontWeight.bold),
          ),
        ),

        body: Stack(
          children: [
            SafeArea(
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
                          typeButton('lost', 'Lost Item', Icons.search),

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
                          if (value == null || value.trim().isEmpty) {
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
                      fieldLabel(isLost ? 'Lost Location' : 'Found Location'),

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
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter the location';
                          }

                          return null;
                        },
                      ),

                      const SizedBox(height: 8),

                      // GPS LOCATION CAPTURE
                      buildLocationCaptureSection(),

                      const SizedBox(height: 20),

                      // INCIDENT DATE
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
                          if (value == null || value.trim().isEmpty) {
                            return 'Please enter the location';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 15),

                      // INCIDENT DATE
                      fieldLabel(isLost ? 'Date Lost' : 'Date Found'),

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
                          if (value == null || value.trim().isEmpty) {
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
                          onPressed: isPublishing ||
                              isPickingImages ||
                              isGettingLocation
                              ? null
                              : publishListing,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor: primaryColor.withValues(
                              alpha: 0.6,
                            ),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),

                          child: isPublishing
                              ? const SizedBox(
                                  width: 25,
                                  height: 25,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 3,
                                  ),
                                )
                              : Text(
                                  isEditMode
                                      ? 'Save Changes'
                                      : 'Publish Listing',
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
            if (isPublishing) ...[
              const ModalBarrier(dismissible: false, color: Colors.transparent),
              buildPublishingOverlay(),
            ],
          ],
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
