import 'package:flutter/foundation.dart';

import 'rating.dart';

/// One saved rating. Session screens keep richer in-memory detail.
@immutable
class ReviewRecord {
  const ReviewRecord({
    required this.id,
    required this.deckId,
    required this.cardId,
    required this.rating,
    required this.reviewedAt,
  });

  final String id;
  final String deckId;
  final String cardId;
  final Rating rating;
  final DateTime reviewedAt;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'deckId': deckId,
      'cardId': cardId,
      'rating': rating.name,
      'reviewedAt': reviewedAt.toIso8601String(),
    };
  }

  factory ReviewRecord.fromJson(Map<String, dynamic> json) {
    return ReviewRecord(
      id: json['id'] as String,
      deckId: json['deckId'] as String,
      cardId: json['cardId'] as String,
      rating: Rating.fromName(json['rating'] as String),
      reviewedAt: DateTime.parse(json['reviewedAt'] as String),
    );
  }
}
