import 'package:semes_project/shared/loop_touch.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shared visual language for user feedback in LostLoop.
enum FeedbackTone { success, error, info, warning }

class _FeedbackPalette {
  const _FeedbackPalette(this.accent, this.end, this.tint, this.icon);
  final Color accent, end, tint;
  final IconData icon;

  List<Color> get liquid => [Color.lerp(accent, Colors.white, .12)!, accent, end];

  static _FeedbackPalette of(FeedbackTone tone) => switch (tone) {
    FeedbackTone.success => const _FeedbackPalette(
      Color(0xFF008842),
      Color(0xFF006C50),
      Color(0xFFE5F9F0),
      Icons.check_rounded,
    ),
    FeedbackTone.error => const _FeedbackPalette(
      Color(0xFFD51832),
      Color(0xFFB70B27),
      Color(0xFFFFEDF0),
      Icons.priority_high_rounded,
    ),
    FeedbackTone.info => const _FeedbackPalette(
      Color(0xFF143DF4),
      Color(0xFF0731C9),
      Color(0xFFE5F0FF),
      Icons.info_outline_rounded,
    ),
    FeedbackTone.warning => const _FeedbackPalette(
      Color(0xFFAA5C04),
      Color(0xFF874603),
      Color(0xFFFFF3DE),
      Icons.warning_amber_rounded,
    ),
  };
}

/// Use from event handlers or after awaiting an operation (check mounted first).
/// Snackbars are non-blocking. Dialogs await the user's explicit choice.
abstract final class AppFeedback {
  static const _navy = Color(0xFF10143D);
  static const _muted = Color(0xFF52617D);

  static TextStyle _font(double size, Color color, FontWeight weight) =>
      GoogleFonts.ibmPlexSans(fontSize: size, color: color, fontWeight: weight, height: 1.3);

  static void success(BuildContext context, String message) =>
      show(context, message, tone: FeedbackTone.success);

  static void error(BuildContext context, String message) =>
      show(context, message, tone: FeedbackTone.error);

  static void info(BuildContext context, String message) =>
      show(context, message, tone: FeedbackTone.info);

  static void warning(BuildContext context, String message) =>
      show(context, message, tone: FeedbackTone.warning);

  // Weak keys: feedback state follows the lifetime of each messenger.
  static final _visible = Expando<_FeedbackEntry>();

  /// Call after build, from an event handler or a completed async operation.
  /// A new event replaces the previous one; identical visible notices are ignored.
  static void show(
    BuildContext context,
    String message, {
    FeedbackTone tone = FeedbackTone.info,
    Duration? duration,
    EdgeInsets margin = const EdgeInsets.fromLTRB(16, 0, 16, 14),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    if (!context.mounted) return;
    showOnMessenger(
      ScaffoldMessenger.maybeOf(context),
      message,
      tone: tone,
      duration: duration,
      margin: margin,
      actionLabel: actionLabel,
      onAction: onAction,
    );
  }

  /// For foreground FCM and operations whose original route may have closed.
  /// Pass an existing, mounted ScaffoldMessengerState with a registered Scaffold.
  static void showOnMessenger(
    ScaffoldMessengerState? messenger,
    String message, {
    FeedbackTone tone = FeedbackTone.info,
    Duration? duration,
    EdgeInsets margin = const EdgeInsets.fromLTRB(16, 0, 16, 14),
    String? actionLabel,
    VoidCallback? onAction,
  }) {
    assert((actionLabel == null) == (onAction == null));
    if (messenger == null || !messenger.mounted || message.trim().isEmpty) {
      return;
    }
    final hasAction = onAction != null && (actionLabel?.trim().isNotEmpty ?? false);
    final seconds =
        duration ?? Duration(seconds: hasAction ? 10 : (tone == FeedbackTone.error ? 5 : 3));
    final previous = _visible[messenger];
    // Do not suppress a new action: it may refer to a different match or item.
    if (!hasAction &&
        previous != null &&
        previous.message == message &&
        previous.tone == tone &&
        previous.duration == seconds &&
        previous.margin == margin &&
        !previous.hasAction) {
      return;
    }

    final palette = _FeedbackPalette.of(tone);
    final entry = _FeedbackEntry(message, tone, seconds, margin, hasAction);
    // Clear queued notices, and remove the old one before showing the new one.
    messenger.clearSnackBars();
    messenger.removeCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        margin: margin,
        padding: EdgeInsets.zero,
        backgroundColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.none,
        duration: seconds,
        content: _JellyPill(
          colors: palette.liquid,
          shadow: palette.accent.withValues(alpha: .25),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 5, 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(palette.icon, size: 24, color: Colors.white),
                    const SizedBox(width: 11),
                    Expanded(child: Text(message, style: _font(15, Colors.white, FontWeight.w700))),
                    IconButton(
                      tooltip: 'Dismiss',
                      enableFeedback: false,
                      onPressed: LoopTouch.bind(Cue.tap, messenger.hideCurrentSnackBar),
                      icon: const Icon(Icons.close_rounded, color: Colors.white, size: 19),
                    ),
                  ],
                ),
                if (hasAction)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(0, 0, 8, 6),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: palette.end,
                          minimumSize: const Size(64, 44),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          shape: const StadiumBorder(),
                        ).copyWith(enableFeedback: false),
                        onPressed: LoopTouch.bind(Cue.tap, () {
                          if (!messenger.mounted || !identical(_visible[messenger], entry)) return;
                          _visible[messenger] = null;
                          messenger.hideCurrentSnackBar();
                          onAction();
                        }),
                        child: Text(
                          actionLabel!,
                          textAlign: TextAlign.center,
                          style: _font(14, palette.end, FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    _visible[messenger] = entry;
    controller.closed.then((_) {
      if (identical(_visible[messenger], entry)) {
        _visible[messenger] = null;
      }
    });
  }

  /// Custom typed dialogs: the builder receives the dialog's own context.
  /// Return a GlossyFeedbackDialog and pop a result only after validation.
  static Future<T?> custom<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    if (!context.mounted) return Future<T?>.value(null);
    return showDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: builder,
    );
  }

  /// General information dialog, requiring only acknowledgement.
  static Future<void> notice(
    BuildContext context, {
    required String title,
    required String message,
    FeedbackTone tone = FeedbackTone.info,
    String buttonLabel = 'Got it',
  }) async {
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => GlossyFeedbackDialog(
        title: title,
        message: message,
        tone: tone,
        confirmLabel: buttonLabel,
        onConfirm: () => Navigator.of(dialogContext).pop(),
      ),
    );
  }

  /// Returns true only if the explicit confirm button was pressed.
  /// Barrier dismissal, Android back and the Cancel button all return false.
  static Future<bool> confirm(
    BuildContext context, {
    required String title,
    required String message,
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
    FeedbackTone tone = FeedbackTone.info,
    bool destructive = false,
  }) async {
    if (!context.mounted) return false;
    return await showDialog<bool>(
          context: context,
          barrierDismissible: true,
          builder: (dialogContext) => GlossyFeedbackDialog(
            title: title,
            message: message,
            tone: destructive ? FeedbackTone.error : tone,
            confirmLabel: confirmLabel,
            cancelLabel: cancelLabel,
            destructive: destructive,
            onConfirm: () => Navigator.of(dialogContext).pop(true),
            onCancel: () => Navigator.of(dialogContext).pop(false),
          ),
        ) ??
        false;
  }
}

class _FeedbackEntry {
  const _FeedbackEntry(this.message, this.tone, this.duration, this.margin, this.hasAction);
  final String message;
  final FeedbackTone tone;
  final Duration duration;
  final EdgeInsets margin;
  final bool hasAction;
}

/// Shared glossy shell for custom forms, previews and selectable text.
/// The caller owns validation and the dialog result.
class GlossyFeedbackDialog extends StatelessWidget {
  const GlossyFeedbackDialog({
    super.key,
    required this.title,
    this.message = '',
    this.content,
    this.icon,
    required this.tone,
    required this.confirmLabel,
    required this.onConfirm,
    this.cancelLabel,
    this.onCancel,
    this.destructive = false,
  });

  final String title, message, confirmLabel;
  final String? cancelLabel;
  final Widget? content;
  final IconData? icon;
  final FeedbackTone tone;
  final VoidCallback onConfirm;
  final VoidCallback? onCancel;
  final bool destructive;

  Widget _primaryButton(_FeedbackPalette palette) => _JellyPill(
    colors: palette.liquid,
    shadow: palette.accent.withValues(alpha: .29),
    onTap: LoopTouch.bind(destructive ? Cue.danger : Cue.primary, onConfirm),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Center(
          child: Text(
            confirmLabel,
            textAlign: TextAlign.center,
            style: AppFeedback._font(15, Colors.white, FontWeight.w700),
          ),
        ),
      ),
    ),
  );

  Widget _cancelButton(BuildContext context) => _JellyPill(
    colors: const [Color(0xFFFCFEFF), Color(0xFFEAF3FF), Color(0xFFD3E6FC)],
    shadow: const Color(0x306894D0),
    onTap: LoopTouch.bind(Cue.tap, onCancel ?? () => Navigator.of(context).pop()),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Center(
          child: Text(
            cancelLabel!,
            textAlign: TextAlign.center,
            style: AppFeedback._font(15, AppFeedback._navy, FontWeight.w700),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = _FeedbackPalette.of(destructive ? FeedbackTone.error : tone);
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: _GlossyDialogFrame(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: _JellyStatusOrb(
                    palette: palette,
                    icon: icon ?? (destructive ? Icons.priority_high_rounded : palette.icon),
                  ),
                ),
                const SizedBox(height: 13),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppFeedback._font(21, AppFeedback._navy, FontWeight.w700),
                ),
                if (message.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: AppFeedback._font(14, AppFeedback._muted, FontWeight.w500),
                  ),
                ],
                if (content != null) ...[const SizedBox(height: 16), content!],
                const SizedBox(height: 22),
                if (cancelLabel == null)
                  _primaryButton(palette)
                else
                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Keep both buttons legible with large accessibility text.
                      final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
                      if (constraints.maxWidth < 250 || scale > 1.25) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _cancelButton(context),
                            const SizedBox(height: 9),
                            _primaryButton(palette),
                          ],
                        );
                      }
                      return Row(
                        children: [
                          Expanded(child: _cancelButton(context)),
                          const SizedBox(width: 9),
                          Expanded(child: _primaryButton(palette)),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded liquid surface: gradient, white shell edge, specular shine and shadow.
/// Text stays on the darker center of the pill for good contrast.
class _JellyPill extends StatelessWidget {
  const _JellyPill({required this.colors, required this.shadow, required this.child, this.onTap});
  final List<Color> colors;
  final Color shadow;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final body = Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 2,
          left: 10,
          right: 10,
          height: 9,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(30),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xBFFFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: 2,
          left: 12,
          right: 12,
          height: 2,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .22),
                borderRadius: BorderRadius.circular(50),
              ),
            ),
          ),
        ),
        child,
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(34),
        boxShadow: [
          BoxShadow(color: shadow, blurRadius: 12, offset: const Offset(0, 5)),
          const BoxShadow(color: Color(0x55FFFFFF), blurRadius: 2, offset: Offset(0, -1)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(34)),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .44, 1],
              colors: colors,
            ),
            borderRadius: BorderRadius.circular(34),
            border: Border.all(color: const Color(0xD9FFFFFF), width: 1.35),
          ),
          child: onTap == null
              ? body
              : InkWell(
                  enableFeedback: false,
                  onTap: onTap,
                  customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(34)),
                  child: body,
                ),
        ),
      ),
    );
  }
}

/// Glossy Edge: layered rounded glass rim with a restrained blue contact shadow.
class _GlossyDialogFrame extends StatelessWidget {
  const _GlossyDialogFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(28),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFFFFFF), Color(0xFFD7E9FF), Color(0xFFB9D6FB)],
      ),
      border: Border.all(color: const Color(0xEDFFFFFF), width: 1.5),
      boxShadow: const [
        BoxShadow(color: Color(0x4C467BBF), blurRadius: 24, offset: Offset(0, 9)),
        BoxShadow(color: Color(0xBFFFFFFF), blurRadius: 4, offset: Offset(0, -2)),
      ],
    ),
    child: Padding(
      padding: const EdgeInsets.all(3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF9FCFF), Color(0xFFE4EEFD), Color(0xFFD4E7FF)],
          ),
          border: Border.all(color: const Color(0xE5FFFFFF), width: 1.3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              Positioned(
                left: 7,
                right: 7,
                top: 4,
                height: 23,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xCFFFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                ),
              ),
              child,
            ],
          ),
        ),
      ),
    ),
  );
}

class _JellyStatusOrb extends StatelessWidget {
  const _JellyStatusOrb({required this.palette, required this.icon});
  final _FeedbackPalette palette;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Container(
    width: 58,
    height: 58,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(-.45, -.65),
        radius: .91,
        colors: [Color.lerp(palette.accent, Colors.white, .40)!, palette.accent, palette.end],
        stops: const [0, .55, 1],
      ),
      border: Border.all(color: const Color(0xDDFFFFFF), width: 1.5),
      boxShadow: [
        BoxShadow(
          color: palette.accent.withValues(alpha: .26),
          blurRadius: 10,
          offset: const Offset(0, 5),
        ),
      ],
    ),
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 5,
          left: 10,
          right: 10,
          height: 10,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(40),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xD9FFFFFF), Color(0x00FFFFFF)],
              ),
            ),
          ),
        ),
        Icon(icon, color: Colors.white, size: 31),
      ],
    ),
  );
}
