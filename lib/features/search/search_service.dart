
import '../listings/listing_model.dart';
import '../listings/listing_service.dart';
import 'search_filters.dart';

class SearchService {
  final ListingService? _listingService;

  SearchService({ListingService? listingService})
      : _listingService = listingService;

  static final RegExp _wordSeparator = RegExp(
    r'[^\p{L}\p{N}]+',
    unicode: true,
  );

  // GET ACTIVE LISTINGS IN REAL TIME
  Stream<List<ListingModel>> watchActiveListings() {
    return (_listingService ?? ListingService())
        .getAllListings();
  }

  // NORMALIZE TEXT
  String normalizeText(String text) {
    return text
        .toLowerCase()
        .split(_wordSeparator)
        .where((word) => word.isNotEmpty)
        .join(' ');
  }

  // CONVERT SEARCH QUERY INTO UNIQUE WORDS
  List<String> tokenizeQuery(String query) {
    final normalizedQuery = normalizeText(query);

    if (normalizedQuery.isEmpty) {
      return [];
    }

    return normalizedQuery
        .split(' ')
        .toSet()
        .toList();
  }

  // MAIN SEARCH METHOD
  List<ListingModel> searchListings({
    required List<ListingModel> listings,
    required String query,
    SearchFilters filters = SearchFilters.empty,
  }) {
    final normalizedQuery = normalizeText(query);
    final queryWords = tokenizeQuery(query);

    final results = <_ScoredListing>[];

    for (final listing in listings) {

      // Only search active listings.
      if (listing.status != 'active') {
        continue;
      }

      // Apply selected filters.
      if (!_matchesFilters(listing, filters)) {
        continue;
      }

      // Empty search returns filtered active listings.
      if (queryWords.isEmpty) {
        results.add(
          _ScoredListing(
            listing: listing,
            score: 0,
          ),
        );

        continue;
      }

      // Normalize searchable fields.
      final title = normalizeText(listing.title);

      final category = normalizeText(listing.category);

      final description =
      normalizeText(listing.description);

      final location = normalizeText(listing.location);

      final keywords = listing.searchKeywords
          .map(normalizeText)
          .where((word) => word.isNotEmpty)
          .toList();

      final searchableText = [
        title,
        category,
        description,
        location,
        ...keywords,
      ].join(' ');

      // Every query word must match.
      final matchesAllWords = queryWords.every(
            (word) => searchableText.contains(word),
      );

      if (!matchesAllWords) {
        continue;
      }

      // Calculate relevance score.
      final score = _calculateRelevance(
        normalizedQuery: normalizedQuery,
        queryWords: queryWords,
        title: title,
        category: category,
        description: description,
        location: location,
        keywords: keywords,
      );

      results.add(
        _ScoredListing(
          listing: listing,
          score: score,
        ),
      );
    }

    // Sort by relevance, then newest first.
    results.sort((a, b) {
      final scoreComparison =
      b.score.compareTo(a.score);

      if (scoreComparison != 0) {
        return scoreComparison;
      }

      final firstDate =
          a.listing.createdAt ??
              a.listing.incidentDate;

      final secondDate =
          b.listing.createdAt ??
              b.listing.incidentDate;

      final dateComparison =
      secondDate.compareTo(firstDate);

      if (dateComparison != 0) {
        return dateComparison;
      }

      // Deterministic ordering for identical dates.
      return a.listing.id.compareTo(b.listing.id);
    });

    return results
        .map((result) => result.listing)
        .toList();
  }

  // APPLY SEARCH FILTERS
  bool _matchesFilters(
      ListingModel listing,
      SearchFilters filters,
      ) {
    // Lost or found filter.
    if (filters.type != null &&
        listing.type != filters.type) {
      return false;
    }

    // Category filter.
    if (filters.category != null &&
        listing.category != filters.category &&
        !_legacyCategory(listing.title, listing.category, filters.category!)) {
      return false;
    }

    final incidentDate = listing.incidentDate.toLocal();

    // Start date filter (inclusive).
    if (filters.startDate != null) {
      final start = filters.startDate!.toLocal();

      final startOfDay = DateTime(
        start.year,
        start.month,
        start.day,
      );

      if (incidentDate.isBefore(startOfDay)) {
        return false;
      }
    }

    // End date filter (inclusive).
    if (filters.endDate != null) {
      final end = filters.endDate!.toLocal();

      final nextDay = DateTime(
        end.year,
        end.month,
        end.day + 1,
      );

      if (!incidentDate.isBefore(nextDay)) {
        return false;
      }
    }

    return true;
  }

  // CALCULATE SEARCH RELEVANCE
  int _calculateRelevance({
    required String normalizedQuery,
    required List<String> queryWords,
    required String title,
    required String category,
    required String description,
    required String location,
    required List<String> keywords,
  }) {
    int score = 0;

    // Full query title matching.
    if (title == normalizedQuery) {
      score += 100;
    } else if (title.startsWith(normalizedQuery)) {
      score += 80;
    } else if (title.contains(normalizedQuery)) {
      score += 60;
    }

    // Individual word matching.
    for (final word in queryWords) {
      int wordScore = 0;

      if (title.contains(word)) {
        wordScore = 60;
      } else if (category.contains(word)) {
        wordScore = 40;
      } else if (location.contains(word)) {
        wordScore = 15;
      } else if (description.contains(word)) {
        wordScore = 10;
      } else if (keywords.any(
            (keyword) => keyword.contains(word),
      )) {
        wordScore = 25;
      }

      score += wordScore;
    }

    return score;
  }
}

// INTERNAL MODEL FOR RELEVANCE SORTING
class _ScoredListing {
  final ListingModel listing;
  final int score;

  const _ScoredListing({
    required this.listing,
    required this.score,
  });
}


bool _legacyCategory(String title, String category, String target) {
  final text = title.toLowerCase();
  return switch (target) {
    'Phones' => ['Electronics','Other'].contains(category) &&
        RegExp(r'\b(smartphones?|phones?|iphones?|mobiles?)\b').hasMatch(text),
    'Glasses' => ['Accessories','Other'].contains(category) &&
        RegExp(r'\b(glasses|sunglasses|eyeglasses|spectacles)\b').hasMatch(text),
    'Bottles' => ['Accessories','Other'].contains(category) &&
        RegExp(r'\b(bottles?|flasks?)\b').hasMatch(text),
    _ => false,
  };
}
