class SearchFilters {
  final String? type;
  final String? category;
  final DateTime? startDate;
  final DateTime? endDate;

  const SearchFilters({
    this.type,
    this.category,
    this.startDate,
    this.endDate,
  });

  // Check whether any filter is currently active.
  bool get hasActiveFilters =>
      type != null ||
          category != null ||
          startDate != null ||
          endDate != null;

  // Count the number of active filters.
  int get activeFilterCount {
    int count = 0;

    if (type != null) count++;
    if (category != null) count++;
    if (startDate != null || endDate != null) count++;

    return count;
  }

  // Return an empty filter configuration.
  static const SearchFilters empty = SearchFilters();
}