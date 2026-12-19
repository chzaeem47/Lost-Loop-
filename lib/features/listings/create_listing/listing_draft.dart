import 'dart:convert';

/// The same nine values allowed by the LostLoop listing rules.
const listingCategories = <String>[
  'Electronics',
  'Bags',
  'Wallets',
  'Keys',
  'Documents',
  'Clothing',
  'Accessories',
  'Books',
  'Other',
];

class DraftIssue implements Exception {
  final String message;
  const DraftIssue(this.message);
  @override
  String toString() => message;
}

/// A proposal only. There is deliberately no owner, date, status, location,
/// report type, Firestore reference or publish method here.
class ListingDraft {
  final String title, description, category, itemType, color;
  final List<String> features;

  ListingDraft._(
    this.title,
    this.description,
    this.category,
    this.itemType,
    this.color,
    this.features,
  );

  static const _invalid = DraftIssue(
    'The suggestion was incomplete. Try again or fill in the details below.',
  );
  static const _sensitive = DraftIssue(
    'Crop out names, numbers, codes and faces before trying again. You can also write the details yourself.',
  );

  // Defense in depth for common personal identifiers. Review is still required.
  static final _private = RegExp(
    r'@|https?://|www\.|(?:\d[\s().+-]*){6,}|\b(?:CNIC|IBAN|IMEI|password|PIN code)\b|\b(?:FA|SP)\d{2}-[A-Za-z]{2,6}-\d{2,5}\b',
    caseSensitive: false,
  );

  static String _field(Object? value, int max, {bool optional = false}) {
    if (value is! String) throw _invalid;
    final cleaned = value
        .replaceAll(
          RegExp(r'[\x00-\x1f\x7f\u200b-\u200f\u202a-\u202e\u2066-\u2069]'),
          ' ',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length > max || (!optional && cleaned.isEmpty)) throw _invalid;
    if (_private.hasMatch(cleaned)) throw _sensitive;
    return cleaned;
  }

  factory ListingDraft.parse(String? response) {
    if (response == null || response.length > 12000) throw _invalid;
    final dynamic data;
    try {
      data = jsonDecode(response);
    } on FormatException {
      throw _invalid;
    }
    if (data is! Map<String, dynamic>) throw _invalid;
    switch (data['status']) {
      case 'sensitive':
        throw _sensitive;
      case 'different_items':
        throw const DraftIssue(
          'Choose up to two views of the same item, then try again.',
        );
      case 'unclear':
        throw const DraftIssue(
          'The item is hard to identify. Try a closer, well-lit photo or enter the details below.',
        );
      case 'ready':
        break;
      default:
        throw _invalid;
    }
    final category = _field(data['category'], 32);
    if (!listingCategories.contains(category)) throw _invalid;
    final details = data['features'];
    if (details is! List || details.length > 4) throw _invalid;
    final features = details
        .map((v) => _field(v, 72))
        .toSet()
        .toList(growable: false);
    return ListingDraft._(
      _field(data['title'], 100),
      _field(data['description'], 1000),
      category,
      _field(data['itemType'], 50),
      _field(data['color'], 40, optional: true),
      List<String>.unmodifiable(features),
    );
  }
}
