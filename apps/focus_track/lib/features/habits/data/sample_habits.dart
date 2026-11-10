import '../../../shared/utils/calendar_date.dart';
import '../domain/habit.dart';
import '../domain/habit_accent.dart';
import '../domain/habit_icon_kind.dart';

/// Study-flavored sample habits so the first launch looks like a lived-in app.
List<Habit> buildSampleHabits({DateTime? now}) {
  final DateTime today = CalendarDate.today(now);

  Set<DateTime> daysAgo(List<int> offsets) {
    return offsets.map((int ago) => CalendarDate.addDays(today, -ago)).toSet();
  }

  Set<DateTime> consecutive({
    required int length,
    required int endingAgo,
  }) {
    return <DateTime>{
      for (var i = 0; i < length; i++) CalendarDate.addDays(today, -(endingAgo + i)),
    };
  }

  return <Habit>[
    Habit(
      id: 'sample-reading',
      name: 'Morning reading',
      note: 'Twenty minutes of focused reading before the day opens up.',
      icon: HabitIconKind.book,
      accent: HabitAccent.teal,
      createdAt: CalendarDate.addDays(today, -45),
      completionDays: <DateTime>{
        ...consecutive(length: 10, endingAgo: 28),
        ...consecutive(length: 12, endingAgo: 0),
      },
    ),
    Habit(
      id: 'sample-language',
      name: 'Language practice',
      note: 'A short session of listening or speaking practice.',
      icon: HabitIconKind.language,
      accent: HabitAccent.slate,
      createdAt: CalendarDate.addDays(today, -30),
      completionDays: <DateTime>{
        ...daysAgo(const <int>[20, 18, 17, 14, 11, 9]),
        ...consecutive(length: 5, endingAgo: 1),
      },
    ),
    Habit(
      id: 'sample-examples',
      name: 'Worked examples',
      note: 'Solve two problems and write down the method, not just the answer.',
      icon: HabitIconKind.examples,
      accent: HabitAccent.amber,
      createdAt: CalendarDate.addDays(today, -21),
      completionDays: <DateTime>{
        ...daysAgo(const <int>[18, 16, 15, 10, 8]),
        ...consecutive(length: 3, endingAgo: 1),
      },
    ),
    Habit(
      id: 'sample-teach',
      name: 'Teach one concept',
      note: 'Explain a single idea out loud, as if to a student.',
      icon: HabitIconKind.teach,
      accent: HabitAccent.olive,
      createdAt: CalendarDate.addDays(today, -14),
      completionDays: daysAgo(const <int>[12, 9, 6, 4, 1]),
    ),
    Habit(
      id: 'sample-reflection',
      name: 'Evening reflection',
      note: 'Note what clicked today and what to revisit tomorrow.',
      icon: HabitIconKind.reflection,
      accent: HabitAccent.terracotta,
      createdAt: CalendarDate.addDays(today, -18),
      completionDays: daysAgo(const <int>[16, 13, 10, 7, 3, 2]),
    ),
  ];
}
