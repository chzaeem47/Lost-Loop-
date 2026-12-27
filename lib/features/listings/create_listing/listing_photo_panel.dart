part of 'create_listing_screen.dart';

class _PhotoPanel extends StatelessWidget {
  const _PhotoPanel({
    required this.files,
    required this.draftKey,
    required this.urls,
    required this.camera,
    required this.gallery,
    required this.remove,
    required this.generate,
    required this.cancel,
    required this.undo,
    required this.busy,
    required this.generating,
    required this.error,
    required this.draft,
  });
  final GlobalKey draftKey;
  final List<File> files;
  final List<String> urls;
  final VoidCallback camera, gallery, generate, cancel, undo;
  final ValueChanged<int> remove;
  final bool busy, generating;
  final String? error;
  final ListingDraft? draft;

  Future<void> _view(BuildContext context, int index) => showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(14),
      child: Stack(
        alignment: Alignment.center,
        children: [
          InteractiveViewer(child: _image(index, BoxFit.contain)),
          Positioned(top: 6, right: 6, child: _removeButton('Close', () => Navigator.pop(ctx))),
        ],
      ),
    ),
  );

  Widget _image(int i, BoxFit fit) {
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        const Center(child: Icon(Icons.broken_image_outlined, color: _muted, size: 30));
    return i < urls.length
        ? Image.network(urls[i], fit: fit, errorBuilder: fallback)
        : Image.file(files[i - urls.length], fit: fit, errorBuilder: fallback);
  }

  Widget _removeButton(String label, VoidCallback? onTap) => Material(
    shape: const CircleBorder(),
    color: const Color(0xce0c1e44),
    child: IconButton(
      tooltip: label,
      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 19),
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 36, height: 36),
      enableFeedback: false,
      onPressed: LoopTouch.bind(Cue.danger, onTap),
    ),
  );

  Widget _source(IconData icon, String label, VoidCallback action, {bool light = false}) {
    return Expanded(
      child: Material(
        color: light ? Colors.white : const Color(0xffeaf2ff),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          enableFeedback: false,
          onTap: LoopTouch.bind(Cue.select, busy ? null : action),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 20, color: _blue),
                    const SizedBox(width: 7),
                    Text(
                      label,
                      style: _type(14, weight: FontWeight.w700, color: _blue),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sources({bool hero = false}) => Row(
    children: [
      _source(Icons.photo_camera_outlined, 'Camera', camera, light: hero),
      const SizedBox(width: 10),
      _source(Icons.photo_library_outlined, 'Gallery', gallery, light: hero),
    ],
  );

  Widget _thumbnail(BuildContext context, int index) => SizedBox.square(
    dimension: 62,
    child: Container(
      decoration: BoxDecoration(
        color: const Color(0xffdceaff),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [BoxShadow(color: Color(0x226194d5), blurRadius: 5, offset: Offset(0, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            label: 'Open photo ${index + 1}',
            button: true,
            child: GestureDetector(
              onTap: LoopTouch.bind(Cue.tap, busy ? null : () => _view(context, index)),
              child: _image(index, BoxFit.cover),
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: _removeButton('Remove photo ${index + 1}', busy ? null : () => remove(index)),
          ),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context, int count) => LayoutBuilder(
    builder: (context, constraints) {
      // Keep enough room for wrapping text on narrower devices.
      final cloudWidth = constraints.maxWidth < 280 ? 96.0 : 150.0;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  generating
                      ? 'Drafting details'
                      : count == 0
                      ? 'Add item photos'
                      : count == 2
                      ? 'Photos ready'
                      : 'Photo added',
                  style: _type(
                    20,
                    weight: FontWeight.w700,
                  ).copyWith(height: 1.12, letterSpacing: -.4),
                ),
                const SizedBox(height: 5),
                if (count == 0)
                  Text(
                    'Add up to 2 photos to draft details with AI.',
                    style: _type(13, color: _muted).copyWith(height: 1.3),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (int i = 0; i < count; i++) _thumbnail(context, i)],
                  ),
                const SizedBox(height: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: count == 2 ? const Color(0xffe0f8ef) : const Color(0xffedf5ff),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white),
                  ),
                  child: Text(
                    '$count/2 photos',
                    style: _type(12, weight: FontWeight.w700, color: count == 2 ? _green : _blue),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            width: cloudWidth,
            // Match the actual painter's aspect ratio: no blank flight area.
            height: cloudWidth * .83,
            child: _SmartPhotoCloud(
              photos: [
                for (final url in urls) NetworkImage(url),
                for (final file in files) FileImage(file),
              ],
              generating: generating,
              deferFlight: busy && !generating,
            ),
          ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final count = files.length + urls.length;
    final item = draft;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xfff8fcff), Color(0xffe3efff), Color(0xffd3e6ff)],
          stops: [0, .5, 1],
        ),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: const [
          BoxShadow(color: Color(0x28658ed0), blurRadius: 15, offset: Offset(0, 6)),
          BoxShadow(color: Color(0xaaffffff), blurRadius: 4, offset: Offset(0, -2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _header(context, count),
          if (count < 2) ...[const SizedBox(height: 12), _sources(hero: true)],
          if (files.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (generating) ...[
              const LinearProgressIndicator(color: _blue, backgroundColor: Color(0xffd9e7ff)),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Drafting item details…',
                      style: _type(14, color: _blue, weight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                    ).copyWith(enableFeedback: false),
                    onPressed: LoopTouch.bind(Cue.tap, cancel),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ] else ...[
              _Primary(
                label: item != null
                    ? 'Generate again'
                    : error != null
                    ? 'Try AI again'
                    : 'Generate details',
                icon: Icons.auto_awesome_rounded,
                onTap: busy ? null : generate,
              ),
              const SizedBox(height: 8),
              Text(
                files.length == count
                    ? 'Generating a draft sends copies of these photos to Groq through LostLoop. Crop out faces, names, IDs and codes first.'
                    : 'Only new photos go to Groq through LostLoop when you generate a draft. Crop out faces, names, IDs and codes first.',
                style: _type(12, color: _muted).copyWith(height: 1.35),
              ),
            ],
            if (error != null) ...[
              const SizedBox(height: 8),
              Text(error!, style: _type(13, color: _red).copyWith(height: 1.3)),
            ],
            if (item != null && !generating) ...[
              const SizedBox(height: 12),
              Row(
                key: draftKey,
                children: [
                  const Icon(Icons.check_circle_rounded, color: _green, size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('AI draft added', style: _type(14, weight: FontWeight.w700)),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: _blue,
                    ).copyWith(enableFeedback: false),
                    onPressed: LoopTouch.bind(Cue.tap, busy ? null : undo),
                    child: const Text('Undo'),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final f in {
                    item.itemType,
                    if (item.color.isNotEmpty) item.color,
                    ...item.features,
                  })
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xffe5efff),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                        child: Text(
                          f,
                          style: _type(12, color: const Color(0xff183c92), weight: FontWeight.w600),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

/// Local-only photo animation: the actual image rises into the cloud,
/// disappears, and only then does the liquid rise to the next level.
class _SmartPhotoCloud extends StatefulWidget {
  const _SmartPhotoCloud({
    required this.photos,
    required this.generating,
    required this.deferFlight,
  });
  final List<ImageProvider> photos;
  final bool generating, deferFlight;

  @override
  State<_SmartPhotoCloud> createState() => _SmartPhotoCloudState();
}

class _SmartPhotoCloudState extends State<_SmartPhotoCloud> with TickerProviderStateMixin {
  late final AnimationController _motion;
  late final AnimationController _wave;
  final _pending = <({ImageProvider image, double level})>[];
  ImageProvider? _incoming;
  late double _from, _to;
  bool _reduceMotion = false;

  double get _target => (widget.photos.length / 2).clamp(0.0, 1.0).toDouble();

  // Keep the liquid unchanged throughout the flight, then animate it.
  double get _level {
    final start = _incoming == null ? 0.0 : .60;
    final t = ((_motion.value - start) / (1 - start)).clamp(0.0, 1.0).toDouble();
    return _from + (_to - _from) * Curves.easeInOutCubic.transform(t);
  }

  @override
  void initState() {
    super.initState();
    _from = _to = _target;
    _motion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
      value: 1,
    )..addStatusListener(_onMotionStatus);
    _wave = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.of(context).disableAnimations;
    if (_reduceMotion) {
      _settleImmediately();
    } else {
      _playNext();
    }
    _syncWave();
  }

  @override
  void didUpdateWidget(covariant _SmartPhotoCloud oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.photos.length;
    final after = widget.photos.length;
    if (_reduceMotion) {
      _settleImmediately();
    } else if (after < before) {
      final current = _level;
      _motion.stop();
      _pending.clear();
      _incoming = null;
      _from = current;
      _to = _target;
      _motion.duration = const Duration(milliseconds: 650);
      _motion.forward(from: 0);
    } else if (after > before) {
      for (int i = before; i < after; i++) {
        _pending.add((image: widget.photos[i], level: (i + 1) / 2));
        // Warm the image cache so the actual thumbnail is ready for flight.
        precacheImage(widget.photos[i], context, onError: (_, __) {});
      }
    }
    // Wait until the picker/cropper returns before showing either flight.
    _playNext();
    _syncWave();
  }

  void _settleImmediately() {
    _motion.stop();
    _pending.clear();
    _incoming = null;
    _from = _to = _target;
    _motion.value = 1;
  }

  void _playNext() {
    if (_reduceMotion || widget.deferFlight || _motion.isAnimating || _pending.isEmpty) return;
    final current = _level;
    final next = _pending.removeAt(0);
    _incoming = next.image;
    _from = current;
    _to = next.level;
    // 1800 ms for the photo to enter; 1200 ms for the liquid to rise.
    _motion.duration = const Duration(milliseconds: 3000);
    _motion.forward(from: 0);
  }

  void _onMotionStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;
    _incoming = null;
    _from = _to;
    _playNext();
    _syncWave();
  }

  void _syncWave() {
    final active =
        !_reduceMotion && (widget.photos.length == 1 || widget.generating || _motion.isAnimating);
    if (active && !_wave.isAnimating) {
      _wave.repeat(reverse: true);
    } else if (!active && _wave.isAnimating) {
      _wave.stop();
      _wave.value = 0;
    }
  }

  @override
  void dispose() {
    _motion.removeStatusListener(_onMotionStatus);
    _motion.dispose();
    _wave.dispose();
    super.dispose();
  }

  Widget _flyingPhoto(BoxConstraints constraints) {
    final t = _motion.value;
    final progress = ((t - .07) / .53).clamp(0.0, 1.0).toDouble();
    final travel = Curves.easeInOutCubic.transform(progress);
    final fade = ((progress - .68) / .32).clamp(0.0, 1.0).toDouble();
    final opacity = 1 - fade;
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    final side = w * (.40 - .29 * travel);
    final centerX = w * (.25 + .25 * travel);
    final centerY = h - w * .23 + (w * .48 - (h - w * .23)) * travel;
    return Positioned(
      left: centerX - side / 2,
      top: centerY - side / 2,
      width: side,
      height: side,
      child: IgnorePointer(
        child: Opacity(
          opacity: opacity,
          child: Transform.rotate(
            angle: -.16 * (1 - travel),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x665499e1), blurRadius: 8, offset: Offset(0, 4)),
                ],
              ),
              clipBehavior: Clip.antiAlias,
              child: Image(
                image: _incoming!,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) =>
                    const Center(child: Icon(Icons.photo_outlined, color: _blue, size: 20)),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, constraints) => AnimatedBuilder(
        animation: Listenable.merge([_motion, _wave]),
        builder: (context, child) => Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              width: constraints.maxWidth,
              height: constraints.maxWidth * .83,
              child: CustomPaint(
                painter: _PhotoCloudPainter(
                  fill: _level,
                  phase: Curves.easeInOutSine.transform(_wave.value),
                  generating: widget.generating,
                ),
              ),
            ),
            if (_incoming != null && _motion.value < .60) _flyingPhoto(constraints),
          ],
        ),
      ),
    ),
  );
}

/// Glossy layered cloud, clipped liquid and checkmark; vector at any density.
class _PhotoCloudPainter extends CustomPainter {
  const _PhotoCloudPainter({required this.fill, required this.phase, required this.generating});
  final double fill;
  final double phase;
  final bool generating;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.scale(size.width / 160, size.height / 132);

    const bounds = Rect.fromLTRB(10, 13, 150, 113);
    final cloud = Path()
      ..moveTo(42, 110)
      ..cubicTo(20, 110, 8, 96, 10, 77)
      ..cubicTo(11, 60, 24, 49, 39, 49)
      ..cubicTo(41, 27, 57, 13, 79, 13)
      ..cubicTo(100, 13, 117, 27, 120, 47)
      ..cubicTo(138, 48, 151, 62, 150, 80)
      ..cubicTo(150, 99, 137, 110, 117, 110)
      ..close();

    final greenMix = ((fill - .80) / .20).clamp(0.0, 1.0).toDouble();
    final deep = Color.lerp(const Color(0xff0645e9), const Color(0xff23d69b), greenMix)!;
    final bright = Color.lerp(const Color(0xff38bfff), const Color(0xff91ffcf), greenMix)!;
    final edge = Color.lerp(const Color(0xff70a9f5), const Color(0xff70edbd), greenMix)!;

    // Soft contact shadow and optional glow while awaiting the draft.
    canvas.drawOval(
      const Rect.fromLTWH(24, 109, 112, 10),
      Paint()
        ..color = deep.withValues(alpha: .20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    if (generating) {
      canvas.drawPath(
        cloud,
        Paint()
          ..color = bright.withValues(alpha: .16 + phase * .23)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    canvas.drawShadow(cloud, const Color(0xff3679c9), 5, false);
    canvas.drawPath(
      cloud,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, Color(0xfff2faff), Color(0xffa6d1ff)],
          stops: [0, .44, 1],
        ).createShader(bounds),
    );

    // Fill rises from the base. It reflects selected photo count, not network bytes.
    canvas.save();
    canvas.clipPath(cloud);
    if (fill > .001) {
      final level = 115 - 108 * fill;
      final amplitude = 8.0 * (1 - (2 * fill - 1).abs());
      final offset = (phase * 2 - 1) * amplitude;
      final liquid = Path()
        ..moveTo(0, level + offset)
        ..cubicTo(30, level - amplitude, 48, level + amplitude, 78, level - offset)
        ..cubicTo(108, level - amplitude, 131, level + amplitude, 160, level + offset)
        ..lineTo(160, 132)
        ..lineTo(0, 132)
        ..close();
      canvas.drawPath(
        liquid,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              bright,
              deep,
              Color.lerp(const Color(0xff124be5), const Color(0xff18c990), greenMix)!,
            ],
            stops: const [0, .55, 1],
          ).createShader(Rect.fromLTRB(0, level - 12, 160, 125)),
      );
      if (fill < .98) {
        final surface = Path()
          ..moveTo(0, level + offset)
          ..cubicTo(30, level - amplitude, 48, level + amplitude, 78, level - offset)
          ..cubicTo(108, level - amplitude, 131, level + amplitude, 160, level + offset);
        canvas.drawPath(
          surface,
          Paint()
            ..color = Colors.white.withValues(alpha: .93)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8,
        );
      }
    }
    // Glass specular highlights, clipped to the same silhouette.
    canvas.drawPath(
      cloud,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: .8),
            Colors.white.withValues(alpha: .04),
            edge.withValues(alpha: .45),
          ],
          stops: const [0, .55, 1],
        ).createShader(bounds),
    );
    canvas.drawOval(
      const Rect.fromLTWH(43, 22, 44, 16),
      Paint()
        ..color = Colors.white.withValues(alpha: .55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    canvas.restore();

    canvas.drawPath(
      cloud,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, edge, Colors.white],
        ).createShader(bounds),
    );

    final check = fill >= .97;
    final glyph = check
        ? (Path()
            ..moveTo(58, 65)
            ..lineTo(73, 80)
            ..lineTo(102, 52))
        : (Path()
            ..moveTo(80, 86)
            ..lineTo(80, 47)
            ..moveTo(64, 62)
            ..lineTo(80, 46)
            ..lineTo(96, 62));
    final glyphColor = check ? Colors.white : const Color(0xff1758ed);
    canvas.drawPath(
      glyph,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = check ? const Color(0x5520ad82) : const Color(0xccffffff),
    );
    canvas.drawPath(
      glyph,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = glyphColor,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PhotoCloudPainter oldDelegate) =>
      oldDelegate.fill != fill ||
      oldDelegate.phase != phase ||
      oldDelegate.generating != generating;
}
