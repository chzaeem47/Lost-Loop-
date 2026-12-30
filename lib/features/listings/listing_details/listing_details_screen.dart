import 'package:semes_project/features/activity/bookmark.dart';
import 'package:semes_project/shared/loop_touch.dart';
import 'dart:ui' show ImageFilter;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/listings/listing_model.dart';
import 'package:semes_project/features/listings/listing_service.dart';
import 'package:semes_project/features/messaging/chat_screen.dart';

import '../../../shared/widgets/custom_loader.dart';
import '../../../shared/widgets/app_feedback.dart';

class ListingDetails extends StatefulWidget {
  final ListingModel listing;

  const ListingDetails({super.key, required this.listing});

  @override
  State<ListingDetails> createState() => _ListingDetailsState();
}

class _ListingDetailsState extends State<ListingDetails> {
  // Same colors as the existing LostLoop app bar and listing cards.
  static const _background = Color(0xFFE4EEFD);
  static const _navy = Color(0xFF10143D);
  static const _blue = Color(0xFF143DF4);
  static const _muted = Color(0xFF52617D);

  int _imageIndex = 0;
  List<String> _galleryImages = const [];
  late Stream<ListingModel?> _listingStream;

  @override
  void initState() {
    super.initState();
    _listingStream = ListingService().watchListingById(widget.listing.id);
  }

  @override
  void didUpdateWidget(covariant ListingDetails oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listing.id != widget.listing.id) {
      _galleryImages = const [];
      _imageIndex = 0;
      _listingStream = ListingService().watchListingById(widget.listing.id);
    }
  }

  void _retryLoading() {
    setState(() {
      _listingStream = ListingService().watchListingById(widget.listing.id);
    });
  }

  TextStyle _text(
    double size, {
    Color color = _navy,
    FontWeight weight = FontWeight.w600,
    double height = 1.25,
  }) => GoogleFonts.ibmPlexSans(color: color, fontSize: size, fontWeight: weight, height: height);

  BoxDecoration _glass({double radius = 22, bool raised = true}) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF1F7FF), _background, Color(0xFFD7E6FC)],
      stops: [0, .49, 1],
    ),
    border: Border.all(color: const Color(0xFFF7FBFF), width: 1.5),
    boxShadow: raised
        ? const [
            BoxShadow(
              color: Color(0x6582A9E8),
              blurRadius: 13,
              spreadRadius: -2,
              offset: Offset(3, 7),
            ),
            BoxShadow(
              color: Color(0xB0FFFFFF),
              blurRadius: 8,
              spreadRadius: -1,
              offset: Offset(-3, -3),
            ),
          ]
        : null,
  );

  Widget _unavailable(String message, {bool retry = false}) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info_outline, size: 54, color: _blue),
              const SizedBox(height: 14),
              Text(message, textAlign: TextAlign.center, style: _text(17)),
              const SizedBox(height: 16),
              if (retry)
                ElevatedButton(
                  style: const ButtonStyle(enableFeedback: false),
                  onPressed: LoopTouch.bind(Cue.tap, _retryLoading),
                  child: const Text('Try Again'),
                ),
              TextButton(
                style: const ButtonStyle(enableFeedback: false),
                onPressed: LoopTouch.bind(Cue.nav, () => Navigator.maybePop(context)),
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => const ColoredBox(
    color: Color(0xFFDCE9FB),
    child: Center(child: Icon(Icons.image_not_supported_outlined, size: 62, color: _muted)),
  );

  Widget _networkImage(String url, {BoxFit fit = BoxFit.cover}) {
    return Image.network(
      url,
      width: double.infinity,
      height: double.infinity,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const ColoredBox(
          color: _background,
          child: Center(child: CustomLoader(size: 80)),
        );
      },
      errorBuilder: (context, error, stackTrace) => _imagePlaceholder(),
    );
  }

  void _viewFullImage(String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: SizedBox.expand(child: _networkImage(url, fit: BoxFit.contain)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _photoButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: Color(0x320D2048), blurRadius: 10, offset: Offset(0, 4))],
      ),
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
          child: Material(
            color: Colors.transparent,
            child: Ink(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xF7FFFFFF), Color(0xD9DAE8FB)],
                ),
                border: Border.all(color: const Color(0xF0FFFFFF), width: 1.4),
              ),
              child: IconButton(
                tooltip: tooltip,
                enableFeedback: false,
                onPressed: LoopTouch.bind(Cue.nav, onPressed),
                icon: Icon(icon, color: _navy, size: 23),
                constraints: const BoxConstraints.tightFor(width: 44, height: 44),
                padding: EdgeInsets.zero,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _statusRibbon(ListingModel listing) {
    final resolved = listing.status == 'resolved';
    final lost = listing.type == 'lost';
    final label = resolved
        ? 'Resolved'
        : lost
        ? 'Lost'
        : 'Found';
    final colors = resolved
        ? const [Color(0xFF388B61), Color(0xFF206F4B)]
        : lost
        ? const [Color(0xFFFF5C65), Color(0xFFD91B37)]
        : const [Color(0xFF4AD69B), Color(0xFF09875B)];

    return ClipPath(
      clipper: const _DetailsRibbonClipper(),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(13, 5, 25, 7),
          child: Text(
            label,
            softWrap: true,
            style: _text(
              15,
              color: Colors.white,
              weight: FontWeight.w700,
            ).copyWith(fontStyle: FontStyle.italic),
          ),
        ),
      ),
    );
  }

  Widget _gallery(ListingModel listing, double height, double topInset) {
    final images = listing.imageUrls;
    if (!listEquals(_galleryImages, images)) {
      _galleryImages = List<String>.of(images);
      _imageIndex = 0;
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (images.isEmpty)
            _imagePlaceholder()
          else
            PageView.builder(
              key: ValueKey(_galleryImages),
              itemCount: images.length,
              onPageChanged: (index) {
                if (!mounted || !listEquals(_galleryImages, images)) return;
                setState(() => _imageIndex = index);
              },
              itemBuilder: (context, index) => GestureDetector(
                onTap: LoopTouch.bind(Cue.tap, () => _viewFullImage(images[index])),
                child: _networkImage(images[index]),
              ),
            ),
          // Contrast for the status bar without a separate app bar.
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 110,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x55000000), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 16,
            top: topInset + 9,
            child: _photoButton(
              icon: Icons.arrow_back_rounded,
              tooltip: 'Go back',
              onPressed: () => Navigator.maybePop(context),
            ),
          ),
          Positioned(
            right: 16,
            top: topInset + 9,
            child: Bookmark(listing.id, (saved, toggle) => _photoButton(
              icon: saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
              tooltip: saved ? 'Remove saved item' : 'Save item',
              onPressed: toggle,
            )),
          ),
          Positioned(
            left: 15,
            bottom: 36,
            right: images.isEmpty ? 15 : 78,
            child: Align(alignment: Alignment.centerLeft, child: _statusRibbon(listing)),
          ),
          if (images.isNotEmpty)
            Positioned(
              right: 16,
              bottom: 38,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0x990B1420),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '${_imageIndex + 1}/${images.length}',
                  style: _text(12, color: Colors.white, weight: FontWeight.w700),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _category(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 8),
      decoration: _glass(radius: 25, raised: false),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.layers_outlined, size: 16, color: _blue),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              value.trim().isEmpty ? 'Other' : value.trim(),
              softWrap: true,
              style: _text(12.5, color: _blue, weight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _titleCard(ListingModel listing) {
    final title = Text(
      listing.title.trim().isEmpty ? 'Untitled item' : listing.title,
      softWrap: true,
      style: _text(25, weight: FontWeight.w700, height: 1.15),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 20),
      decoration: _glass(radius: 25),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 250 || MediaQuery.textScalerOf(context).scale(24) > 32) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [title, const SizedBox(height: 10), _category(listing.category)],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(flex: 3, child: title),
              const SizedBox(width: 11),
              Container(width: 1, height: 33, color: const Color(0xEFFFFFFF)),
              const SizedBox(width: 10),
              Flexible(flex: 2, child: _category(listing.category)),
            ],
          );
        },
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value, {VoidCallback? onTap}) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 38,
            width: 38,
            alignment: Alignment.center,
            decoration: _glass(radius: 18, raised: false),
            child: Icon(icon, size: 23, color: _blue),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  softWrap: true,
                  style: _text(13, color: _muted, weight: FontWeight.w500),
                ),
                const SizedBox(height: 3),
                Text(
                  value.trim().isEmpty ? 'Not specified' : value,
                  softWrap: true,
                  style: _text(16, weight: FontWeight.w700, height: 1.3),
                ),
              ],
            ),
          ),
          if (onTap != null) ...[
            const SizedBox(width: 7),
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Icon(Icons.chevron_right_rounded, color: _navy, size: 21),
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(15),
        enableFeedback: false,
        onTap: LoopTouch.bind(Cue.tap, onTap),
        child: content,
      ),
    );
  }

  Future<void> _showLocation(String location) async {
    if (location.trim().isEmpty) return;
    final copy = await AppFeedback.custom<bool>(
      context,
      builder: (dialogContext) => GlossyFeedbackDialog(
        title: 'Location',
        tone: FeedbackTone.info,
        icon: Icons.place_outlined,
        content: SelectableText(location, style: _text(16), textAlign: TextAlign.center),
        confirmLabel: 'Copy',
        cancelLabel: 'Close',
        onConfirm: () => Navigator.pop(dialogContext, true),
        onCancel: () => Navigator.pop(dialogContext, false),
      ),
    );
    if (copy != true || !mounted) return;
    try {
      await Clipboard.setData(ClipboardData(text: location));
      if (mounted) AppFeedback.success(context, 'Location copied.');
    } catch (_) {
      if (mounted) AppFeedback.error(context, 'Could not copy the location.');
    }
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Not available';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')} '
        '${months[local.month - 1]} ${local.year}';
  }

  Widget _detailsCard(ListingModel listing) {
    const divider = Padding(
      padding: EdgeInsets.only(left: 60, right: 12),
      child: Divider(height: 1, thickness: 1, color: Color(0xB0FFFFFF)),
    );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: _glass(radius: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _infoRow(
            Icons.location_on_outlined,
            'Location',
            listing.location,
            onTap: listing.location.trim().isEmpty ? null : () => _showLocation(listing.location),
          ),
          divider,
          // Description replaces the incident-date row and is never truncated.
          _infoRow(Icons.notes_rounded, 'Description', listing.description),
          divider,
          _infoRow(Icons.calendar_month_outlined, 'Date Posted', _formatDate(listing.createdAt)),
        ],
      ),
    );
  }

  Widget _contact(ListingModel listing) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final own = uid == listing.ownerId;
    final resolved = listing.status == 'resolved';

    if (own || resolved || listing.status != 'active') {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: _glass(radius: 25, raised: false),
        child: Text(
          own
              ? 'This is your listing'
              : resolved
              ? 'This listing has been resolved'
              : 'This listing is no longer active',
          textAlign: TextAlign.center,
          softWrap: true,
          style: _text(16, weight: FontWeight.w700),
        ),
      );
    }

    final radius = BorderRadius.circular(30);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF278EFF), Color(0xFF0759F1), Color(0xFF00B6E8)],
          stops: [0, .48, 1],
        ),
        border: Border.all(color: const Color(0xFFF1FAFF), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x651B79ED),
            blurRadius: 13,
            spreadRadius: -2,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          enableFeedback: false,
          onTap: LoopTouch.bind(Cue.nav, () => openListingChat(context, listing)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.chat_bubble_outline_rounded, color: Colors.white, size: 23),
                const SizedBox(width: 12),
                Flexible(
                  child: Text(
                    'Message Owner',
                    textAlign: TextAlign.center,
                    softWrap: true,
                    style: _text(17, color: Colors.white, weight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListing(ListingModel listing) {
    final topInset = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth.clamp(0.0, 560.0).toDouble();
        final heroHeight = (width * .88 + topInset * .25).clamp(250.0, 420.0).toDouble();
        const overlap = 25.0;

        return Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  SingleChildScrollView(
                    child: Center(
                      child: SizedBox(
                        width: width,
                        child: Stack(
                          children: [
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: _gallery(listing, heroHeight, topInset),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(height: heroHeight - overlap),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: _titleCard(listing),
                                ),
                                const SizedBox(height: 15),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 22),
                                  child: _detailsCard(listing),
                                ),
                                const SizedBox(height: 18),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Keep the status icons legible even when scrolling long text.
                  if (topInset > 0)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: topInset,
                      child: IgnorePointer(
                        child: ColoredBox(color: Colors.black.withValues(alpha: .22)),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 15),
              child: Center(
                child: SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: _contact(listing),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      body: StreamBuilder<ListingModel?>(
        stream: _listingStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            final error = snapshot.error;
            if (kDebugMode) {
              debugPrint('LISTING DETAILS ERROR: ${error.runtimeType}');
            }
            final denied = error is FirebaseException && error.code == 'permission-denied';
            return _unavailable(
              denied ? 'This listing is no longer accessible.' : 'Unable to load this listing.',
              retry: true,
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle.dark,
              child: Center(child: CustomLoader(size: 100)),
            );
          }

          final listing = snapshot.data;
          if (listing == null) return _unavailable('This listing is no longer available.');
          return AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.light,
              statusBarBrightness: Brightness.dark,
              systemNavigationBarColor: _background,
              systemNavigationBarIconBrightness: Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            ),
            child: _buildListing(listing),
          );
        },
      ),
    );
  }
}

class _DetailsRibbonClipper extends CustomClipper<Path> {
  const _DetailsRibbonClipper();

  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..moveTo(0, h)
      ..lineTo(0, 13)
      ..quadraticBezierTo(0, 0, 15, 0)
      ..lineTo(w - 7, 0)
      ..quadraticBezierTo(w, 0, w - 3, 7)
      ..lineTo(w - 18, h - 6)
      ..quadraticBezierTo(w - 22, h, w - 33, h)
      ..close();
  }

  @override
  bool shouldReclip(covariant _DetailsRibbonClipper oldClipper) => false;
}

