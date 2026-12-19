import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'chat_service.dart';
import 'custom_chat_card.dart';

const _blue = Color(0xff143df4);
const _ink = Color(0xff10143d);
const _red = Color(0xffda2449);

Future<bool> confirmChatAction(
  BuildContext context, {
  required String title,
  required String detail,
  required String action,
  bool destructive = true,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: const Color(0xfff7fbff),
        title: Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w700,
            fontSize: 20,
          ),
        ),
        content: Text(detail),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: FilledButton.styleFrom(
              backgroundColor: destructive ? _red : _blue,
            ),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<void> changeBlock(
  BuildContext context,
  ChatService service, {
  required String chat,
  required String peer,
  required String name,
  required bool block,
}) async {
  final ok = await confirmChatAction(
    context,
    title: block ? 'Block $name?' : 'Unblock $name?',
    detail: block
        ? 'This stops messages and calls between you across all listings. Existing chats stay visible.'
        : 'This removes your block across all listings. Previous chats stay visible.',
    action: block ? 'Block' : 'Unblock',
    destructive: block,
  );
  if (!ok || !context.mounted) return;
  final bar = ScaffoldMessenger.of(context);
  try {
    await service.setBlocked(peer, chat, block);
    if (bar.mounted)
      bar.showSnackBar(
        SnackBar(content: Text(block ? 'User blocked.' : 'User unblocked.')),
      );
  } catch (_) {
    if (bar.mounted)
      bar.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not change this block. Check your connection and retry.',
          ),
        ),
      );
  }
}

class ChatSettingsButton extends StatelessWidget {
  final ChatService service;
  const ChatSettingsButton({super.key, required this.service});
  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xfff8fbff),
    shape: const CircleBorder(
      side: BorderSide(color: Colors.white, width: 1.2),
    ),
    elevation: 3,
    shadowColor: const Color(0x50143df4),
    child: PopupMenuButton<String>(
      tooltip: 'Chat settings',
      padding: EdgeInsets.zero,
      icon: const Icon(Icons.settings_outlined, color: _blue, size: 21),
      position: PopupMenuPosition.under,
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      onSelected: (_) {
        FocusScope.of(context).unfocus();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => BlockedUsersScreen(service: service),
          ),
        );
      },
      itemBuilder: (_) => const [
        PopupMenuItem(
          value: 'blocked',
          child: Row(
            children: [
              Icon(Icons.block_rounded, color: _red, size: 20),
              SizedBox(width: 10),
              Text(
                'Blocked users',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class BlockedUsersScreen extends StatefulWidget {
  final ChatService service;
  const BlockedUsersScreen({super.key, required this.service});
  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  late var blocks = widget.service.blockedUsers();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xffeff6ff),
    appBar: AppBar(
      backgroundColor: const Color(0xffeff6ff),
      foregroundColor: _ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      title: const Text(
        'Blocked users',
        style: TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    body: SafeArea(
      child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: blocks,
        builder: (context, snap) {
          if (snap.hasError)
            return Center(
              child: TextButton(
                onPressed: () =>
                    setState(() => blocks = widget.service.blockedUsers()),
                child: const Text('Unable to load blocked users. Retry'),
              ),
            );
          if (!snap.hasData)
            return const Center(child: CircularProgressIndicator(color: _blue));
          final entries = snap.data!.docs;
          if (entries.isEmpty)
            return const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shield_outlined, size: 50, color: _blue),
                  SizedBox(height: 12),
                  Text(
                    'No blocked users',
                    style: TextStyle(
                      color: _ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            );
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            itemCount: entries.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final peer = entries[i].id,
                  chat = entries[i].data()['chat'] as String;
              return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                key: ValueKey(peer),
                stream: widget.service.profile(chat, peer),
                builder: (ctx, profile) {
                  final p = profile.data?.data();
                  final raw = p?['name']?.toString().trim() ?? '';
                  final name = raw.isEmpty ? 'LostLoop user' : raw;
                  final suffix = peer.substring(0, math.min(6, peer.length));
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      color: const Color(0xfff9fcff),
                      border: Border.all(color: Colors.white),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x1882a9e8),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          ChatCardAvatar(
                            size: 44,
                            url: p?['photoURL']?.toString(),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: _ink,
                                  ),
                                ),
                                Text(
                                  'Account • $suffix',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xff52617d),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 5),
                          TextButton(
                            onPressed: () => changeBlock(
                              ctx,
                              widget.service,
                              chat: chat,
                              peer: peer,
                              name: name,
                              block: false,
                            ),
                            style: TextButton.styleFrom(
                              backgroundColor: const Color(0xffe6efff),
                              foregroundColor: _blue,
                            ),
                            child: const Text('Unblock'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    ),
  );
}

/// Only one row stays open. A swipe never executes either action.
class SwipeChatRow extends StatefulWidget {
  final String id;
  final ValueNotifier<String?> openRow;
  final bool archived;
  final VoidCallback onArchive, onDelete;
  final Widget child;
  const SwipeChatRow({
    super.key,
    required this.id,
    required this.openRow,
    required this.archived,
    required this.onArchive,
    required this.onDelete,
    required this.child,
  });
  @override
  State<SwipeChatRow> createState() => _SwipeChatRowState();
}

class _SwipeChatRowState extends State<SwipeChatRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 185),
    value: widget.openRow.value == widget.id ? 1 : 0,
  );
  @override
  void initState() {
    super.initState();
    widget.openRow.addListener(_sync);
  }

  void _sync() {
    if (mounted)
      slide.animateTo(
        widget.openRow.value == widget.id ? 1 : 0,
        curve: Curves.easeOutCubic,
      );
  }

  void _settle(bool show) {
    if (show || widget.openRow.value == widget.id)
      widget.openRow.value = show ? widget.id : null;
    _sync();
  }

  @override
  void dispose() {
    widget.openRow.removeListener(_sync);
    slide.dispose();
    super.dispose();
  }

  Widget _action(
    String title,
    IconData icon,
    Color color,
    VoidCallback action,
  ) => Expanded(
    child: Material(
      color: color,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          _settle(false);
          action();
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 21, color: Colors.white),
                const SizedBox(height: 3),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final label = widget.archived ? 'Unarchive' : 'Archive';
    return Semantics(
      customSemanticsActions: {
        CustomSemanticsAction(label: label): widget.onArchive,
        const CustomSemanticsAction(label: 'Delete for me'): widget.onDelete,
      },
      child: LayoutBuilder(
        builder: (context, bounds) {
          final width = math.min(154.0, bounds.maxWidth * .50);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) {
              if (widget.openRow.value != widget.id)
                widget.openRow.value = null;
              slide.stop();
            },
            onHorizontalDragUpdate: (d) =>
                slide.value -= (d.primaryDelta ?? 0) / width,
            onHorizontalDragEnd: (d) {
              final speed = d.primaryVelocity ?? 0;
              _settle(speed.abs() > 270 ? speed < 0 : slide.value > .4);
            },
            onHorizontalDragCancel: () => _settle(false),
            child: AnimatedBuilder(
              animation: slide,
              child: widget.child,
              builder: (context, child) {
                final dx = width * slide.value;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (dx > 0)
                      Positioned(
                        top: 0,
                        right: 0,
                        bottom: 0,
                        width: dx,
                        child: ClipRect(
                          child: OverflowBox(
                            alignment: Alignment.centerLeft,
                            minWidth: width,
                            maxWidth: width,
                            child: IgnorePointer(
                              ignoring: slide.value < .98,
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const SizedBox(width: 6),
                                  _action(
                                    label,
                                    widget.archived
                                        ? Icons.unarchive_outlined
                                        : Icons.archive_outlined,
                                    _blue,
                                    widget.onArchive,
                                  ),
                                  const SizedBox(width: 5),
                                  _action(
                                    'Delete',
                                    Icons.delete_outline_rounded,
                                    _red,
                                    widget.onDelete,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    // Keep the person's avatar visible as the actions slide in.
                    Padding(
                      key: const ValueKey('card'),
                      padding: EdgeInsets.only(right: dx),
                      child: Stack(
                        children: [
                          child!,
                          if (dx > 0)
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () => _settle(false),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}
