import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/messaging/custom_chat_card.dart';

import '../../shared/widgets/custom_loader.dart';
import '../../shared/widgets/custom_app_bar.dart';
import '../listings/listing_model.dart';
import 'chat_service.dart';

const _blue = Color(0xFF143DF4);
const _navy = Color(0xFF10143D);
const _muted = Color(0xFF52617D);
const _background = AppbarWidget.background;
const _logo = 'assets/images/infinity_logo.png';

TextStyle _font(double size, {Color color = _navy, FontWeight weight = FontWeight.w500}) =>
    GoogleFonts.ibmPlexSans(fontSize: size, color: color, fontWeight: weight);

String _name(Map<String, dynamic>? profile) {
  final name = profile?['name']?.toString().trim() ?? '';
  return name.isEmpty ? 'LostLoop user' : name;
}
String? _photo(Map<String, dynamic>? profile) => profile?['photoURL']?.toString();

Future<void> openListingChat(BuildContext context, ListingModel listing) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid == listing.ownerId || listing.status != 'active') {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You cannot contact this listing.')));
    return;
  }
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatRoom(
    service: ChatService(uid), title: 'LostLoop user', listing: listing,
    otherUserId: listing.ownerId,
  )));
}

enum _InboxFilter { all, unread, archived }

class ChatInbox extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onOpenNotifications;
  const ChatInbox({super.key, this.embedded = false, this.onOpenProfile, this.onOpenNotifications});
  @override
  State<ChatInbox> createState() => _ChatInboxState();
}

class _ChatInboxState extends State<ChatInbox> {
  final _searchController = TextEditingController();
  final Map<String, Map<String, dynamic>> _conversations = {};
  final Map<String, Map<String, dynamic>> _profiles = {};
  final Map<String, QueryDocumentSnapshot<Map<String, dynamic>>> _latest = {};
  final Map<String, StreamSubscription<QuerySnapshot<Map<String, dynamic>>>> _messageSubscriptions = {};
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>> _profileSubscriptions = {};
  final Set<String> _previewErrors = {};
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _inboxSubscription;
  ChatService? _service;
  ChatInboxPreferences? _preferences;
  bool _loading = true;
  bool _failed = false;
  bool _localError = false;
  bool _archiveBusy = false;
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
    _service = ChatService(uid);
    _preferences = ChatInboxPreferences.forUser(uid)..addListener(_preferencesChanged);
    unawaited(_loadPreferences());
    _listenInbox();
  }

  void _preferencesChanged() { if (mounted) setState(() {}); }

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
    _inboxSubscription = service.inbox().listen(_syncConversations, onError: (Object error) {
      if (mounted) setState(() { _failed = true; _loading = false; });
    });
  }

  void _syncConversations(QuerySnapshot<Map<String, dynamic>> snapshot) {
    if (!mounted) return;
    final service = _service!;
    final next = {for (final doc in snapshot.docs) doc.id: doc.data()};
    final peerIds = next.values.map(service.otherParticipant).whereType<String>().toSet();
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
      _conversations..clear()..addAll(next);
      _loading = false;
      _failed = false;
    });
    // One latest-message listener per conversation; one profile per other account.
    for (final id in next.keys) {
      if (_messageSubscriptions.containsKey(id)) continue;
      _messageSubscriptions[id] = service.messages(id, 1).listen((messages) {
        if (!mounted || !_conversations.containsKey(id)) return;
        setState(() {
          _previewErrors.remove(id);
          if (messages.docs.isEmpty) { _latest.remove(id); }
          else { _latest[id] = messages.docs.first; }
        });
      }, onError: (Object error) {
        if (mounted && _conversations.containsKey(id)) setState(() => _previewErrors.add(id));
      });
    }
    for (final uid in peerIds) {
      if (_profileSubscriptions.containsKey(uid)) continue;
      _profileSubscriptions[uid] = service.profile(uid).listen((profile) {
        if (!mounted || !_profileSubscriptions.containsKey(uid)) return;
        setState(() => _profiles[uid] = profile.data() ?? {});
      }, onError: (Object error) {
        // Missing or private user documents use a generic user name and icon.
        if (mounted && _profileSubscriptions.containsKey(uid)) setState(() => _profiles.remove(uid));
      });
    }
  }

  @override
  void dispose() {
    _inboxSubscription?.cancel();
    for (final sub in _messageSubscriptions.values) { sub.cancel(); }
    for (final sub in _profileSubscriptions.values) { sub.cancel(); }
    _preferences?.removeListener(_preferencesChanged);
    _searchController.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _peer(String id) {
    final peerId = _service!.otherParticipant(_conversations[id]!);
    return _profiles[peerId];
  }

  bool _unread(String id) {
    final prefs = _preferences;
    final message = _latest[id];
    if (prefs == null || !prefs.loaded || message == null || _previewErrors.contains(id)) return false;
    final data = message.data();
    return data['senderId'] != _service!.uid &&
        ChatInboxPreferences.timestampMicros(data['createdAt']) > prefs.readThrough(id);
  }

  int _sortTime(String id) {
    final last = ChatInboxPreferences.timestampMicros(_latest[id]?.data()['createdAt']);
    return last == 0 ? ChatInboxPreferences.timestampMicros(_conversations[id]?['createdAt']) : last;
  }

  List<String> _visibleChats() {
    final query = _query.trim().toLowerCase();
    final ids = _conversations.keys.where((id) {
      final archived = _preferences?.isArchived(id) ?? false;
      if (_filter == _InboxFilter.archived ? !archived : archived) return false;
      if (_filter == _InboxFilter.unread && !_unread(id)) return false;
      if (query.isEmpty) return true;
      final name = _name(_peer(id)).toLowerCase();
      final message = _latest[id]?.data()['text']?.toString().toLowerCase() ?? '';
      return name.contains(query) || message.contains(query);
    }).toList();
    ids.sort((a, b) { final order = _sortTime(b).compareTo(_sortTime(a)); return order != 0 ? order : a.compareTo(b); });
    return ids;
  }

  String _timeLabel(Object? raw) {
    if (raw is! Timestamp) return '';
    final date = raw.toDate().toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day == today) return MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date));
    if (day == DateTime(today.year, today.month, today.day - 1)) return 'Yesterday';
    return MaterialLocalizations.of(context).formatShortDate(date);
  }

  Future<void> _openChat(String id) async {
    FocusScope.of(context).unfocus();
    final data = _conversations[id]!;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatRoom(
      service: _service!, title: _name(_peer(id)), conversationId: id,
      otherUserId: _service!.otherParticipant(data),
    )));
  }

  Future<void> _archive(String id) async {
    if (_archiveBusy || _preferences == null) return;
    final archived = _preferences!.isArchived(id);
    final action = await showModalBottomSheet<bool>(context: context,
      backgroundColor: _background,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetContext) => SafeArea(child: ListTile(
        leading: Icon(archived ? Icons.unarchive_outlined : Icons.archive_outlined, color: _blue),
        title: Text(archived ? 'Unarchive conversation' : 'Archive conversation', style: _font(15)),
        onTap: () => Navigator.pop(sheetContext, true),
      )),
    );
    if (!mounted || action != true || _archiveBusy) return;
    _archiveBusy = true;
    try { await _preferences!.setArchived(id, !archived); }
    catch (_) { if (mounted) _notice('Unable to update archive. Try again.'); }
    finally { _archiveBusy = false; }
  }

  void _notice(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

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
          colors: [
            Color(0xFF397EFF),
            Color(0xFF143DF4),
            Color(0xFF071D9B),
          ],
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
      child: Row(children: [
        Expanded(child: Text('Messages',
            style: _font(23, weight: FontWeight.w700,color: Colors.white).copyWith(height: 1.15),
            maxLines: 1, overflow: TextOverflow.clip)),
        if (showCount) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFDCE9FC),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 1),
            ),
            child: Text('$count ${count == 1 ? 'chat' : 'chats'}',
                style: _font(12, color: const Color(0xFF405E91),
                    weight: FontWeight.w600)),
          ),
        ],
      ]),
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
        prefixIconConstraints: const BoxConstraints(minWidth: 45, minHeight: 40),
        suffixIcon: _query.isEmpty ? null : IconButton(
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
      _horizontalPadding + 4, 4, _horizontalPadding + 4, 0,
    ),
    child: Column(children: [
      _titleBar(count),
      const SizedBox(height: 13),
      _searchBar(),
    ]),
  );

  // Three independent pills, without a surrounding container.
  Widget _filterBar() => SizedBox(
    height: _filterHeight,
    child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _filterButton(_InboxFilter.all, 'All', Icons.chat_bubble_outline_rounded),
      const SizedBox(width: 9),
      _filterButton(_InboxFilter.unread, 'Unread', Icons.person_outline_rounded),
      const SizedBox(width: 9),
      _filterButton(_InboxFilter.archived, 'Archived', Icons.archive_outlined),
    ]),
  );

  Widget _filterButton(_InboxFilter filter, String label, IconData icon) {
    final selected = _filter == filter;
    final color = selected ? Colors.white : _navy;
    final showDot = filter == _InboxFilter.unread && _service != null &&
        _conversations.keys.any((id) => !(_preferences?.isArchived(id) ?? false) && _unread(id));
    final radius = BorderRadius.circular(_filterHeight / 2);
    return Expanded(
        child: Semantics(selected: selected, button: true, child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: selected ? BoxDecoration(
            borderRadius: radius,
            gradient: const LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF4A9FFF), Color(0xFF176BFA), Color(0xFF143DF4)],
              stops: [0, .43, 1],
            ),
            border: Border.all(color: const Color(0xDDFFFFFF), width: 1.2),
            boxShadow: const [BoxShadow(color: Color(0x504A9EFF), blurRadius: 8, offset: Offset(0, 4))],
          ) : _frosted(_filterHeight / 2),
          child: Material(color: Colors.transparent, child: InkWell(
            borderRadius: radius,
            onTap: () => setState(() => _filter = filter),
            child: Center(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7), child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(icon, size: 18, color: color), const SizedBox(width: 6),
                Text(label, style: _font(13, color: color, weight: FontWeight.w600)),
                if (showDot) ...[const SizedBox(width: 4), Container(width: 6, height: 6,
                    decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? Colors.white : _blue))],
              ]),
            ))),
          )),
        )));
  }

  Widget _conversationTile(String id) {
    final profile = _peer(id);
    final last = _latest[id];
    final data = last?.data();
    final mine = data?['senderId'] == _service!.uid;
    final unread = _unread(id);
    final text = data?['text']?.toString().trim() ?? '';
    final preview = _previewErrors.contains(id) ? 'Message preview unavailable' : text.isEmpty ? 'Start the conversation' : text;
    final time = _timeLabel(data?['createdAt'] ?? _conversations[id]?['createdAt']);
    // Firestore acknowledges our own writes. It does not currently provide
    // recipient delivery/read receipts, so never infer double ticks here.
    final status = !mine || last == null || text.isEmpty || _previewErrors.contains(id)
        ? ChatMessageStatus.none
        : last.metadata.hasPendingWrites
        ? ChatMessageStatus.pending
        : ChatMessageStatus.sent;
    return CustomChatCard(
      key: ValueKey(id),
      name: _name(profile),
      photoUrl: _photo(profile),
      message: preview,
      time: time,
      unread: unread,
      status: status,
      onTap: () => _openChat(id),
      onLongPress: () => _archive(id),
    );
  }

  Widget _emptyState(String label) => Padding(padding: const EdgeInsets.symmetric(vertical: 35, horizontal: 24), child: Column(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.chat_bubble_outline_rounded, color: _muted, size: 40), const SizedBox(height: 12), Text(label, textAlign: TextAlign.center, style: _font(14, color: _muted)),
  ]));

  // Simple AI button: a single gradient surface, no outer ring or orbit.
  Widget _aiButton() => Tooltip(message: 'LostLoop AI', child: Material(color: Colors.transparent, child: InkWell(
    onTap: () => _notice('LostLoop AI assistant is coming soon.'),
    borderRadius: BorderRadius.circular(_aiSize / 2),
    child: Ink(width: _aiSize, height: _aiSize, decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF143DF4), Color(0xFF007DF8), Color(0xFF00D5EE)], stops: [0, .5, 1]),
      boxShadow: const [BoxShadow(color: Color(0x504A9EFF), blurRadius: 14, offset: Offset(0, 6))],
    ), child: Center(child: Image.asset(_logo, width: 33, height: 29, fit: BoxFit.contain, color: Colors.white, colorBlendMode: BlendMode.srcIn))),
  )));

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    final clearance = widget.embedded ? MediaQuery.paddingOf(context).bottom : MediaQuery.viewPaddingOf(context).bottom;
    final ids = _service == null ? <String>[] : _visibleChats();
    return Scaffold(
      backgroundColor: _background,
      // Reuse the same original app bar as Home, Search and Profile.
      appBar: AppbarWidget(
        onProfilePressed: widget.onOpenProfile,
        onNotificationPressed: widget.onOpenNotifications ??
                () => _notice('Notifications will be available later.'),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(child: _header(ids.length)),
              SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.fromLTRB(23, 15, 23, 17),
                child: _filterBar(),
              )),
              if (_localError) SliverToBoxAdapter(child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
                child: Row(children: [Expanded(child: Text('Local inbox preferences unavailable.', style: _font(12, color: _muted))), TextButton(onPressed: _loadPreferences, child: const Text('Retry'))]),
              )),
              if (_service == null) SliverToBoxAdapter(child: _emptyState('Sign in to view your conversations.'))
              else if (_failed) SliverToBoxAdapter(child: Column(children: [
                _emptyState('Unable to load conversations.'),
                TextButton(onPressed: () { setState(() { _failed = false; _loading = true; }); _listenInbox(); }, child: const Text('Retry')),
              ]))
              else if (_loading) const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(25), child: CustomLoader(size: 80)))
                else if (ids.isEmpty) SliverToBoxAdapter(child: _emptyState(_query.isNotEmpty ? 'No matching conversations.' : _filter == _InboxFilter.archived ? 'No archived conversations.' : _filter == _InboxFilter.unread ? 'No unread conversations.' : 'Contact a listing owner to start a conversation.'))
                  else SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: _chatCardMargin),
                      // Each conversation has its own frosted card and a small gap.
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                              (context, index) => Padding(
                            key: ValueKey(ids[index]),
                            padding: EdgeInsets.only(
                              bottom: index == ids.length - 1 ? 0 : _chatCardGap,
                            ),
                            child: _conversationTile(ids[index]),
                          ),
                          childCount: ids.length,
                        ),
                      ),
                    ),
              SliverToBoxAdapter(child: SizedBox(height: keyboard ? 24 : clearance + _aiSize + 30)),
            ],
          ),
          if (!keyboard) Positioned(right: 23, bottom: clearance + 14, child: _aiButton()),
        ],
      ),
    );
  }
}

BoxDecoration _frosted(double radius) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFFF5FAFF), Color(0xFFE4EEFD), Color(0xFFDCE9FC)]),
  border: Border.all(color: const Color(0xEFFFFFFF), width: 1.1),
  boxShadow: const [BoxShadow(color: Color(0x3382A9E8), blurRadius: 7, offset: Offset(0, 3)), BoxShadow(color: Color(0x80FFFFFF), blurRadius: 4, offset: Offset(-1, -1))],
);

// Existing chat room functionality, now using the other account in its title.
class ChatRoom extends StatefulWidget {
  final ChatService service;
  final String title;
  final String? conversationId;
  final ListingModel? listing;
  final String? otherUserId;
  const ChatRoom({super.key, required this.service, required this.title, this.conversationId, this.listing, this.otherUserId});
  @override
  State<ChatRoom> createState() => _ChatRoomState();
}

class _ChatRoomState extends State<ChatRoom> {
  final controller = TextEditingController();
  final _messageScroll = ScrollController();
  List<QueryDocumentSnapshot<Map<String, dynamic>>> _visibleMessages = [];
  String? id;
  Object? error;
  bool sending = false;
  bool _initializing = false;
  int limit = 50;
  int _scheduledRead = 0;
  Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _profileStream;
  late final ChatInboxPreferences _prefs = ChatInboxPreferences.forUser(widget.service.uid);

  @override
  void initState() {
    super.initState();
    _messageScroll.addListener(_onMessageScroll);
    final other = widget.otherUserId ?? widget.listing?.ownerId;
    if (other != null) _profileStream = widget.service.profile(other);
    initialize();
  }

  Future<void> initialize() async {
    if (_initializing) return;
    _initializing = true;
    try {
      final value = widget.conversationId ?? await widget.service.open(widget.listing!);
      if (!mounted) return;
      setState(() { id = value; stream = widget.service.messages(value, limit); error = null; });
    } catch (e) { if (mounted) setState(() => error = e); }
    finally { _initializing = false; }
  }

  void _onMessageScroll() {
    if (mounted) _markVisibleRead(_visibleMessages);
  }

  bool get _atNewest => !_messageScroll.hasClients || _messageScroll.position.pixels <= 24;

  void _markVisibleRead(List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    if (id == null || docs.isEmpty || !_atNewest || ModalRoute.of(context)?.isCurrent != true ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) return;
    final time = ChatInboxPreferences.timestampMicros(docs.first.data()['createdAt']);
    if (time <= _scheduledRead) return;
    _scheduledRead = time;
    final chatId = id!;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || !_atNewest || ModalRoute.of(context)?.isCurrent != true || WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) { if (_scheduledRead == time) _scheduledRead = 0; return; }
      try { await _prefs.markRead(chatId, time); }
      catch (e) { debugPrint('Unable to store local read state: $e'); if (_scheduledRead == time) _scheduledRead = 0; }
    });
  }

  Future<void> send() async {
    final text = controller.text.trim();
    if (sending || id == null || text.isEmpty) return;
    setState(() => sending = true);
    controller.clear();
    try { await widget.service.send(id!, text); }
    catch (_) { if (mounted) { if (controller.text.isEmpty) controller.text = text; ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Message failed. Please retry.'))); } }
    finally { if (mounted) setState(() => sending = false); }
  }

  @override
  void dispose() { _messageScroll.removeListener(_onMessageScroll); _messageScroll.dispose(); controller.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: _background,
    appBar: AppBar(backgroundColor: _blue, foregroundColor: Colors.white, title: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: _profileStream,
      builder: (context, snapshot) => Row(children: [
        ChatCardAvatar(url: _photo(snapshot.data?.data()), size: 38), const SizedBox(width: 10),
        Expanded(child: Text(snapshot.hasData && snapshot.data!.exists ? _name(snapshot.data!.data()) : widget.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: _font(17, color: Colors.white, weight: FontWeight.w600))),
      ]),
    )),
    body: SafeArea(child: error != null ? Center(child: TextButton(onPressed: () { setState(() => error = null); initialize(); }, child: const Text('Unable to open chat. Retry'))) : id == null ? const Center(child: CustomLoader(size:100)) : Column(children: [
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: stream, builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(() => stream = widget.service.messages(id!, limit)), child: const Text('Unable to load messages. Retry')));
        if (!snapshot.hasData) return const Center(child: CustomLoader(size:100));
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('Start the conversation.'));
        _visibleMessages = docs;
        _markVisibleRead(docs);
        return ListView.builder(controller: _messageScroll, reverse: true, padding: const EdgeInsets.all(12), itemCount: docs.length + (docs.length == limit ? 1 : 0), itemBuilder: (context, i) {
          if (i == docs.length) return TextButton(onPressed: () => setState(() { limit += 50; stream = widget.service.messages(id!, limit); }), child: const Text('Load older messages'));
          final data = docs[i].data(); final mine = data['senderId'] == widget.service.uid;
          final rawTime = data['createdAt']; final time = rawTime is Timestamp ? rawTime.toDate().toLocal() : null;
          return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76), margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: mine ? _blue : const Color(0xFFF5FAFF), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(data['text']?.toString() ?? '', style: TextStyle(color: mine ? Colors.white : Colors.black87)), Text(docs[i].metadata.hasPendingWrites ? 'Pending' : time == null ? '' : '${time.hour.toString().padLeft(2,'0')}:${time.minute.toString().padLeft(2,'0')}', style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : Colors.black54))])));
        });
      })),
      Padding(padding: const EdgeInsets.all(12), child: Row(children: [Expanded(child: TextField(controller: controller, enabled: !sending, maxLength: 2000, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write a message', counterText: '', border: OutlineInputBorder()))), IconButton(onPressed: sending ? null : send, icon: sending ? const SizedBox(width: 20,height:20,child:CustomLoader(size:20)) : const Icon(Icons.send, color: _blue)) ])),
    ])),
  );
}
