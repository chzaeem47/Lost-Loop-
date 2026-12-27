import 'package:semes_project/shared/loop_touch.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared LostLoop dropdown. The parent owns the selected value.
/// The button and the popup have independent widths.
class CustomDropdown<T extends Object> extends StatelessWidget {
  final T? value;
  final List<T> items;
  final ValueChanged<T?>? onChanged;
  final String Function(T)? labelBuilder;
  final FormFieldValidator<T>? validator;
  final String hint;
  final IconData? icon;
  final double height;
  final double? radius;
  final double menuMaxHeight;
  final double? width;
  final double menuWidth;

  const CustomDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.labelBuilder,
    this.validator,
    this.hint = 'Select an option',
    this.icon = Icons.layers_outlined,
    this.height = 44,
    this.radius,
    this.menuMaxHeight = 320,
    this.width = 280,
    this.menuWidth = 250,
  }) : assert(height > 0),
       assert(width == null || width > 0),
       assert(menuWidth > 0),
       assert(menuMaxHeight > 0);

  static const Color _blue = Color(0xFF143DF4);
  static const Color _navy = Color(0xFF10143D);
  static const Color _muted = Color(0xFF52617D);

  String _label(T item) => labelBuilder?.call(item) ?? item.toString();

  TextStyle _style(Color color) =>
      GoogleFonts.ibmPlexSans(fontSize: 14, fontWeight: FontWeight.w600, color: color);

  Widget _labelText(String text, Color color) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, style: _style(color), maxLines: 1, softWrap: false),
  );

  @override
  Widget build(BuildContext context) {
    final options = items.toSet().toList(growable: false);
    final current = options.contains(value) ? value : null;
    final Widget content;
    if (validator == null) {
      content = _surface(options, current, onChanged);
    } else {
      // Keep external changes and resets in sync with form validation.
      content = FormField<T>(
        key: ValueKey<T?>(current),
        initialValue: current,
        enabled: onChanged != null && options.isNotEmpty,
        validator: validator,
        builder: (field) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _surface(
              options,
              current,
              onChanged == null
                  ? null
                  : (next) {
                      field.didChange(next);
                      onChanged?.call(next);
                    },
              error: field.hasError,
            ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(left: 13, top: 6),
                child: Text(
                  field.errorText!,
                  style: GoogleFonts.ibmPlexSans(fontSize: 12, color: const Color(0xFFB3261E)),
                ),
              ),
          ],
        ),
      );
    }
    return Align(
      alignment: Alignment.center,
      child: SizedBox(width: width ?? double.infinity, child: content),
    );
  }

  Future<void> _openMenu(
    BuildContext context,
    List<T> options,
    T? current,
    ValueChanged<T?> changed,
  ) async {
    final overlay = Navigator.of(context, rootNavigator: true).overlay?.context.findRenderObject();
    final anchor = context.findRenderObject();
    if (overlay is! RenderBox || anchor is! RenderBox || !overlay.hasSize || !anchor.hasSize)
      return;

    // Center the popup in the usable screen, NOT in the text area of the button.
    final screenWidth = overlay.size.width;
    final safe = MediaQuery.paddingOf(context);
    final leftLimit = safe.left + 12;
    final rightLimit = safe.right + 12;
    final availableWidth = screenWidth - leftLimit - rightLimit;
    if (availableWidth <= 0) return;
    final popupWidth = menuWidth.clamp(0.0, availableWidth).toDouble();
    final left = leftLimit + (availableWidth - popupWidth) / 2;
    final right = screenWidth - left - popupWidth;
    final y = anchor.localToGlobal(Offset(0, anchor.size.height), ancestor: overlay).dy + 5;
    final top = y.clamp(0.0, overlay.size.height).toDouble();

    final selected = await showMenu<T>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromLTRB(left, top, right, overlay.size.height - top),
      constraints: BoxConstraints(
        minWidth: popupWidth,
        maxWidth: popupWidth,
        maxHeight: menuMaxHeight,
      ),
      // A fixed horizontal position independent of the leading icon.
      color: const Color(0xFFEAF3FE),
      surfaceTintColor: Colors.transparent,
      shadowColor: const Color(0x8082A9E8),
      elevation: 6,
      menuPadding: const EdgeInsets.all(6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: Colors.white, width: 1.1),
      ),
      items: options.map((item) {
        final isSelected = item == current;
        return PopupMenuItem<T>(
          value: item,
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: isSelected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF4A8AFB), Color(0xFF235FFF), _blue, Color(0xFF2380F9)],
                      stops: [0, .3, .7, 1],
                    ),
                    border: Border.all(color: const Color(0xFF83C4FF)),
                  )
                : null,
            child: Row(
              children: [
                Expanded(child: _labelText(_label(item), isSelected ? Colors.white : _navy)),
                if (isSelected) ...[
                  const SizedBox(width: 8),
                  const Icon(Icons.check_rounded, color: Colors.white, size: 18),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
    if (!context.mounted || selected == null || selected == current) return;
    LoopTouch.play(Cue.select);
    changed(selected);
  }

  Widget _surface(List<T> options, T? current, ValueChanged<T?>? changed, {bool error = false}) {
    final enabled = changed != null && options.isNotEmpty;
    final color = enabled ? _navy : _muted;
    final corners = BorderRadius.circular(radius ?? height / 2);
    final label = current == null ? hint : _label(current);
    return Builder(
      builder: (buttonContext) => Container(
        height: height,
        decoration: BoxDecoration(
          borderRadius: corners,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF8FAFF), Color(0xFFEAF3FE), Color(0xFFDCE9FC)],
            stops: [0, .5, 1],
          ),
          border: Border.all(
            color: error ? const Color(0xFFB3261E) : const Color(0xEFFFFFFF),
            width: error ? 1.4 : 1.1,
          ),
          boxShadow: const [
            BoxShadow(color: Color(0x4082A9E8), blurRadius: 8, offset: Offset(0, 4)),
            BoxShadow(color: Color(0x90FFFFFF), blurRadius: 5, offset: Offset(-2, -2)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: corners,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            borderRadius: corners,
            enableFeedback: false,
            onTap: LoopTouch.bind(
              Cue.select,
              enabled ? () => _openMenu(buttonContext, options, current, changed) : null,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 21, color: color),
                    const SizedBox(width: 9),
                  ],
                  Expanded(child: _labelText(label, current == null ? _muted : color)),
                  const SizedBox(width: 8),
                  Icon(Icons.keyboard_arrow_down_rounded, color: color, size: 23),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
