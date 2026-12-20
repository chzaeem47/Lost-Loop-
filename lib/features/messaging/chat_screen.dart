import 'chat_activity.dart';
import 'chat_controls.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/messaging/custom_chat_card.dart';

import '../../shared/widgets/custom_loader.dart';
import '../../shared/widgets/custom_app_bar.dart';
import '../listings/listing_model.dart';
import '../search/search_screen.dart';
import 'chat_service.dart';
import 'call_screen.dart';
import 'chat_media.dart';

ChatMessageStatus _receipt(
    DocumentSnapshot<Map<String, dynamic>> doc,
    Map<String, dynamic>? peer,
    ) {
  if (doc.metadata.hasPendingWrites) return ChatMessageStatus.pending;
  final time = doc.data()?['createdAt'];
  if (time is Timestamp) {
    for (final key in ['seen', 'delivered']) {
      final mark = peer?[key];
      if (mark is Timestamp && mark.compareTo(time) >= 0) {
        return key == 'seen'
            ? ChatMessageStatus.seen
            : ChatMessageStatus.delivered;
      }
    }
  }
  return ChatMessageStatus.sent;
}

void _received(
    ChatService service,
    String chat,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
    ) {
  final time = doc.data()['createdAt'];
  if (doc.data()['senderId'] != service.uid && time is Timestamp) {
    service.acknowledge(chat, time).catchError((Object e) {
      debugPrint('Delivery receipt: $e');
    });
  }
}

const _blue = Color(0xFF143DF4);
const _navy = Color(0xFF10143D);
const _muted = Color(0xFF52617D);
const _background = AppbarWidget.background;
const _logo = 'assets/images/infinity_logo.png';

TextStyle _font(
    double size, {
      Color color = _navy,
      FontWeight weight = FontWeight.w500,
    }) => GoogleFonts.ibmPlexSans(fontSize: size, color: color, fontWeight: weight);

String _name(Map<String, dynamic>? profile) {
  final name = profile?['name']?.toString().trim() ?? '';
  return name.isEmpty ? 'LostLoop user' : name;
}

String? _photo(Map<String, dynamic>? profile) =>
    profile?['photoURL']?.toString();

Future<void> openListingChat(BuildContext context, ListingModel listing) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid == listing.ownerId || listing.status != 'active') {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('You cannot contact this listing.')),
    );
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => ChatRoom(
        service: ChatService(uid),
        title: 'LostLoop user',
        listing: listing,
        otherUserId: listing.ownerId,
      ),
    ),
  );
}

enum _InboxFilter { all, unread, calls, archived }

class ChatInbox extends StatefulWidget {
  final ChatActivity? activity;
  final bool embedded;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenNotifications;
  final VoidCallback? onBrowseListings;
  const ChatInbox({
    super.key,
    this.activity,
    this.embedded = false,
    this.onOpenProfile,
    this.onOpenNotifications,
    this.onBrowseListings,
  });
  @override
  State<ChatInbox> createState() => _ChatInboxState();
}

class _ChatInboxState extends State<ChatInbox> {
  final _searchController = TextEditingController();
  final Map<String, Map<String, dynamic>> _conversations = {};
  final Map<String, Map<String, dynamic>> _profiles = {};
  final Map<String, QueryDocumentSnapshot<Map<String, dynamic>>> _latest = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
  _messageSubscriptions = {};
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _profileSubscriptions = {};
  final Set<String> _previewErrors = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _inboxSubscription;
  ChatActivity? _activity;
  ChatService? _service;
  ChatInboxPreferences? _preferences;
  bool _loading = true;
  bool _failed = false;
  bool _localError = false;
  final _openRow = ValueNotifier<String?>(null);
  final _changing = <String>{};
  String _query = '';
  _InboxFilter _filter = _InboxFilter.all;

  // Change these values to resize the assistant button.
  static const double _aiSize = 56;
  static const double _titleHeight = 46;
  static const double _searchHeight = 45;
  static const double _filterHeight = 38;
  static const double _horizontalPadding = 16;
  static const double _chatCardMargin = 23;
  static const double _chatCardGap = 8;

  @override
  void initState() {
    super.initState();
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      _loading = false;
      return;
    }
    _activity = widget.activity ?? ChatActivity(uid);
    _activity!.addListener(_preferencesChanged);
    _service = ChatService(uid);
    _preferences = ChatInboxPreferences.forUser(uid)
      ..addListener(_preferencesChanged);
    unawaited(_loadPreferences());
    _listenInbox();
  }

  void _preferencesChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadPreferences() async {
    try {
      await _preferences!.load();
      if (mounted) setState(() => _localError = false);
    } catch (e) {
      debugPrint('Inbox preferences: $e');
      if (mounted) setState(() => _localError = true);
    }
  }

  void _listenInbox() {
    final service = _service;
    if (service == null) return;
    _inboxSubscription?.cancel();
    _inboxSubscription = service.inbox().listen(
      _syncConversations,
      onError: (Object error) {
        if (mounted)
          setState(() {
            _failed = true;
            _loading = false;
          });
      },
    );
  }

  void _syncConversations(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;
    final service = _service!;
    final next = {for (final doc in snapshot.docs) doc.id: doc.data()};
    final peerIds = next.keys.toSet();
    for (final id in _messageSubscriptions.keys.toList()) {
      if (!next.containsKey(id)) {
        _messageSubscriptions.remove(id)?.cancel();
        _latest.remove(id);
        _previewErrors.remove(id);
      }
    }
    for (final uid in _profileSubscriptions.keys.toList()) {
      if (!peerIds.contains(uid)) {
        _profileSubscriptions.remove(uid)?.cancel();
        _profiles.remove(uid);
      }
    }
    setState(() {
      _conversations
        ..clear()
        ..addAll(next);
      _loading = false;
      _failed = false;
    });
    // One latest-message listener per conversation; one participant profile per chat.
    for (final id in next.keys) {
      if (_messageSubscriptions.containsKey(id)) continue;
      _messageSubscriptions[id] = service
          .messages(id, 1)
          .listen(
            (messages) {
          if (!mounted || !_conversations.containsKey(id)) return;
          setState(() {
            _previewErrors.remove(id);
            if (messages.docs.isEmpty) {
              _latest.remove(id);
            } else {
              _latest[id] = messages.docs.first;
            }
          });
        },
        onError: (Object error) {
          if (mounted && _conversations.containsKey(id))
            setState(() => _previewErrors.add(id));
        },
      );
    }
    for (final uid in peerIds) {
      if (service.otherParticipant(next[uid]!) == null ||
          _profileSubscriptions.containsKey(uid))
        continue;
      _profileSubscriptions[uid] = service
          .profile(uid, service.otherParticipant(next[uid]!)!)
          .listen(
            (profile) {
          if (!mounted || !_profileSubscriptions.containsKey(uid)) return;
          setState(() => _profiles[uid] = profile.data() ?? {});
        },
        onError: (Object error) {
          // Missing or private user documents use a generic user name and icon.
          if (mounted && _profileSubscriptions.containsKey(uid))
            setState(() => _profiles.remove(uid));
        },
      );
    }
  }

  @override
  void dispose() {
    _inboxSubscription?.cancel();
    for (final sub in _messageSubscriptions.values) {
      sub.cancel();
    }
    for (final sub in _profileSubscriptions.values) {
      sub.cancel();
    }
    _activity?.removeListener(_preferencesChanged);
    if (widget.activity == null) _activity?.dispose();
    _preferences?.removeListener(_preferencesChanged);
    _openRow.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _peer(String id) {
    return _profiles[id];
  }

  bool _unread(String id) => _activity?.counts(id).unread ?? false;
  List<ChatDoc> _callRows() {
    final query = _query.trim().toLowerCase();
    final rows = <ChatDoc>[];
    for (final id in _conversations.keys) {
      final name = _name(_peer(id)).toLowerCase();
      for (final doc in _activity!.history(id)) {
        if (query.isEmpty ||
            name.contains(query) ||
            doc.data()['text'].toString().toLowerCase().contains(query))
          rows.add(doc);
      }
    }
    int time(ChatDoc doc) =>
        ChatInboxPreferences.timestampMicros(doc.data()['createdAt']);
    return rows..sort((a, b) => time(b).compareTo(time(a)));
  }

  Widget _callCard(ChatDoc doc) {
    final d = doc.data(), id = doc.reference.parent.parent!.id;
    final peer = _peer(id), mine = d['senderId'] == _service!.uid;
    final missed = d['outcome'] == 'missed' && !mine;
    final type = d['video'] == true ? 'video' : 'voice';
    final action = missed
        ? 'Missed'
        : d['outcome'] == 'declined'
        ? 'Declined'
        : d['outcome'] == 'missed'
        ? 'Unanswered'
        : mine
        ? 'Outgoing'
        : 'Incoming';
    final other = _service!.otherParticipant(_conversations[id]!);
    return CustomChatCard(
      key: ValueKey(doc.id),
      name: _name(peer),
      photoUrl: _photo(peer),
      time: _timeLabel(d['createdAt']),
      message: '$action $type call',
      callRow: true,
      redCall: missed,
      onTap: () => _openChat(id),
      onLongPress: other == null
          ? null
          : () => startLoopCall(
        context,
        id,
        other,
        _name(peer),
        d['video'] == true,
      ),
    );
  }

  int _sortTime(String id) {
    final last = ChatInboxPreferences.timestampMicros(
      _latest[id]?.data()['createdAt'],
    );
    return last == 0
        ? ChatInboxPreferences.timestampMicros(_conversations[id]?['createdAt'])
        : last;
  }

  List<String> _visibleChats() {
    final query = _query.trim().toLowerCase();
    final ids = _conversations.keys.where((id) {
      if (_activity?.visible(id, _latest[id]?.data()['createdAt']) != true)
        return false;
      final archived = _preferences?.isArchived(id) ?? false;
      if (_filter == _InboxFilter.archived ? !archived : archived) return false;
      if (_filter == _InboxFilter.unread && !_unread(id)) return false;
      if (query.isEmpty) return true;
      final name = _name(_peer(id)).toLowerCase();
      final message =
          _latest[id]?.data()['text']?.toString().toLowerCase() ?? '';
      return name.contains(query) || message.contains(query);
    }).toList();
    ids.sort((a, b) {
      final order = _sortTime(b).compareTo(_sortTime(a));
      return order != 0 ? order : a.compareTo(b);
    });
    return ids;
  }

  String _timeLabel(Object? raw) {
    if (raw is! Timestamp) return '';
    final date = raw.toDate().toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today)
      return MaterialLocalizations.of(
        context,
      ).formatTimeOfDay(TimeOfDay.fromDateTime(date));
    if (day == DateTime(today.year, today.month, today.day - 1))
      return 'Yesterday';
    return MaterialLocalizations.of(context).formatShortDate(date);
  }

  Future<void> _openChat(String id) async {
    _openRow.value = null;
    FocusScope.of(context).unfocus();
    final data = _conversations[id]!;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatRoom(
          service: _service!,
          title: _name(_peer(id)),
          conversationId: id,
          otherUserId: _service!.otherParticipant(data),
        ),
      ),
    );
  }

  Future<void> _archive(String id) async {
    final prefs = _preferences;
    if (prefs == null || !_changing.add(id)) return;
    try {
      await prefs.setArchived(id, !prefs.isArchived(id));
    } catch (_) {
      if (mounted) _notice('Unable to update archive. Try again.');
    } finally {
      _changing.remove(id);
    }
  }

  Future<void> _deleteChat(String id) async {
    if (!_changing.add(id)) return;
    try {
      final ok = await confirmChatAction(
        context,
        title: 'Delete chat for me?',
        detail:
        'This clears your messages and call history with ${_name(_peer(id))} for this listing. The other person keeps their copy. New messages will bring the chat back.',
        action: 'Delete for me',
      );
      if (!ok || !mounted || !_conversations.containsKey(id)) return;
      await _service!.clearForMe(id);
      if (_preferences?.isArchived(id) == true) {
        try {
          await _preferences!.setArchived(id, false);
        } catch (_) {
          if (mounted)
            _notice('Chat cleared. Unable to reset its local archive setting.');
        }
      }
    } catch (_) {
      if (mounted) _notice('Unable to delete this chat. Please retry.');
    } finally {
      _changing.remove(id);
    }
  }

  void _notice(String message) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(message)));

  // Concept C: separate light surfaces, with no large blue header.
  Widget _titleBar(int count) {
    final showCount = _service != null && !_loading && !_failed;
    return Container(
      constraints: const BoxConstraints(minHeight: _titleHeight),
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 7),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_titleHeight / 2),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF397EFF), Color(0xFF143DF4), Color(0xFF071D9B)],
          stops: [0.0, 0.45, 1.0],
        ),

        border: Border.all(
          color: Colors.white.withValues(alpha: 0.7),
          width: 1.2,
        ),

        boxShadow: const [
          BoxShadow(
            color: Color(0x504A9EFF),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Messages',
              style: _font(
                23,
                weight: FontWeight.w700,
                color: Colors.white,
              ).copyWith(height: 1.15),
              maxLines: 1,
              overflow: TextOverflow.clip,
            ),
          ),
          if (showCount) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFDCE9FC),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.white, width: 1),
              ),
              child: Text(
                '$count ${count == 1 ? 'chat' : 'chats'}',
                style: _font(
                  12,
                  color: const Color(0xFF405E91),
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _searchBar() => Container(
    height: _searchHeight,
    decoration: _frosted(_searchHeight / 2),
    child: TextField(
      controller: _searchController,
      onChanged: (value) => setState(() => _query = value),
      onSubmitted: (_) => FocusScope.of(context).unfocus(),
      textInputAction: TextInputAction.search,
      cursorColor: _blue,
      style: _font(14),
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        hintText: 'Search conversations',
        hintStyle: _font(14, color: _muted),
        prefixIcon: const Icon(Icons.search_rounded, color: _muted, size: 23),
        prefixIconConstraints: const BoxConstraints(
          minWidth: 45,
          minHeight: 40,
        ),
        suffixIcon: _query.isEmpty
            ? null
            : IconButton(
          tooltip: 'Clear search',
          icon: const Icon(Icons.close_rounded, color: _muted, size: 20),
          onPressed: () {
            _searchController.clear();
            setState(() => _query = '');
          },
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(_searchHeight / 2),
          borderSide: const BorderSide(color: _blue, width: 1.1),
        ),
      ),
    ),
  );

  Widget _header(int count) => Padding(
    padding: const EdgeInsets.fromLTRB(
      _horizontalPadding + 4,
      4,
      _horizontalPadding + 4,
      0,
    ),
    child: Column(
      children: [_titleBar(count), const SizedBox(height: 13), _searchBar()],
    ),
  );

  Widget _filterBar() => SizedBox(
    height: _filterHeight,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filterButton(
          _InboxFilter.all,
          'All',
          Icons.chat_bubble_outline_rounded,
        ),
        const SizedBox(width: 6),
        _filterButton(
          _InboxFilter.unread,
          'Unread',
          Icons.mark_chat_unread_outlined,
        ),
        const SizedBox(width: 6),
        _filterButton(_InboxFilter.calls, 'Calls', Icons.call_outlined),
        const SizedBox(width: 6),
        _filterButton(
          _InboxFilter.archived,
          'Archived',
          Icons.archive_outlined,
        ),
        if (_service != null) ...[
          const SizedBox(width: 6),
          SizedBox.square(
            dimension: _filterHeight,
            child: ChatSettingsButton(service: _service!),
          ),
        ],
      ],
    ),
  );
  Widget _filterButton(_InboxFilter filter, String label, IconData icon) {
    final selected = _filter == filter;
    final color = selected ? Colors.white : _navy;
    final showDot =
        filter == _InboxFilter.unread &&
            _service != null &&
            _conversations.keys.any(
                  (id) => !(_preferences?.isArchived(id) ?? false) && _unread(id),
            );
    final radius = BorderRadius.circular(_filterHeight / 2);
    return Expanded(
      flex: switch (filter) {
        _InboxFilter.all => 74,
        _InboxFilter.unread => 102,
        _InboxFilter.calls => 86,
        _InboxFilter.archived => 113,
      },
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: selected
              ? BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF4A9FFF),
                Color(0xFF176BFA),
                Color(0xFF143DF4),
              ],
              stops: [0, .43, 1],
            ),
            border: Border.all(
              color: const Color(0xDDFFFFFF),
              width: 1.2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x504A9EFF),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          )
              : _frosted(_filterHeight / 2),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              onTap: () {
                _openRow.value = null;
                setState(() => _filter = filter);
              },
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (MediaQuery.sizeOf(context).width >= 440) ...[
                          Icon(icon, size: 15, color: color),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          label,
                          style: _font(
                            13,
                            color: color,
                            weight: FontWeight.w600,
                          ),
                        ),
                        if (showDot) ...[
                          const SizedBox(width: 4),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: selected ? Colors.white : _blue,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _conversationTile(String id) {
    final counts = _activity?.counts(id) ?? const ChatCounts();
    final profile = _peer(id);
    final last = _latest[id];
    final data = last?.data();
    final mine = data?['senderId'] == _service!.uid;
    final unread = _unread(id);
    final text = data?['text']?.toString().trim() ?? '';
    final call = data?['kind'] == 'call';
    final preview = data?['openedAt'] != null
        ? 'Opened'
        : call && counts.missed > 0
        ? (_conversations[id]?['listingTitle']?.toString() ?? 'Conversation')
        : call && mine && data?['outcome'] == 'missed'
        ? 'Unanswered call'
        : _previewErrors.contains(id)
        ? 'Message preview unavailable'
        : text.isEmpty
        ? 'Start the conversation'
        : text;
    final time = _timeLabel(
      data?['createdAt'] ?? _conversations[id]?['createdAt'],
    );
    final status =
    call ||
        !mine ||
        last == null ||
        text.isEmpty ||
        _previewErrors.contains(id)
        ? ChatMessageStatus.none
        : _receipt(last, profile);
    return SwipeChatRow(
      key: ValueKey(id),
      id: id,
      openRow: _openRow,
      archived: _preferences?.isArchived(id) ?? false,
      onArchive: () => _archive(id),
      onDelete: () => _deleteChat(id),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 228;
          return CustomChatCard(
            name: _name(profile),
            photoUrl: _photo(profile),
            message: preview,
            time: compact ? '' : time,
            unread: unread,
            messages: compact ? 0 : counts.messages,
            missed: counts.missed,
            callRow: call && counts.missed == 0,
            redCall:
            call &&
                !mine &&
                counts.missed == 0 &&
                data?['outcome'] == 'missed',
            status: compact ? ChatMessageStatus.none : status,
            onTap: () => _openChat(id),
          );
        },
      ),
    );
  }

  Widget _emptyState(String label) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 24),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.chat_bubble_outline_rounded, color: _muted, size: 40),
        const SizedBox(height: 12),
        Text(
          label,
          textAlign: TextAlign.center,
          style: _font(14, color: _muted),
        ),
      ],
    ),
  );

  void _browseListings() {
    FocusScope.of(context).unfocus();
    final callback = widget.onBrowseListings;
    if (callback != null) {
      callback();
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const SearchScreen()),
    );
  }

  Widget _mailboxEmptyState() => Padding(
    padding: const EdgeInsets.fromLTRB(22, 6, 22, 18),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 350),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/messages_mailbox.png',
              width: 220,
              height: 200,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox(
                width: 254,
                height: 200,
                child: Icon(Icons.markunread_mailbox_outlined,
                    size: 76, color: _blue),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _conversations.isEmpty
                  ? 'No messages yet'
                  : 'No active conversations',
              textAlign: TextAlign.center,
              style: _font(20, weight: FontWeight.w700)
                  .copyWith(fontStyle: FontStyle.italic, height: 1.15),
            ),
            const SizedBox(height: 8),
            Text(
              'Connect with someone through a lost or found listing.',
              textAlign: TextAlign.center,
              style: _font(12, color: _muted).copyWith(height: 1.4),
            ),
            const SizedBox(height: 17),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x4564A9F5),
                    blurRadius: 12,
                    offset: Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(32),
                ),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF143DF4),
                        Color(0xFF007DF8),
                        Color(0xFF13C6ED),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: InkWell(
                    onTap: _browseListings,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Start a Conversation',
                              textAlign: TextAlign.center,
                              style: _font(13,
                                  color: Colors.white,
                                  weight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // Simple AI button: a single gradient surface, no outer ring or orbit.
  Widget _aiButton() => Tooltip(
    message: 'LostLoop AI',
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _notice('LostLoop AI assistant is coming soon.'),
        borderRadius: BorderRadius.circular(_aiSize / 2),
        child: Ink(
          width: _aiSize,
          height: _aiSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF143DF4), Color(0xFF007DF8), Color(0xFF00D5EE)],
              stops: [0, .5, 1],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x504A9EFF),
                blurRadius: 14,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Center(
            child: Image.asset(
              _logo,
              width: 33,
              height: 29,
              fit: BoxFit.contain,
              color: Colors.white,
              colorBlendMode: BlendMode.srcIn,
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final clearance = widget.embedded
        ? MediaQuery.paddingOf(context).bottom
        : MediaQuery.viewPaddingOf(context).bottom;
    final calls = _filter == _InboxFilter.calls;
    final rows = calls && _activity != null ? _callRows() : <ChatDoc>[];
    final ids = _service == null || calls ? <String>[] : _visibleChats();
    final rowCount = calls ? rows.length : ids.length;
    return Scaffold(
      backgroundColor: _background,
      // Reuse the same original app bar as Home, Search and Profile.
      appBar: AppbarWidget(
        onProfilePressed: widget.onOpenProfile,
        onNotificationPressed:
        widget.onOpenNotifications ??
                () => _notice('Notifications will be available later.'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          NotificationListener<ScrollStartNotification>(
            onNotification: (n) {
              if (n.metrics.axis == Axis.vertical && _openRow.value != null)
                _openRow.value = null;
              return false;
            },
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              slivers: [
                SliverToBoxAdapter(child: _header(rowCount)),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(23, 15, 23, 17),
                    child: _filterBar(),
                  ),
                ),
                if (_localError)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _horizontalPadding,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Local inbox preferences unavailable.',
                              style: _font(12, color: _muted),
                            ),
                          ),
                          TextButton(
                            onPressed: _loadPreferences,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (_service == null)
                  SliverToBoxAdapter(
                    child: _emptyState('Sign in to view your conversations.'),
                  )
                else if (_failed)
                  SliverToBoxAdapter(
                    child: Column(
                      children: [
                        _emptyState('Unable to load conversations.'),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _failed = false;
                              _loading = true;
                            });
                            _listenInbox();
                          },
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                else if (_activity?.clearsFailed == true)
                    SliverToBoxAdapter(
                      child: Center(
                        child: TextButton(
                          onPressed: () {
                            _activity!.loadClears();
                            setState(() {});
                          },
                          child: const Text(
                            'Unable to load chat settings. Retry',
                          ),
                        ),
                      ),
                    )
                  else if (_loading || _activity?.clearsReady != true)
                      const SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(25),
                          child: CustomLoader(size: 80),
                        ),
                      )
                    else if (rowCount == 0)
                        SliverToBoxAdapter(
                          child: _query.trim().isEmpty &&
                              _filter == _InboxFilter.all &&
                              !_localError
                              ? _mailboxEmptyState()
                              : _emptyState(
                            _query.isNotEmpty
                                ? 'No matching conversations.'
                                : calls
                                ? 'No calls yet.'
                                : _filter == _InboxFilter.archived
                                ? 'No archived conversations.'
                                : _filter == _InboxFilter.unread
                                ? 'No unread conversations.'
                                : 'Contact a listing owner to start a conversation.',
                          ),
                        )
                      else
                        SliverPadding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: _chatCardMargin,
                          ),
                          // Each conversation has its own frosted card and a small gap.
                          sliver: SliverList(
                            delegate: SliverChildBuilderDelegate(
                                  (context, index) => Padding(
                                key: ValueKey(calls ? rows[index].id : ids[index]),
                                padding: EdgeInsets.only(
                                  bottom: index == rowCount - 1 ? 0 : _chatCardGap,
                                ),
                                child: calls
                                    ? _callCard(rows[index])
                                    : _conversationTile(ids[index]),
                              ),
                              childCount: rowCount,
                            ),
                          ),
                        ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: keyboard ? 24 : clearance + _aiSize + 30,
                  ),
                ),
              ],
            ),
          ),
          if (!keyboard)
            Positioned(right: 23, bottom: clearance + 14, child: _aiButton()),
        ],
      ),
    );
  }
}

BoxDecoration _frosted(double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: const LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFF5FAFF), Color(0xFFE4EEFD), Color(0xFFDCE9FC)],
  ),
  border: Border.all(color: const Color(0xEFFFFFFF), width: 1.1),
  boxShadow: const [
    BoxShadow(color: Color(0x3382A9E8), blurRadius: 7, offset: Offset(0, 3)),
    BoxShadow(color: Color(0x80FFFFFF), blurRadius: 4, offset: Offset(-1, -1)),
  ],
);

// Existing chat room functionality, now using the other account in its title.
class ChatRoom extends StatefulWidget {
  final ChatService service;
  final String title;
  final String? conversationId;
  final ListingModel? listing;
  final String? otherUserId;
  const ChatRoom({
    super.key,
    required this.service,
    required this.title,
    this.conversationId,
    this.listing,
    this.otherUserId,
  });
  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) setState(() {});
  }

  final controller = TextEditingController();
  final _messageScroll = ScrollController();
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _visibleMessages = [];
  String? id;
  Object? error;

  bool _initializing = false;
  StreamSubscription<ChatAccess>? _accessSub;
  StreamSubscription<Timestamp?>? _clearSub;
  ChatAccess? _access;
  Timestamp? _after;
  bool _accessFailed = false;
  String? get _other => widget.otherUserId ?? widget.listing?.ownerId;

  void _watchAccess() {
    final peer = _other;
    if (peer == null) return;
    _accessSub?.cancel();
    _accessSub = widget.service
        .watchAccess(peer)
        .listen(
          (a) {
        if (!mounted) return;
        setState(() {
          _access = a;
          _accessFailed = false;
        });
      },
      onError: (Object e) {
        if (mounted)
          setState(() {
            _access = null;
            _accessFailed = true;
          });
      },
    );
  }

  void _block(String name) {
    if (id == null || _other == null || _access == null) return;
    FocusScope.of(context).unfocus();
    changeBlock(
      context,
      widget.service,
      chat: id!,
      peer: _other!,
      name: name,
      block: !_access!.mine,
    );
  }

  Widget _restricted(String name) {
    if (_accessFailed)
      return TextButton(
        onPressed: _watchAccess,
        child: const Text('Cannot verify chat access. Retry'),
      );
    if (_access == null)
      return const Padding(
        padding: EdgeInsets.all(15),
        child: LinearProgressIndicator(),
      );
    final mine = _access!.mine;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 14),
      color: Colors.white,
      child: Row(
        children: [
          const Icon(Icons.block_rounded, color: Color(0xffda2449), size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mine
                  ? 'You blocked this user.'
                  : 'Messaging and calls are unavailable.',
              style: _font(14),
            ),
          ),
          if (mine)
            TextButton(
              onPressed: () => _block(name),
              child: const Text('Unblock'),
            ),
        ],
      ),
    );
  }

  int limit = 50;
  int _scheduledRead = 0;
  Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _profileStream;
  late final ChatInboxPreferences _prefs = ChatInboxPreferences.forUser(
    widget.service.uid,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _messageScroll.addListener(_onMessageScroll);
    _watchAccess();

    initialize();
  }

  Future<void> initialize() async {
    if (_initializing) return;
    _initializing = true;
    try {
      final value =
          widget.conversationId ?? await widget.service.open(widget.listing!);
      if (!mounted) return;
      final other = widget.otherUserId ?? widget.listing?.ownerId;
      if (other != null) _profileStream = widget.service.profile(value, other);
      await _clearSub?.cancel();
      if (!mounted) return;
      _clearSub = widget.service
          .clearedThrough(value)
          .listen(
            (cut) {
          if (!mounted) return;
          setState(() {
            id = value;
            _after = cut;
            _visibleMessages = [];
            limit = 50;
            stream = widget.service.messages(value, limit, after: cut);
            error = null;
          });
        },
        onError: (Object e) {
          if (mounted) setState(() => error = e);
        },
      );
    } catch (e) {
      if (mounted) setState(() => error = e);
    } finally {
      _initializing = false;
    }
  }

  void _onMessageScroll() {
    if (mounted) _markVisibleRead(_visibleMessages);
  }

  bool get _atNewest =>
      !_messageScroll.hasClients || _messageScroll.position.pixels <= 24;

  void _markVisibleRead(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    if (_access?.allowed != true ||
        id == null ||
        docs.isEmpty ||
        !_atNewest ||
        ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed)
      return;
    final time = ChatInboxPreferences.timestampMicros(
      docs.first.data()['createdAt'],
    );
    if (time <= 0) return;
    if (time <= _scheduledRead) return;
    _scheduledRead = time;
    final chatId = id!;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted ||
          !_atNewest ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        if (_scheduledRead == time) _scheduledRead = 0;
        return;
      }
      try {
        await Future.wait([
          _prefs.markRead(chatId, time),
          if (docs.first.data()['createdAt'] is Timestamp)
            widget.service.acknowledge(
              chatId,
              docs.first.data()['createdAt'] as Timestamp,
              read: true,
            ),
        ]);
      } catch (e) {
        debugPrint('Unable to store local read state: $e');
        if (_scheduledRead == time) _scheduledRead = 0;
      }
    });
  }

  String? receivedId;
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _accessSub?.cancel();
    _clearSub?.cancel();
    _messageScroll.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(
      BuildContext context,
      ) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
    stream: _profileStream,
    builder: (context, snap) {
      final profile = snap.data?.data();
      final name = profile?['name'] == null ? widget.title : _name(profile);
      final other = widget.otherUserId ?? widget.listing?.ownerId;
      return Scaffold(
        backgroundColor: _background,
        appBar: AppBar(
          backgroundColor: const Color(0xffeff6ff),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 68,
          leadingWidth: 63,
          titleSpacing: 0,
          leading: Center(
            child: Material(
              shape: const CircleBorder(
                side: BorderSide(color: Colors.white, width: 1.4),
              ),
              elevation: 2,
              shadowColor: const Color(0x50143DF4),
              color: const Color(0xffF9FCFF),
              child: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.maybePop(context),
                icon: const Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 21,
                  color: _navy,
                ),
              ),
            ),
          ),
          title: Row(
            children: [
              ChatCardAvatar(url: _photo(profile), size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: _font(17, weight: FontWeight.w700),
                ),
              ),
            ],
          ),
          actions: [
            if (_access?.allowed == true)
              Padding(
                padding: const EdgeInsets.only(right: 2),
                child: Material(
                  color: Colors.white,
                  shape: const StadiumBorder(),
                  elevation: 2,
                  shadowColor: const Color(0x50143DF4),
                  child: PopupMenuButton<bool>(
                    enabled: id != null && other != null,
                    tooltip: 'Call options',
                    position: PopupMenuPosition.under,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(19),
                    ),
                    color: Colors.white,
                    onSelected: (video) {
                      FocusScope.of(context).unfocus();
                      startLoopCall(context, id!, other!, name, video);
                    },
                    itemBuilder: (_) => [
                      for (final video in [false, true])
                        PopupMenuItem(
                          value: video,
                          child: Row(
                            children: [
                              Icon(
                                video
                                    ? Icons.videocam_outlined
                                    : Icons.call_outlined,
                                color: _blue,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                video ? 'Video call' : 'Voice call',
                                style: _font(15),
                              ),
                            ],
                          ),
                        ),
                    ],
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(14, 12, 9, 12),
                      child: Row(
                        children: [
                          Icon(Icons.call_outlined, color: _blue, size: 24),
                          Icon(
                            Icons.keyboard_arrow_down_rounded,
                            size: 19,
                            color: _blue,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            if (id != null && other != null && _access != null)
              PopupMenuButton<String>(
                tooltip: 'Chat options',
                icon: const Icon(Icons.more_vert_rounded, color: _navy),
                position: PopupMenuPosition.under,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                onSelected: (_) => _block(name),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'block',
                    child: Row(
                      children: [
                        Icon(
                          _access!.mine
                              ? Icons.lock_open_rounded
                              : Icons.block_rounded,
                          color: _access!.mine
                              ? _blue
                              : const Color(0xffda2449),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          _access!.mine ? 'Unblock user' : 'Block user',
                          style: _font(15),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: error != null && _access?.allowed == false && id == null
              ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                _access!.mine
                    ? 'Unblock this account in Messages → Settings → Blocked users first.'
                    : 'Messaging and calls are unavailable.',
                textAlign: TextAlign.center,
                style: _font(15),
              ),
            ),
          )
              : error != null
              ? Center(
            child: TextButton(
              onPressed: () {
                setState(() => error = null);
                initialize();
              },
              child: const Text('Unable to open chat. Retry'),
            ),
          )
              : id == null
              ? const Center(child: CustomLoader(size: 100))
              : Column(
            children: [
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  key: ValueKey(_after),
                  stream: stream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError)
                      return Center(
                        child: TextButton(
                          onPressed: () => setState(
                                () => stream = widget.service.messages(
                              id!,
                              limit,
                              after: _after,
                            ),
                          ),
                          child: const Text(
                            'Unable to load messages. Retry',
                          ),
                        ),
                      );
                    if (!snapshot.hasData)
                      return const Center(child: CustomLoader(size: 80));
                    final docs = snapshot.data!.docs;
                    _visibleMessages = docs;
                    if (docs.isEmpty)
                      return Center(
                        child: Text(
                          'Start the conversation',
                          style: _font(15, color: _muted),
                        ),
                      );
                    if (_access?.allowed == true &&
                        receivedId != docs.first.id &&
                        docs.first.data()['createdAt'] is Timestamp) {
                      receivedId = docs.first.id;
                      _received(widget.service, id!, docs.first);
                    }
                    _markVisibleRead(docs);
                    return ListView.builder(
                      keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                      controller: _messageScroll,
                      reverse: true,
                      padding: const EdgeInsets.all(14),
                      itemCount:
                      docs.length + (docs.length == limit ? 1 : 0),
                      itemBuilder: (context, i) {
                        if (i == docs.length)
                          return TextButton(
                            onPressed: () => setState(() {
                              limit += 50;
                              stream = widget.service.messages(
                                id!,
                                limit,
                                after: _after,
                              );
                            }),
                            child: const Text('Load older messages'),
                          );
                        final doc = docs[i];
                        final mine =
                            doc.data()['senderId'] == widget.service.uid;
                        final stamp = doc.data()['createdAt'];
                        final previous = i + 1 < docs.length
                            ? docs[i + 1].data()['createdAt']
                            : null;
                        final date = stamp is Timestamp
                            ? stamp.toDate().toLocal()
                            : null;
                        final showDay =
                            date != null &&
                                (previous is! Timestamp ||
                                    !DateUtils.isSameDay(
                                      previous.toDate().toLocal(),
                                      date,
                                    ));
                        return Column(
                          key: ValueKey(doc.id),
                          children: [
                            if (showDay)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                child: Text(
                                  DateUtils.isSameDay(
                                    date,
                                    DateTime.now(),
                                  )
                                      ? 'Today'
                                      : MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(date),
                                  style: _font(12, color: _muted),
                                ),
                              ),
                            MessageBubble(
                              service: widget.service,
                              doc: doc,
                              mine: mine,
                              status: mine
                                  ? _receipt(doc, profile)
                                  : ChatMessageStatus.none,
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
              if (_access?.allowed != true)
                _restricted(name)
              else
                ChatComposer(
                  service: widget.service,
                  chat: id!,
                  controller: controller,
                  onSent: () {
                    if (_messageScroll.hasClients)
                      _messageScroll.jumpTo(0);
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}
