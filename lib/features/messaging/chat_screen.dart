import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../listings/listing_model.dart';
import 'chat_service.dart';

Future<void> openListingChat(BuildContext context, ListingModel listing) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null || uid == listing.ownerId || listing.status != 'active') {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You cannot contact this listing.')));
    return;
  }
  // Open immediately; the screen owns the asynchronous initialization.
  await Navigator.of(context).push(MaterialPageRoute(builder: (_) => ChatRoom(service: ChatService(uid), title: listing.title, listing: listing)));
}

class ChatInbox extends StatefulWidget {
  const ChatInbox({super.key});
  @override
  State<ChatInbox> createState() => _ChatInboxState();
}
class _ChatInboxState extends State<ChatInbox> {
  late final ChatService service = ChatService(FirebaseAuth.instance.currentUser!.uid);
  late final stream = service.inbox();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Messages'), automaticallyImplyLeading: false),
    body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: stream, builder: (context, snapshot) {
      if (snapshot.hasError) return const Center(child: Text('Unable to load conversations.'));
      if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
      final docs = snapshot.data!.docs.toList()..sort((a,b) {
        final x = (a.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
        final y = (b.data()['createdAt'] as Timestamp?)?.millisecondsSinceEpoch ?? 0;
        return y.compareTo(x);
      });
      if (docs.isEmpty) return const Center(child: Text('Contact a listing owner to start a conversation.'));
      return ListView.builder(itemCount: docs.length, itemBuilder: (context, i) {
        final doc = docs[i]; final data = doc.data();
        final title = data['listingTitle'] as String;
        return ListTile(leading: const CircleAvatar(child: Icon(Icons.chat_bubble_outline)), title: Text(title), subtitle: Text(data['ownerId'] == service.uid ? 'Interested user • ${data['requesterId'].toString().split('').take(6).join()}' : 'Listing owner'), trailing: const Icon(Icons.chevron_right), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ChatRoom(service: service, title: title, conversationId: doc.id))));
      });
    }),
  );
}

class ChatRoom extends StatefulWidget {
  final ChatService service;
  final String title;
  final String? conversationId;
  final ListingModel? listing;
  const ChatRoom({super.key, required this.service, required this.title, this.conversationId, this.listing});
  @override
  State<ChatRoom> createState() => _ChatRoomState();
}
class _ChatRoomState extends State<ChatRoom> {
  final controller = TextEditingController();
  String? id;
  Object? error;
  bool sending = false;
  int limit = 50;
  Stream<QuerySnapshot<Map<String, dynamic>>>? stream;
  @override
  void initState() { super.initState(); initialize(); }
  Future<void> initialize() async {
    try {
      final value = widget.conversationId ?? await widget.service.open(widget.listing!);
      if (!mounted) return;
      setState(() { id = value; stream = widget.service.messages(value, limit); error = null; });
    } catch (e) { if (mounted) setState(() => error = e); }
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
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(widget.title), backgroundColor: const Color(0xFF143DF4), foregroundColor: Colors.white),
    body: SafeArea(child: error != null ? Center(child: TextButton(onPressed: () { setState(() => error = null); initialize(); }, child: const Text('Unable to open chat. Retry'))) : id == null ? const Center(child: CircularProgressIndicator()) : Column(children: [
      Expanded(child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(stream: stream, builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: TextButton(onPressed: () => setState(() => stream = widget.service.messages(id!, limit)), child: const Text('Unable to load messages. Retry')));
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('Start the conversation.'));
        return ListView.builder(reverse: true, padding: const EdgeInsets.all(12), itemCount: docs.length + (docs.length == limit ? 1 : 0), itemBuilder: (context, i) {
          if (i == docs.length) return TextButton(onPressed: () => setState(() { limit += 50; stream = widget.service.messages(id!, limit); }), child: const Text('Load older messages'));
          final data = docs[i].data(); final mine = data['senderId'] == widget.service.uid;
          final time = (data['createdAt'] as Timestamp?)?.toDate().toLocal();
          return Align(alignment: mine ? Alignment.centerRight : Alignment.centerLeft, child: Container(constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .76), margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: mine ? const Color(0xFF143DF4) : const Color(0xFFECEEFF), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(data['text'] as String, style: TextStyle(color: mine ? Colors.white : Colors.black87)), Text(docs[i].metadata.hasPendingWrites ? 'Pending' : time == null ? '' : '${time.hour.toString().padLeft(2,'0')}:${time.minute.toString().padLeft(2,'0')}', style: TextStyle(fontSize: 10, color: mine ? Colors.white70 : Colors.black54))])));
        });
      })),
      Padding(padding: const EdgeInsets.all(12), child: Row(children: [Expanded(child: TextField(controller: controller, enabled: !sending, maxLength: 2000, minLines: 1, maxLines: 4, decoration: const InputDecoration(hintText: 'Write a message…', counterText: '', border: OutlineInputBorder()))), IconButton(onPressed: sending ? null : send, icon: sending ? const SizedBox(width: 20,height:20,child:CircularProgressIndicator(strokeWidth:2)) : const Icon(Icons.send, color: Color(0xFF143DF4))) ])),
    ])),
  );
}
