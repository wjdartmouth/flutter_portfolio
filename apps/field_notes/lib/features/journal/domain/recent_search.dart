import 'package:flutter/foundation.dart';

/// One stored search, as the Search screen shows it.
@immutable
class RecentSearch {
  const RecentSearch({
    required this.normalizedQuery,
    required this.queryText,
    required this.searchedAt,
  });

  /// Lower-cased, collapsed-whitespace key used to upsert and delete.
  final String normalizedQuery;

  /// Trimmed query as last searched, for display and for running again.
  final String queryText;

  final DateTime searchedAt;

  /// How many recent searches are kept. Older rows are dropped.
  static const int maxStored = 8;

  /// Trims and collapses inner whitespace. Empty after that is ignored.
  static String normalize(String query) {
    return query.trim().replaceAll(RegExp(r'\s+'), ' ');
  }

  /// Case-insensitive key for [query], or empty when there is nothing to store.
  static String key(String query) => normalize(query).toLowerCase();

  @override
  bool operator ==(Object other) =>
      other is RecentSearch &&
      other.normalizedQuery == normalizedQuery &&
      other.queryText == queryText &&
      other.searchedAt == searchedAt;

  @override
  int get hashCode => Object.hash(normalizedQuery, queryText, searchedAt);
}
