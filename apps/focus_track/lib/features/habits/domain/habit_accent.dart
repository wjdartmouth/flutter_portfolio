/// A controlled set of accent colors so habit cards feel considered, not random.
enum HabitAccent {
  teal,
  amber,
  terracotta,
  slate,
  olive;

  static HabitAccent fromName(String name) {
    return HabitAccent.values.firstWhere(
      (HabitAccent value) => value.name == name,
      orElse: () => HabitAccent.teal,
    );
  }
}
