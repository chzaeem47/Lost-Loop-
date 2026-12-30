import 'package:semes_project/features/listings/create_listing/listing_draft.dart' show listingCategories;
import 'package:semes_project/shared/loop_touch.dart';
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:semes_project/features/messaging/chat_screen.dart';
import 'package:semes_project/shared/widgets/custom_app_bar.dart';
import '../../shared/widgets/custom_loader.dart';
import '../listings/listing_model.dart';
import '../listings/listing_details/listing_details_screen.dart';
import '../listings/services/item_card.dart';
import 'recent_search_service.dart';
import 'search_service.dart';
import 'search_filters.dart';
import 'package:semes_project/shared/widgets/custom_dropdown.dart';
import 'package:semes_project/shared/widgets/custom_search_bar.dart';

class SearchScreen extends StatefulWidget {
  final bool embedded;
  final ValueNotifier<int>? activeTab;
  final String initialQuery;
  final String? initialCategory;

  const SearchScreen({
    super.key,
    this.initialQuery = '',
    this.initialCategory,
    this.embedded = false,
    this.activeTab,
  });

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  static const navy = Color(0xFF10143D);
  static const blue = Color(0xFF143DF4);
  static const muted = Color(0xFF52617D);
  static const categories = listingCategories;

  static const double _horizontalPadding = 16;
  static const double _filterHeight = 46;
  static const double _controlHeight = 44;
  static const double _sectionGap = 14;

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
  int _historyRequest = 0;

  @override
  void initState() {
    super.initState();
    query = widget.initialQuery;
    controller = TextEditingController(text: query);
    category = widget.initialCategory;
    stream = service.watchActiveListings();
    widget.activeTab?.addListener(onTabChanged);
    authSubscription = FirebaseAuth.instance.authStateChanges().listen((_) {
      unawaited(refreshHistory());
    });
  }

  @override
  void didUpdateWidget(covariant SearchScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeTab != widget.activeTab) {
      oldWidget.activeTab?.removeListener(onTabChanged);
      widget.activeTab?.addListener(onTabChanged);
    }
  }

  @override
  void dispose() {
    debounce?.cancel();
    widget.activeTab?.removeListener(onTabChanged);
    authSubscription.cancel();
    controller.dispose();
    super.dispose();
  }

  // Existing search history, scoped to the signed-in user.
  void onTabChanged() {
    if (widget.activeTab?.value == 1 && !historyBusy) {
      unawaited(refreshHistory());
    }
  }

  bool _isCurrentHistory(String uid, int request) =>
      mounted &&
      historyUid == uid &&
      _historyRequest == request &&
      FirebaseAuth.instance.currentUser?.uid == uid;

  Future<void> refreshHistory() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (!mounted) return;
    final request = ++_historyRequest;
    setState(() {
      if (historyUid != uid) recent = [];
      historyUid = uid;
      historyError = null;
      historyBusy = uid != null;
    });
    if (uid == null) return;
    try {
      final values = await history.load(uid);
      if (_isCurrentHistory(uid, request)) setState(() => recent = values);
    } catch (_) {
      if (_isCurrentHistory(uid, request)) {
        setState(() => historyError = 'Unable to load recent searches');
      }
    } finally {
      if (_isCurrentHistory(uid, request)) setState(() => historyBusy = false);
    }
  }

  Future<void> changeHistory(Future<void> Function(String) operation) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || historyBusy || !mounted) return;
    final request = ++_historyRequest;
    setState(() {
      if (historyUid != uid) recent = [];
      historyUid = uid;
      historyBusy = true;
      historyError = null;
    });
    try {
      await operation(uid);
      final values = await history.load(uid);
      if (_isCurrentHistory(uid, request)) setState(() => recent = values);
    } catch (_) {
      if (_isCurrentHistory(uid, request)) {
        setState(() => historyError = 'Unable to update recent searches');
      }
    } finally {
      if (_isCurrentHistory(uid, request)) setState(() => historyBusy = false);
    }
  }

  void submitQuery(String value) {
    debounce?.cancel();
    setState(() => query = value);
    FocusScope.of(context).unfocus();
    unawaited(changeHistory((uid) => history.save(uid, value, service.normalizeText(value))));
  }

  void changeQuery(String value) {
    debounce?.cancel();
    // Update visibility of recent searches immediately, but debounce matching.
    setState(() {});
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => query = value);
    });
  }

  void clearQuery() {
    debounce?.cancel();
    controller.clear();
    setState(() => query = '');
  }

  // Retains the original Reset behavior: query and all filters are cleared.
  void clear() {
    debounce?.cancel();
    controller.clear();
    FocusScope.of(context).unfocus();
    setState(() {
      query = '';
      type = null;
      category = null;
      dates = null;
    });
  }

  Future<void> pickDates() async {
    FocusScope.of(context).unfocus();
    final now = DateTime.now();
    final result = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: dates,
      builder: (context, child) {
        final theme = Theme.of(context);
        return Theme(
          data: theme.copyWith(
            colorScheme: theme.colorScheme.copyWith(
              primary: blue,
              onPrimary: Colors.white,
              surface: AppbarWidget.background,
              onSurface: navy,
            ),
          ),
          child: child!,
        );
      },
    );
    if (mounted && result != null) setState(() => dates = result);
  }

  String formatDate(DateTime date) => '${date.day}/${date.month}/${date.year}';

  TextStyle _font(double size, {Color color = navy, FontWeight weight = FontWeight.w500}) =>
      GoogleFonts.ibmPlexSans(fontSize: size, color: color, fontWeight: weight);

  // The same frosted surface is used for the search bar, chips and filters.
  BoxDecoration _frosted(double radius, {bool raised = true}) => BoxDecoration(
    borderRadius: BorderRadius.circular(radius),
    gradient: const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFF8FAFF), Color(0xFFEAF3FE), Color(0xFFDCE9FC)],
      stops: [0, .5, 1],
    ),
    border: Border.all(color: const Color(0xEFFFFFFF), width: 1.1),
    boxShadow: raised
        ? const [
            BoxShadow(color: Color(0x4082A9E8), blurRadius: 8, offset: Offset(0, 4)),
            BoxShadow(color: Color(0x90FFFFFF), blurRadius: 5, offset: Offset(-2, -2)),
          ]
        : null,
  );

  Widget _buildTitle() => Row(
    children: [
      if (!widget.embedded && Navigator.canPop(context)) ...[
        IconButton(
          tooltip: 'Back',
          enableFeedback: false,
          onPressed: LoopTouch.bind(Cue.nav, () => Navigator.maybePop(context)),
          icon: const Icon(Icons.arrow_back_rounded, color: navy),
        ),
        const SizedBox(width: 0),
      ],
    ],
  );

  // Reuse the exact same search bar as Home (including its 3D artwork).
  Widget _buildSearchField() => Center(
    child: CustomSearchBar(
      controller: controller,
      onChanged: (value) {
        if (value.isEmpty) {
          clearQuery();
        } else {
          changeQuery(value);
        }
      },
      onSubmitted: submitQuery,
    ),
  );

  Widget buildHistory() {
    if (historyError != null) {
      return Row(
        children: [
          Expanded(
            child: Text(historyError!, style: _font(12, color: muted)),
          ),
          TextButton(
            style: const ButtonStyle(enableFeedback: false),
            onPressed: LoopTouch.bind(Cue.tap, historyBusy ? null : refreshHistory),
            child: const Text('Retry'),
          ),
        ],
      );
    }
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Recent searches', style: _font(14, weight: FontWeight.w700)),
            ),
            TextButton(
              onPressed: LoopTouch.bind(
                Cue.danger,
                historyBusy ? null : () => changeHistory(history.clear),
              ),
              style: TextButton.styleFrom(
                foregroundColor: blue,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ).copyWith(enableFeedback: false),
              child: Text(
                'Clear all',
                style: _font(13, color: blue, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 40,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(2, 2, 4, 6),
            clipBehavior: Clip.hardEdge,
            itemCount: recent.length,
            separatorBuilder: (_, __) => const SizedBox(width: 9),
            itemBuilder: (context, index) => _historyChip(recent[index]),
          ),
        ),
        const SizedBox(height: 9),
      ],
    );
  }

  Widget _historyChip(String value) => Tooltip(
    message: value,
    child: Container(
      constraints: const BoxConstraints(maxWidth: 205),
      decoration: _frosted(20),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                enableFeedback: false,
                onTap: LoopTouch.bind(
                  Cue.select,
                  historyBusy
                      ? null
                      : () {
                          controller.text = value;
                          controller.selection = TextSelection.collapsed(offset: value.length);
                          submitQuery(value);
                        },
                ),
                child: Padding(
                  padding: const EdgeInsets.only(left: 10, right: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.history_rounded, size: 16, color: navy),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          value,
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: _font(12, weight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 32,
              height: 32,
              child: IconButton(
                padding: EdgeInsets.zero,
                tooltip: 'Remove search',
                icon: const Icon(Icons.close_rounded, size: 16, color: navy),
                enableFeedback: false,
                onPressed: LoopTouch.bind(
                  Cue.danger,
                  historyBusy ? null : () => changeHistory((uid) => history.remove(uid, value)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  // Single frosted outer surface with one glossy selected segment.
  Widget _buildTypeFilter() => Container(
    height: _filterHeight,
    padding: const EdgeInsets.all(3),
    decoration: _frosted(_filterHeight / 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _filterOption('all', 'All', Icons.grid_view_rounded),
        const SizedBox(width: 3),
        _filterOption('lost', 'Lost', Icons.search_rounded),
        const SizedBox(width: 3),
        _filterOption('found', 'Found', Icons.check_circle_outline_rounded),
      ],
    ),
  );

  Widget _filterOption(String value, String label, IconData icon) {
    final selected = (type ?? 'all') == value;
    final color = selected ? Colors.white : navy;
    final radius = BorderRadius.circular(_filterHeight / 2);
    return Expanded(
      child: Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: selected
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF53B5FF),
                      Color(0xFF197CF9),
                      Color(0xFF143DF4),
                      Color(0xFF2380F9),
                    ],
                    stops: [0, .3, .75, 1],
                  )
                : null,
            border: Border.all(
              color: selected ? const Color(0xFF9BD6FF) : Colors.transparent,
              width: 1,
            ),
            boxShadow: selected
                ? const [BoxShadow(color: Color(0x554A9EFF), blurRadius: 5, offset: Offset(0, 2))]
                : null,
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              enableFeedback: false,
              onTap: LoopTouch.bind(
                Cue.select,
                () => setState(() => type = value == 'all' ? null : value),
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 19, color: color),
                        const SizedBox(width: 6),
                        Text(
                          label,
                          style: _font(14, color: color, weight: FontWeight.w600),
                        ),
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

  Widget _buildCategoryFilter() {
    final options = <String>{'all', ...categories, if (category != null) category!}.toList();
    return CustomDropdown<String>(
      value: category ?? 'all',
      items: options,
      labelBuilder: (value) => value == 'all' ? 'All Categories' : value,
      icon: Icons.layers_outlined,
      height: _controlHeight,
      width: null, // Fill the same available width as the other filters.
      menuWidth: 250,
      onChanged: (value) => setState(() => category = value == 'all' ? null : value),
    );
  }

  Widget _buildDateFilter() {
    final range = dates;
    final label = range == null
        ? 'Incident Date'
        : '${formatDate(range.start)} – ${formatDate(range.end)}';
    final radius = BorderRadius.circular(_controlHeight / 2);
    return Container(
      height: _controlHeight,
      decoration: _frosted(_controlHeight / 2),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: Row(
          children: [
            Expanded(
              child: Tooltip(
                message: label,
                child: InkWell(
                  borderRadius: radius,
                  enableFeedback: false,
                  onTap: LoopTouch.bind(Cue.select, pickDates),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 13, right: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today_outlined, color: navy, size: 20),
                        const SizedBox(width: 9),
                        Expanded(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              label,
                              maxLines: 1,
                              style: _font(14, weight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (range != null)
              SizedBox(
                width: 34,
                child: IconButton(
                  padding: EdgeInsets.zero,
                  tooltip: 'Clear incident date',
                  enableFeedback: false,
                  onPressed: LoopTouch.bind(Cue.tap, () => setState(() => dates = null)),
                  icon: const Icon(Icons.close_rounded, size: 17, color: muted),
                ),
              ),
            TextButton(
              onPressed: LoopTouch.bind(Cue.tap, clear),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                foregroundColor: blue,
                minimumSize: const Size(0, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ).copyWith(enableFeedback: false),
              child: Text(
                'Reset',
                style: _font(13, color: blue, weight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 2),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(_horizontalPadding, 4, _horizontalPadding, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildTitle(),
        // Leave room above the shared bar for its raised cartoon artwork.
        const SizedBox(height: 10),
        _buildSearchField(),
        const SizedBox(height: 10),
        if (controller.text.trim().isEmpty) buildHistory(),
        _buildTypeFilter(),
        const SizedBox(height: 10),
        _buildCategoryFilter(),
        const SizedBox(height: 9),
        _buildDateFilter(),
        const SizedBox(height: _sectionGap),
      ],
    ),
  );

  Widget _buildItem(ListingModel item) => ItemCard(
    key: ValueKey(item.id),
    listingId: item.id,
    title: item.title,
    subtitle: item.description,
    postedAt: item.createdAt,
    location: item.location,
    date: formatDate(item.incidentDate),
    imagePath: item.imageUrls.isEmpty ? '' : item.imageUrls.first,
    status: item.type == 'lost' ? 'Missing' : 'Found',
    isLost: item.type == 'lost',
    onMessageTap: () => openListingChat(context, item),
    onTap: () =>
        Navigator.push(context, MaterialPageRoute(builder: (_) => ListingDetails(listing: item))),
  );

  Widget _emptySearchState() => Padding(
    padding: const EdgeInsets.fromLTRB(22, 25, 22, 16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 350),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/search_empty.png',
              width: 140,
              height: 140,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, __, ___) => const SizedBox(
                width: 170,
                height: 170,
                child: Icon(Icons.search_off_rounded, size: 70, color: blue),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'No matching items found',
              textAlign: TextAlign.center,
              style: _font(
                17,
                color: navy,
                weight: FontWeight.w700,
              ).copyWith(fontStyle: FontStyle.italic, height: 1.2),
            ),
            const SizedBox(height: 7),
            Text(
              'Try a different search or adjust your filters.',
              textAlign: TextAlign.center,
              style: _font(13, color: muted).copyWith(height: 1.4),
            ),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                boxShadow: const [
                  BoxShadow(color: Color(0x4564A9F5), blurRadius: 12, offset: Offset(0, 6)),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
                clipBehavior: Clip.antiAlias,
                child: Ink(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF143DF4), Color(0xFF007DF8), Color(0xFF13C6ED)],
                    ),
                    borderRadius: BorderRadius.circular(32),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: InkWell(
                    enableFeedback: false,
                    onTap: LoopTouch.bind(Cue.tap, clear),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              'Reset Search',
                              textAlign: TextAlign.center,
                              style: _font(13, color: Colors.white, weight: FontWeight.w700),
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

  @override
  Widget build(BuildContext context) {
    // MainShell.extendBody provides clearance for the floating bottom bar.
    final bottomNavigationClearance = widget.embedded ? MediaQuery.paddingOf(context).bottom : 0.0;
    return Scaffold(
      backgroundColor: AppbarWidget.background,
      appBar: const AppbarWidget(),
      body: SafeArea(
        top: false,
        bottom: !widget.embedded,
        child: StreamBuilder<List<ListingModel>>(
          stream: stream,
          builder: (context, snapshot) {
            final results = snapshot.hasData && !snapshot.hasError
                ? service.searchListings(
                    listings: snapshot.data!,
                    query: query,
                    filters: SearchFilters(
                      type: type,
                      category: category,
                      startDate: dates?.start,
                      endDate: dates?.end,
                    ),
                  )
                : <ListingModel>[];
            // One scrollable screen: filters remain usable with the keyboard open.
            return CustomScrollView(
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverToBoxAdapter(child: _buildHeader()),
                if (snapshot.hasError)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Text('Unable to load listings', style: _font(14, color: muted)),
                          TextButton(
                            style: const ButtonStyle(enableFeedback: false),
                            onPressed: LoopTouch.bind(
                              Cue.tap,
                              () => setState(() => stream = service.watchActiveListings()),
                            ),
                            child: Text('Retry', style: _font(14, color: blue)),
                          ),
                        ],
                      ),
                    ),
                  )
                else if (!snapshot.hasData)
                  const SliverToBoxAdapter(
                    child: Padding(padding: EdgeInsets.all(20), child: CustomLoader(size: 100)),
                  )
                else ...[
                  SliverToBoxAdapter(child: SizedBox()),
                  if (results.isEmpty)
                    SliverToBoxAdapter(child: _emptySearchState())
                  else
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate((context, index) {
                          final item = results[index];
                          return Padding(
                            key: ValueKey(item.id),
                            padding: EdgeInsets.only(bottom: index == results.length - 1 ? 0 : 12),
                            child: _buildItem(item),
                          );
                        }, childCount: results.length),
                      ),
                    ),
                ],
                SliverToBoxAdapter(child: SizedBox(height: 24 + bottomNavigationClearance)),
              ],
            );
          },
        ),
      ),
    );
  }
}

