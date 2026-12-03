import 'package:flutter/foundation.dart';

import 'schedule.dart';

/// One prompt and answer, with the schedule that decides when it is due.
@immutable
class Flashcard {
  const Flashcard({
    required this.id,
    required this.deckId,
    required this.front,
    required this.back,
    required this.createdAt,
    required this.schedule,
  });

  final String id;
  final String deckId;
  final String front;
  final String back;
  final DateTime createdAt;
  final Schedule schedule;

  Flashcard copyWith({
    String? id,
    String? deckId,
    String? front,
    String? back,
    DateTime? createdAt,
    Schedule? schedule,
  }) {
    return Flashcard(
      id: id ?? this.id,
      deckId: deckId ?? this.deckId,
      front: front ?? this.front,
      back: back ?? this.back,
      createdAt: createdAt ?? this.createdAt,
      schedule: schedule ?? this.schedule,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'deckId': deckId,
      'front': front,
      'back': back,
      'createdAt': createdAt.toIso8601String(),
      'schedule': schedule.toJson(),
    };
  }

  factory Flashcard.fromJson(Map<String, dynamic> json) {
    return Flashcard(
      id: json['id'] as String,
      deckId: json['deckId'] as String,
      front: json['front'] as String,
      back: json['back'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
      schedule: Schedule.fromJson(json['schedule'] as Map<String, dynamic>),
    );
  }
}
