import 'package:semes_project/shared/widgets/app_feedback.dart';
import '../features/messaging/chat_activity.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../features/messaging/call_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../shared/widgets/custom_app_bar.dart';
import 'package:semes_project/features/messaging/chat_screen.dart';
import '../features/home/home_screen.dart';
import '../features/search/search_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/listings/my_listings/my_listings_screen.dart';
import '../features/listings/create_listing/create_listing_screen.dart';
import '../shared/widgets/custom_bottom_navigation.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;
  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final ChatActivity _activity;
  late int _index;
  final Map<int, Widget> _pages = {};
  int _searchVersion = 0;
  final ValueNotifier<int> _activeTab = ValueNotifier<int>(0);

  @override
  void dispose() {
    _activity.dispose();
    _activeTab.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _activity = ChatActivity(FirebaseAuth.instance.currentUser!.uid);
    _index = widget.initialIndex.clamp(0, 4).toInt();
    _activeTab.value = _index;
    _pages[_index] = _buildPage(_index);
  }

  Widget _buildPage(int index) {
    switch (index) {
      case 0:
        return Home(onOpenSearch: _openSearch);
      case 1:
        return SearchScreen(embedded: true, activeTab: _activeTab);
      case 2:
        return ChatInbox(
          activity: _activity,
          embedded: true,
          onOpenProfile: () => _selectTab(4),
          onBrowseListings: () => _openSearch('', null),
        );
      case 3:
        return const MyListings(embedded: true);
      case 4:
        return Profile(onOpenMyListings: () => _selectTab(3));
      default:
        throw ArgumentError.value(index);
    }
  }

  bool _creating = false;

  Future<void> _openCreateListing() async {
    if (_creating) return;
    _creating = true;
    FocusManager.instance.primaryFocus?.unfocus();
    try {
      final published = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(builder: (_) => const CreateListing()),
      );
      if (!mounted || published != true) return;
      // My Listings stays accessible from Profile and after a successful post.
      _selectTab(3);
      AppFeedback.success(context, 'Listing published successfully.');
    } finally {
      _creating = false;
    }
  }

  void _selectTab(int index) {
    if (index == _index || index < 0 || index > 4) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _pages.putIfAbsent(index, () => _buildPage(index));
      _index = index;
      _activeTab.value = index;
    });
  }

  void _openSearch(String query, String? category) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _pages[1] = SearchScreen(
        key: ValueKey(++_searchVersion),
        embedded: true,
        activeTab: _activeTab,
        initialQuery: query,
        initialCategory: category,
      );
      _index = 1;
      _activeTab.value = 1;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool extendBehindNavigation =
        _index == 0 || _index == 1 || _index == 2;
    return ChatSession(
      child: PopScope(
        canPop: _index == 0,
        onPopInvokedWithResult: (didPop, result) {
          if (!didPop && _index != 0) _selectTab(0);
        },
        child: Scaffold(
          backgroundColor: AppbarWidget.background,
          // Home, Search and Messages continue beneath the floating navigation bar.
          extendBody: extendBehindNavigation,
          body: IndexedStack(
            index: _index,
            children: List.generate(
              5,
                  (index) => TickerMode(
                enabled: index == _index,
                child: _pages[index] ?? const SizedBox.shrink(),
              ),
            ),
          ),
          bottomNavigationBar: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              systemNavigationBarColor: AppbarWidget.background,
              systemNavigationBarDividerColor: Colors.transparent,
              systemNavigationBarIconBrightness: Brightness.dark,
              systemNavigationBarContrastEnforced: false,
            ),
            child: ColoredBox(
              // Reveal the scrollable body behind the bar on Home, Search and Messages.
              color: extendBehindNavigation
                  ? Colors.transparent
                  : AppbarWidget.background,
              child: ListenableBuilder(
                listenable: _activity,
                builder: (context, _) => CustomBottomNavigation(
                  unreadChats: _activity.total,
                  selectedIndex: _index,
                  onTabSelected: _selectTab,
                  onAddPressed: _openCreateListing,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
