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
          Positioned(
            top: 6,
            right: 6,
            child: _removeButton('Close', () => Navigator.pop(ctx)),
          ),
        ],
      ),
    ),
  );

  Widget _image(int i, BoxFit fit) {
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        const Center(
          child: Icon(Icons.broken_image_outlined, color: _muted, size: 30),
        );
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
      onPressed: onTap,
    ),
  );

  Widget _source(
      IconData icon,
      String label,
      VoidCallback action, {
        bool light = false,
      }) {
    return Expanded(
      child: Material(
        color: light ? Colors.white : const Color(0xffeaf2ff),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Colors.white),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: busy ? null : action,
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

  Widget _hero(BuildContext contextForArt) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(26),
      gradient: const LinearGradient(
        begin: Alignment.bottomLeft,
        end: Alignment.topRight,
        colors: [Color(0xff0e37df), Color(0xff1756f7), Color(0xff4c9eff)],
        stops: [0, .55, 1],
      ),
      border: Border.all(color: const Color(0xcceaf5ff), width: 1.3),
      boxShadow: const [
        BoxShadow(
          color: Color(0x35143df4),
          blurRadius: 16,
          offset: Offset(0, 7),
        ),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 15),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: Color(0xffffe88c),
                          size: 17,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'LostLoop AI',
                            style: _type(
                              13,
                              color: Colors.white,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Start with a photo',
                      style: _type(
                        21,
                        color: Colors.white,
                        weight: FontWeight.w700,
                      ).copyWith(height: 1.13, letterSpacing: -.45),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Add up to two photos, then let AI draft the details.',
                      style: _type(
                        13,
                        color: const Color(0xffedf6ff),
                      ).copyWith(height: 1.32),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 5),
              SizedBox.square(
                dimension: MediaQuery.sizeOf(contextForArt).width < 360
                    ? 80
                    : 105,
                child: const CustomPaint(painter: _CameraArt()),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _sources(hero: true),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final count = files.length + urls.length;
    if (count == 0) return _hero(context);
    final item = draft;
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Item photos',
                  style: _type(17, weight: FontWeight.w700),
                ),
              ),
              Text(
                '$count / 2',
                style: _type(13, color: _muted, weight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 132,
            child: Row(
              children: [
                for (int i = 0; i < count; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(17),
                      child: ColoredBox(
                        color: const Color(0xffe1edff),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Semantics(
                              label: 'Open photo ${i + 1}',
                              button: true,
                              child: GestureDetector(
                                onTap: busy ? null : () => _view(context, i),
                                child: _image(i, BoxFit.cover),
                              ),
                            ),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: _removeButton(
                                'Remove photo ${i + 1}',
                                busy ? null : () => remove(i),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (count < 2) ...[const SizedBox(height: 10), _sources()],
          if (files.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (generating) ...[
              const LinearProgressIndicator(
                color: _blue,
                backgroundColor: Color(0xffd9e7ff),
              ),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Drafting item details…',
                      style: _type(14, color: _blue, weight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: _blue),
                    onPressed: cancel,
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
                  const Icon(
                    Icons.check_circle_rounded,
                    color: _green,
                    size: 18,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'AI draft added',
                      style: _type(14, weight: FontWeight.w700),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(foregroundColor: _blue),
                    onPressed: busy ? null : undo,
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        child: Text(
                          f,
                          style: _type(
                            12,
                            color: const Color(0xff183c92),
                            weight: FontWeight.w600,
                          ),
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

/// A small, resolution-independent camera illustration in LostLoop blue.
class _CameraArt extends CustomPainter {
  const _CameraArt();
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 110, size.height / 110);
    void dot(double x, double y, double r, Color color) =>
        c.drawCircle(Offset(x, y), r, Paint()..color = color);
    void rounded(Rect r, double radius, List<Color> colors) {
      c.drawRRect(
        RRect.fromRectAndRadius(r, Radius.circular(radius)),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(r),
      );
    }

    void lens(double r, List<Color> colors) {
      const center = Offset(54, 60);
      c.drawCircle(
        center,
        r,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors,
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    void star(double x, double y, double r, Color color) {
      c.drawPath(
        Path()
          ..moveTo(x, y - r)
          ..quadraticBezierTo(x + r * .12, y - r * .12, x + r, y)
          ..quadraticBezierTo(x + r * .12, y + r * .12, x, y + r)
          ..quadraticBezierTo(x - r * .12, y + r * .12, x - r, y)
          ..quadraticBezierTo(x - r * .12, y - r * .12, x, y - r)
          ..close(),
        Paint()..color = color,
      );
    }

    for (final r in [42.0, 49.0]) {
      c.drawCircle(
        const Offset(55, 56),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0x38ffffff),
      );
    }
    c.save();
    c.translate(55, 56);
    c.rotate(-.14);
    c.translate(-55, -56);
    final shade = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(14, 35, 82, 55),
          const Radius.circular(15),
        ),
      );
    c.drawShadow(shade, const Color(0xff061a88), 8, true);
    rounded(const Rect.fromLTWH(33, 22, 40, 22), 8, [
      Colors.white,
      const Color(0xffb8d6ff),
    ]);
    rounded(const Rect.fromLTWH(14, 35, 82, 56), 14, [
      const Color(0xffacd4ff),
      const Color(0xff6a98f1),
    ]);
    rounded(const Rect.fromLTWH(13, 31, 82, 55), 14, [
      Colors.white,
      const Color(0xffd1e5ff),
    ]);
    rounded(const Rect.fromLTWH(43, 26, 20, 4), 2, [
      const Color(0xff5c95fb),
      _blue,
    ]);
    dot(82, 43, 4, const Color(0xffffb844));
    dot(81, 42, 2, const Color(0xffffed95));
    lens(24, [const Color(0xff7eacff), Colors.white]);
    lens(21, [const Color(0xff60a8ff), _blue]);
    lens(16, [const Color(0xff050e44), const Color(0xff1549c4)]);
    lens(12, [const Color(0xff2378dc), const Color(0xff091448)]);
    dot(49, 54, 4, const Color(0xccfcffff));
    dot(60, 65, 2, const Color(0x9983ddff));
    c.restore();
    star(86, 15, 11, const Color(0xffffe077));
    star(98, 26, 5, Colors.white);
    star(12, 74, 7, Colors.white);
    dot(21, 22, 2.7, const Color(0xffdeefff));
    c.restore();
  }

  @override
  bool shouldRepaint(_CameraArt oldDelegate) => false;
}
