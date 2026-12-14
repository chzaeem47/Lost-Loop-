import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:semes_project/features/messaging/chat_screen.dart';
import 'recent_search_service.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../listings/listing_model.dart';
import '../listings/listing_details/listing_details_screen.dart';
import '../listings/services/item_card.dart';
import 'search_service.dart';
import 'search_filters.dart';

class SearchScreen extends StatefulWidget {
  final bool embedded;
  final ValueNotifier<int>? activeTab;
  final String initialQuery;
  final String? initialCategory;
  const SearchScreen({super.key, this.initialQuery = '', this.initialCategory, this.embedded = false, this.activeTab});
  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const navy = Color(0xFF07076C);
  static const blue = Color(0xFF143DF4);
  static const categories = ['Electronics', 'Bags', 'Wallets', 'Keys', 'Documents', 'Clothing', 'Accessories', 'Books', 'Other'];
  final service = SearchService();
  late final TextEditingController controller;
  late Stream<List<ListingModel>> stream;
  late String query;
  String? type;
  String? category;
  DateTimeRange? dates;
  Timer? debounce;
  final history = RecentSearchService.instance;
  List<String> recent = [];
  bool historyBusy = false;
  String? historyError;
  late final StreamSubscription<User?> authSubscription;
  String? historyUid;

  void onTabChanged() {
    if (widget.activeTab?.value == 1 && !historyBusy) unawaited(refreshHistory());
  }

  Future<void> refreshHistory() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (!mounted) return;
    setState(() { historyUid = uid; recent = []; historyError = null; historyBusy = uid != null; });
    if (uid == null) return;
    try {
      final values = await history.load(uid);
      if (mounted && historyUid == uid) setState(() => recent = values);
    } catch (_) {
      if (mounted && historyUid == uid) setState(() => historyError = 'Unable to load recent searches');
    } finally {
      if (mounted && historyUid == uid) setState(() => historyBusy = false);
    }
  }

  Future<void> changeHistory(Future<void> Function(String) operation) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || historyBusy) return;
    setState(() { historyBusy = true; historyError = null; });
    try {
      await operation(uid);
      final values = await history.load(uid);
      if (mounted && historyUid == uid) setState(() => recent = values);
    } catch (_) {
      if (mounted && historyUid == uid) setState(() => historyError = 'Unable to update recent searches');
    } finally {
      if (mounted && historyUid == uid) setState(() => historyBusy = false);
    }
  }

  void submitQuery(String value) {
    debounce?.cancel();
    setState(() => query = value);
    FocusScope.of(context).unfocus();
    unawaited(changeHistory((uid) => history.save(uid, value, service.normalizeText(value))));
  }

  Widget buildHistory() {
    if (historyError != null) {
      return Row(children: [Expanded(child: Text(historyError!)), TextButton(onPressed: historyBusy ? null : refreshHistory, child: const Text('Retry'))]);
    }
    if (recent.isEmpty) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Expanded(child: Text('Recent searches', style: TextStyle(fontWeight: FontWeight.bold))), TextButton(onPressed: historyBusy ? null : () => changeHistory(history.clear), child: const Text('Clear all'))]),
      SizedBox(height: 48, child: ListView.separated(scrollDirection: Axis.horizontal, itemCount: recent.length, separatorBuilder: (_, __) => const SizedBox(width: 8), itemBuilder: (context, index) {
        final value = recent[index];
        return InputChip(label: Text(value, overflow: TextOverflow.ellipsis), avatar: const Icon(Icons.history, size: 18), onPressed: historyBusy ? null : () { controller.text = value; submitQuery(value); }, onDeleted: historyBusy ? null : () => changeHistory((uid) => history.remove(uid, value)), deleteButtonTooltipMessage: 'Remove search');
      })),
    ]));
  }

  @override
  void initState() {
    super.initState();
    query = widget.initialQuery;
    controller = TextEditingController(text: query);
    category = widget.initialCategory;
    stream = service.watchActiveListings();
    widget.activeTab?.addListener(onTabChanged);
    authSubscription = FirebaseAuth.instance.authStateChanges().listen((_) => refreshHistory());
  }

  void changeQuery(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => query = value);
    });
  }

  void clear() {
    debounce?.cancel();
    controller.clear();
    setState(() { query = ''; type = null; category = null; dates = null; });
  }

  Future<void> pickDates() async {
    final now = DateTime.now();
    final result = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: now, initialDateRange: dates);
    if (mounted && result != null) setState(() => dates = result);
  }

  String formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

  @override
  void dispose() {
    debounce?.cancel();
    widget.activeTab?.removeListener(onTabChanged);
    authSubscription.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(automaticallyImplyLeading: !widget.embedded, backgroundColor: navy, foregroundColor: Colors.white, title: Text('Search Items', style: GoogleFonts.tinos(fontWeight: FontWeight.bold))),
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 16, 16, 8), child: TextField(
          controller: controller, onChanged: changeQuery,
          textInputAction: TextInputAction.search,
          onSubmitted: submitQuery,
          decoration: InputDecoration(hintText: 'Search lost or found items', prefixIcon: const Icon(Icons.search, color: blue), suffixIcon: IconButton(icon: const Icon(Icons.clear), onPressed: () { debounce?.cancel(); controller.clear(); setState(() => query = ''); }), border: OutlineInputBorder(borderRadius: BorderRadius.circular(30))),
        )),
        if (controller.text.trim().isEmpty) buildHistory(),
        Wrap(spacing: 8, children: [
          for (final value in ['all', 'lost', 'found']) ChoiceChip(label: Text(value == 'all' ? 'All Items' : value == 'lost' ? 'Lost' : 'Found'), selected: (type ?? 'all') == value, onSelected: (_) => setState(() => type = value == 'all' ? null : value)),
        ]),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: DropdownButtonFormField<String>(
          value: category ?? 'all', isExpanded: true,
          decoration: const InputDecoration(labelText: 'Category'),
          items: [const DropdownMenuItem(value: 'all', child: Text('All Categories')), for (final c in categories) DropdownMenuItem(value: c, child: Text(c))],
          onChanged: (value) => setState(() => category = value == 'all' ? null : value),
        )),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Row(children: [
          Expanded(child: TextButton.icon(onPressed: pickDates, icon: const Icon(Icons.date_range), label: Text(dates == null ? 'Incident date' : '${formatDate(dates!.start)} – ${formatDate(dates!.end)}'))),
          if (dates != null) IconButton(onPressed: () => setState(() => dates = null), icon: const Icon(Icons.close)),
          TextButton(onPressed: clear, child: const Text('Reset')),
        ])),
        Expanded(child: StreamBuilder<List<ListingModel>>(
          stream: stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Unable to load listings'), TextButton(onPressed: () => setState(() => stream = service.watchActiveListings()), child: const Text('Retry'))]));
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator(color: blue));
            final results = service.searchListings(listings: snapshot.data!, query: query, filters: SearchFilters(type: type, category: category, startDate: dates?.start, endDate: dates?.end));
            if (results.isEmpty) return const Center(child: Text('No matching items found.'));
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8), child: Text('${results.length} matching items')),
              Expanded(child: ListView.separated(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), itemCount: results.length, separatorBuilder: (_, __) => const SizedBox(height: 14), itemBuilder: (context, index) {
                final item = results[index];
                return ItemCard(key: ValueKey(item.id), title: item.title, subtitle: item.description, location: item.location, date: formatDate(item.incidentDate), imagePath: item.imageUrls.isEmpty ? '' : item.imageUrls.first, status: item.type == 'lost' ? 'Missing' : 'Found', isLost: item.type == 'lost', onMessageTap: () => openListingChat(context, item), onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetails(listing: item))));
              })),
            ]);
          },
        )),
      ])),
    );
  }
}
