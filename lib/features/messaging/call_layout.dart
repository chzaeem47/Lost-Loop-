import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

/// Shared by voice and video calls. The call screen owns the WebRTC session.
class LoopCallLayout extends StatefulWidget {
  final String name, status, photo;
  final bool incoming, video, camera, speaker, muted;
  final Widget? remoteView, selfView;
  final VoidCallback onEnd, onAccept, onMessage, onRemind;
  final VoidCallback? onMute, onSpeaker, onCamera, onFlip;

  const LoopCallLayout({
    super.key,
    required this.name,
    required this.status,
    required this.photo,
    required this.incoming,
    required this.video,
    required this.camera,
    required this.speaker,
    required this.muted,
    required this.onEnd,
    required this.onAccept,
    required this.onMessage,
    required this.onRemind,
    this.remoteView,
    this.selfView,
    this.onMute,
    this.onSpeaker,
    this.onCamera,
    this.onFlip,
  });

  @override
  State<LoopCallLayout> createState() => _LoopCallLayoutState();
}

class _LoopCallLayoutState extends State<LoopCallLayout> {
  bool more = false;
  static const _blue = Color(0xff174df9);
  static const _red = Color(0xffee1746);

  Widget _name(bool compact) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          widget.name,
          maxLines: 1,
          style: TextStyle(
            fontSize: compact ? 21 : 25,
            letterSpacing: -.45,
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      SizedBox(height: compact ? 3 : 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          widget.status,
          maxLines: 1,
          style: TextStyle(
            fontSize: compact ? 14 : 17,
            color: const Color(0xffc3cfe8),
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    ],
  );

  Widget _portrait() => LayoutBuilder(
    builder: (context, b) {
      final side = math.min(
        220.0,
        math.min(b.maxWidth * .56, b.maxHeight * .83),
      );
      final fallback = ColoredBox(
        color: const Color(0xffe1ecff),
        child: Center(
          child: Icon(
            Icons.person_rounded,
            size: side * .64,
            color: const Color(0xff4c77dc),
          ),
        ),
      );
      final pip = math.min(96.0, math.min(b.maxWidth * .26, b.maxHeight * .47));
      return Stack(
        fit: StackFit.expand,
        children: [
          if (widget.remoteView == null && side > 10)
            Center(
              child: Container(
                width: side,
                height: side,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x451b61ff),
                      blurRadius: 46,
                      spreadRadius: 6,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: widget.photo.isEmpty
                      ? fallback
                      : Image.network(
                          widget.photo,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => fallback,
                          frameBuilder: (_, child, frame, sync) =>
                              sync || frame != null ? child : fallback,
                        ),
                ),
              ),
            ),
          if (widget.selfView != null && pip > 24)
            Positioned(
              right: 0,
              bottom: 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: pip,
                  height: pip * 1.34,
                  child: widget.selfView,
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _button(
    double d,
    String title,
    IconData icon,
    VoidCallback? action, {
    Color? fill,
    bool selected = false,
    String? hint,
  }) {
    final color = action == null ? const Color(0xff7684a2) : Colors.white;
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            button: true,
            enabled: action != null,
            onTap: action,
            label: hint ?? title,
            child: ExcludeSemantics(
              child: Material(
                color: fill ?? (selected ? _blue : const Color(0xff071431)),
                shape: CircleBorder(
                  side: BorderSide(
                    width: 1,
                    color: Colors.white.withValues(
                      alpha: selected || fill != null ? 0.20 : .07,
                    ),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: action,
                  child: SizedBox.square(
                    dimension: d,
                    child: Icon(icon, color: color, size: d * .41),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: d * .15),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                title,
                maxLines: 1,
                style: TextStyle(
                  fontSize: (d * .20).clamp(12.0, 15.0),
                  color: action == null
                      ? const Color(0xffc2cde3)
                      : Colors.white,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tray(double w, double h) {
    final compact = h < 580;
    final d = math.min(
      74.0,
      math.min(w * .215, (h * (compact ? 0.126 : .094)).clamp(46.0, 76.0)),
    );
    final row1 = <Widget>[], row2 = <Widget>[];
    if (widget.incoming) {
      row1.addAll([
        _button(
          d * .84,
          'Message',
          Icons.chat_bubble_rounded,
          widget.onMessage,
        ),
        _button(d * .84, 'Remind Me', Icons.alarm_rounded, widget.onRemind),
      ]);
      row2.addAll([
        _button(d, 'Decline', Icons.call_end_rounded, widget.onEnd, fill: _red),
        _button(
          d,
          'Accept',
          widget.video ? Icons.videocam_rounded : Icons.call_rounded,
          widget.onAccept,
          fill: _blue,
        ),
      ]);
    } else {
      if (more) {
        row1.addAll([
          _button(d, 'End & chat', Icons.chat_bubble_rounded, widget.onMessage),
          _button(d, 'End & remind', Icons.alarm_rounded, widget.onRemind),
          _button(d, 'Flip camera', Icons.cameraswitch_rounded, widget.onFlip),
        ]);
      } else {
        row1.addAll([
          _button(
            d,
            'Video',
            widget.camera ? Icons.videocam_rounded : Icons.videocam_off_rounded,
            widget.onCamera,
            selected: widget.video && widget.camera && widget.onCamera != null,
            hint: widget.video
                ? (widget.camera ? 'Turn camera off' : 'Turn camera on')
                : 'Video unavailable on a voice call',
          ),
          _button(
            d,
            'Speaker',
            Icons.volume_up_rounded,
            widget.onSpeaker,
            selected: widget.speaker && widget.onSpeaker != null,
            hint: widget.speaker ? 'Turn speaker off' : 'Turn speaker on',
          ),
          _button(
            d,
            widget.muted ? 'Unmute' : 'Mute',
            widget.muted ? Icons.mic_rounded : Icons.mic_off_rounded,
            widget.onMute,
            selected: widget.muted,
          ),
        ]);
      }
      row2.addAll([
        _button(
          d,
          more ? 'Back' : 'More',
          more ? Icons.arrow_back_rounded : Icons.more_horiz_rounded,
          () => setState(() => more = !more),
        ),
        _button(
          d,
          'Share',
          Icons.screen_share_outlined,
          null,
          hint: 'Screen sharing unavailable',
        ),
        _button(d, 'End', Icons.call_end_rounded, widget.onEnd, fill: _red),
      ]);
    }
    final radius = BorderRadius.circular(compact ? 24 : 32);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: 8,
            vertical: compact ? 10 : 20,
          ),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(color: const Color(0x30dce9ff)),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xdd344974), Color(0xd522345c)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: row1),
              SizedBox(height: compact ? 11 : 24),
              Row(children: row2),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff060f24),
    body: Stack(
      fit: StackFit.expand,
      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(.05, -.25),
              radius: 1.04,
              colors: [Color(0xff122e68), Color(0xff081937), Color(0xff050d20)],
            ),
          ),
        ),
        if (widget.remoteView == null)
          const RepaintBoundary(child: CustomPaint(painter: _LoopPattern())),
        if (widget.remoteView != null) ...[
          widget.remoteView!,
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xd5041128),
                    Color(0x00041128),
                    Color(0x00041128),
                    Color(0x8a041128),
                  ],
                  stops: [0, .24, .58, 1],
                ),
              ),
            ),
          ),
        ],
        SafeArea(
          child: LayoutBuilder(
            builder: (context, b) {
              final split = b.maxWidth > b.maxHeight * 1.16;
              final short = b.maxHeight < 580;
              final gap = short ? 8.0 : 18.0;
              final available = b.maxHeight - gap * 2;
              final width = math.min(440.0, b.maxWidth - gap * 2);
              Widget controls(double maxWidth) => FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox(
                  width: maxWidth,
                  child: _tray(maxWidth, available),
                ),
              );
              final identity = Column(
                children: [
                  SizedBox(height: short ? 0 : 12),
                  _name(short),
                  Expanded(child: _portrait()),
                ],
              );
              return Padding(
                padding: EdgeInsets.all(gap),
                child: split
                    ? Row(
                        children: [
                          Expanded(child: identity),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Center(
                              child: controls(
                                math.min(width, b.maxWidth * .48),
                              ),
                            ),
                          ),
                        ],
                      )
                    : Center(
                        child: SizedBox(
                          width: width,
                          child: Column(
                            children: [
                              Expanded(child: identity),
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxHeight: available * (short ? 0.56 : .45),
                                ),
                                child: controls(width),
                              ),
                            ],
                          ),
                        ),
                      ),
              );
            },
          ),
        ),
      ],
    ),
  );
}

// Subtle lost-and-found line art, painted once behind the avatar.
class _LoopPattern extends CustomPainter {
  const _LoopPattern();
  static const symbols = [
    Icons.key_outlined,
    Icons.location_on_outlined,
    Icons.search_rounded,
    Icons.all_inclusive,
    Icons.backpack_outlined,
    Icons.chat_bubble_outline_rounded,
    Icons.watch_outlined,
    Icons.smartphone_rounded,
    Icons.favorite_border_rounded,
    Icons.headphones_outlined,
    Icons.local_offer_outlined,
    Icons.wallet_outlined,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final dot = Paint()..color = const Color(0x17a8c8ff);
    final glyphs = <IconData, TextPainter>{};
    for (int row = 0; row * 55 < size.height + 55; row++) {
      for (int col = -1; col * 61 < size.width + 61; col++) {
        final index = (row * 7 + col * 5 + 12) % symbols.length;
        final icon = symbols[index];
        final glyph = glyphs.putIfAbsent(
          icon,
          () => TextPainter(
            textDirection: TextDirection.ltr,
            text: TextSpan(
              text: String.fromCharCode(icon.codePoint),
              style: TextStyle(
                fontFamily: icon.fontFamily,
                package: icon.fontPackage,
                fontSize: index % 3 == 0 ? 28 : 23,
                color: const Color(0x1193bbff),
              ),
            ),
          )..layout(),
        );
        canvas.save();
        canvas.translate(col * 61.0 + (row.isEven ? 6 : 35), row * 55.0);
        canvas.drawCircle(const Offset(24, 21), 1.55, dot);
        canvas.rotate((index % 5 - 2) * .32);
        glyph.paint(canvas, Offset(-glyph.width / 2, -glyph.height / 2));
        canvas.restore();
      }
    }
    for (final glyph in glyphs.values) {
      glyph.dispose();
    }
  }

  @override
  bool shouldRepaint(_LoopPattern oldDelegate) => false;
}
