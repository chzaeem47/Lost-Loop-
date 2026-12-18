import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const _blue = Color(0xFF143DF4);
const _navy = Color(0xFF10143D);
const _muted = Color(0xFF52617D);

/// Outgoing message status. Delivery and seen must be backed by real receipts.
enum ChatMessageStatus { none, pending, sent, delivered, seen }

/// Presentation-only widget. Firestore and navigation stay in ChatInbox.
class CustomChatCard extends StatelessWidget {
  final String name;
  final String? photoUrl;
  final String message;
  final String time;
  final bool unread;
  final ChatMessageStatus status;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const CustomChatCard({
    super.key,
    required this.name,
    this.photoUrl,
    required this.message,
    required this.time,
    this.unread = false,
    this.status = ChatMessageStatus.none,
    required this.onTap,
    this.onLongPress,
  });

  // Adjust only these values to resize the cards.
  static const double avatarSize = 40;
  static const double cornerRadius = 18;
  static const double horizontalPadding = 12;
  static const double verticalPadding = 7;
  static const double avatarGap = 10;
  static const double textGap = 2;
  static const double nameSize = 14;
  static const double messageSize = 12;
  static const double timeSize = 10.5;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(cornerRadius);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: unread
              ? const [Color(0xFFEAF3FF), Color(0xFFDCEAFF)]
              : const [Color(0xFFF5F9FF), Color(0xFFF0F6FF), Color(0xFFEAF2FD)],
        ),
        border: Border.all(
          color: unread ? const Color(0xFFA9CBFF) : Colors.white,
          width: 1.2,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x3082A9E8),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
          BoxShadow(
            color: Color(0x80FFFFFF),
            blurRadius: 4,
            offset: Offset(-1, -2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          onLongPress: onLongPress,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: Row(
              children: [
                ChatCardAvatar(url: photoUrl, size: avatarSize),
                const SizedBox(width: avatarGap),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: nameSize,
                                fontWeight: FontWeight.w700,
                                color: _navy,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 92),
                            child: Text(
                              time,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: timeSize,
                                color: unread ? _blue : _muted,
                                fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: textGap),
                      Row(
                        children: [
                          if (status != ChatMessageStatus.none) ...[
                            _MessageStatusIcon(status: status),
                            const SizedBox(width: 4),
                          ],
                          Expanded(
                            child: Text(
                              message,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.ibmPlexSans(
                                fontSize: messageSize,
                                color: _muted,
                                fontWeight: unread ? FontWeight.w600 : FontWeight.w400,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: 8),
                            Semantics(
                              label: 'Unread message',
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: _blue,
                                  shape: BoxShape.circle,
                                ),
                                child: SizedBox(width: 10, height: 10),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// WhatsApp-style ticks; no status icon on incoming messages.
class _MessageStatusIcon extends StatelessWidget {
  final ChatMessageStatus status;
  const _MessageStatusIcon({required this.status});

  @override
  Widget build(BuildContext context) {
    switch (status) {
      case ChatMessageStatus.none:
        return const SizedBox.shrink();
      case ChatMessageStatus.pending:
        return const Icon(Icons.schedule_rounded,
            size: 15, color: _muted, semanticLabel: 'Sending');
      case ChatMessageStatus.sent:
        return const Icon(Icons.done_rounded,
            size: 16, color: _navy, semanticLabel: 'Sent');
      case ChatMessageStatus.delivered:
        return const Icon(Icons.done_all_rounded,
            size: 17, color: _navy, semanticLabel: 'Delivered');
      case ChatMessageStatus.seen:
        return const Icon(Icons.done_all_rounded,
            size: 17, color: _blue, semanticLabel: 'Seen');
    }
  }
}

class ChatCardAvatar extends StatelessWidget {
  final String? url;
  final double size;
  const ChatCardAvatar({super.key, this.url, required this.size});
  @override
  Widget build(BuildContext context) {
    final fallback = Center(child: Icon(Icons.person_outline_rounded, color: _blue, size: size * .53));
    final value = url?.trim() ?? '';
    return Container(width: size, height: size, padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFF5FAFF), border: Border.all(color: Colors.white)),
      child: ClipOval(child: ColoredBox(color: const Color(0xFFD4E4FC), child: value.isEmpty ? fallback : Image.network(value, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback, frameBuilder: (_, child, frame, sync) => sync || frame != null ? child : fallback))),
    );
  }
}

