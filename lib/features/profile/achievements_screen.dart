import "dart:ui" as ui;
import "package:google_fonts/google_fonts.dart";
import "package:semes_project/shared/widgets/custom_app_bar.dart";
import 'package:flutter/material.dart';

const _ink = Color(0xFF070F47);
const _blue = Color(0xFF143DF4);
const _sheet = 'assets/images/achievement_badges.webp';

// Static design preview. Rectangles use the original 1254 px sheet coordinates.
const _levels = [
  (name: 'Rising Hero', goal: 3, crop: Rect.fromLTRB(44, 28, 582, 550)),
  (name: 'Campus Guardian', goal: 7, crop: Rect.fromLTRB(721, 32, 1158, 573)),
  (name: 'Campus Hero', goal: 15, crop: Rect.fromLTRB(80, 619, 546, 1232)),
  (name: 'Campus Legend', goal: 30, crop: Rect.fromLTRB(632, 610, 1248, 1220)),
];
const _current = 3;
const _returned = 18;

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppbarWidget.background,
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 490),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: IconButton.filledTonal(
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0x66FFFFFF),
                        foregroundColor: _ink,
                        side: const BorderSide(color: Colors.white70),
                      ),
                      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      ImageFiltered(
                        imageFilter: ui.ImageFilter.blur(sigmaX: 19, sigmaY: 19),
                        child: const ColorFiltered(
                          colorFilter: ColorFilter.mode(_glowColor, BlendMode.srcIn),
                          child: _Badge(_current, 148),
                        ),
                      ),
                      const _Badge(_current, 142),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Your latest achievement',
                      textAlign: TextAlign.center, style: _font(17, FontWeight.w500)),
                  const SizedBox(height: 4),
                  Text(_levels[_current].name,
                      textAlign: TextAlign.center, style: _font(30, FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text('$_returned items returned',
                      textAlign: TextAlign.center, style: _font(16, FontWeight.w600, _blue)),
                  const SizedBox(height: 26),
                  for (int i = 0; i < _levels.length; i++) _Milestone(i),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

const _glowColor = Color(0xBFFFBA19);
const _currentFill = Color(0xFFBDD5FF);

TextStyle _font(double size, FontWeight weight, [Color color = _ink]) =>
    GoogleFonts.plusJakartaSans(fontSize: size, fontWeight: weight, color: color);

class _Milestone extends StatelessWidget {
  const _Milestone(this.index);
  final int index;

  @override
  Widget build(BuildContext context) {
    final level = _levels[index];
    final active = index == _current;
    final locked = index > _current;
    final status = locked ? 'Locked • Permanent' : active ? 'Current badge' : 'Unlocked';
    return LayoutBuilder(builder: (context, constraints) {
      final size = (constraints.maxWidth * .225).clamp(64.0, 88.0).toDouble();
      return Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned.fill(
            left: size / 2 - 1,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Column(children: [
                for (final visible in [index > 0, index < _levels.length - 1])
                  Expanded(child: Container(width: 2, color: visible ? _blue : Colors.transparent)),
              ]),
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: size / 2, top: 12, bottom: 12),
            child: Container(
              constraints: BoxConstraints(minHeight: size - 8),
              alignment: Alignment.centerLeft,
              padding: EdgeInsets.fromLTRB(size / 2 + 10, 11, 11, 11),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                border: Border.all(color: active ? _blue : Colors.white, width: 1.4),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: active
                      ? const [Color(0xFFD6E6FF), _currentFill]
                      : const [Color(0xCFFFFFFF), Color(0x62FFFFFF)],
                ),
                boxShadow: const [
                  BoxShadow(color: Color(0x121F58AC), blurRadius: 14, offset: Offset(0, 6)),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 5,
                    children: [
                      Text(level.name, style: _font(16, FontWeight.w700)),
                      Text('${level.goal} returns', style: _font(14, FontWeight.w600, _blue)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(children: [
                    Icon(locked ? Icons.lock_outline_rounded : Icons.done_rounded,
                        size: 18, color: _blue),
                    const SizedBox(width: 5),
                    Expanded(child: Text(status, style: _font(14, FontWeight.w400))),
                    const Icon(Icons.arrow_forward_ios_rounded, color: _ink, size: 15),
                  ]),
                ],
              ),
            ),
          ),
          Container(
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Colors.white, Color(0xFFDCEAFF), Color(0xFFF9FCFF)],
              ),
              boxShadow: const [
                BoxShadow(color: Color(0x221F58AC), blurRadius: 12, offset: Offset(0, 5)),
              ],
            ),
            child: _Badge(index, size * .75),
          ),
        ],
      );
    });
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.index, this.size);
  final int index;
  final double size;

  @override
  Widget build(BuildContext context) {
    final crop = _levels[index].crop;
    return SizedBox.square(
      dimension: size,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox.fromSize(
          size: crop.size,
          child: Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned(
                left: -crop.left, top: -crop.top,
                width: 1254, height: 1254,
                child: Image.asset(_sheet, excludeFromSemantics: true,
                    filterQuality: FilterQuality.medium),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
