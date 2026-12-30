import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import 'return_levels.dart';

const _blue = Color(0xFF143DF4);
const _ink = Color(0xFF10143D);

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  TextStyle _title(double size) => GoogleFonts.nunito(fontSize: size,
      fontStyle: FontStyle.italic, fontWeight: FontWeight.w800, color: _ink);

  @override
  Widget build(BuildContext context) {
    final hero = returnLevels.length - 1;
    final height = MediaQuery.sizeOf(context).height;
    final diameter = (height * .205).clamp(124.0, 178.0).toDouble();
    final size = (height * .112).clamp(78.0, 98.0).toDouble();
    return Scaffold(
      backgroundColor: AppbarWidget.background,
      appBar: AppBar(
        title: Text('Achievements', style: _title(22)),
        centerTitle: true, backgroundColor: Colors.transparent,
        foregroundColor: _ink, scrolledUnderElevation: 0,
      ),
      body: SafeArea(child: Align(alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 510),
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: [
              Center(child: Container(
                width: diameter, height: diameter,
                decoration: const BoxDecoration(shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x52FFBC32),
                    blurRadius: 33, spreadRadius: -9, offset: Offset(0, 9))]),
                child: Image.asset(badgePath(hero), fit: BoxFit.contain),
              )),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(child: Text(returnLevels[hero].name,
                    textAlign: TextAlign.center, style: _title(26))),
                const SizedBox(width: 8),
                const Icon(Icons.lock_open_rounded, semanticLabel: 'Unlocked',
                    color: _blue, size: 21),
              ]),
              const SizedBox(height: 28),
              for (var i = 0; i < hero; i++)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(32),
                    gradient: const LinearGradient(begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Colors.white, Color(0xD9F3F8FF), Color(0x99D2E3FA)]),
                    border: Border.all(color: Colors.white, width: 1.4),
                    boxShadow: const [BoxShadow(color: Color(0x3082A9E8),
                      blurRadius: 14, offset: Offset(0, 6))]),
                  child: Row(children: [
                    Container(width: size, height: size, padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Colors.white),
                      child: Image.asset(badgePath(i), fit: BoxFit.contain)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(returnLevels[i].name, style: _title(19))),
                    const SizedBox(width: 6),
                    const Icon(Icons.lock_open_rounded, semanticLabel: 'Unlocked',
                        color: _blue, size: 23),
                  ]),
                ),
            ],
          ),
        ),
      )),
    );
  }
}
