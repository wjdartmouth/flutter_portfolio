/// Visual mark for a habit. Mapped to Material icons in the presentation layer
/// so the domain stays free of Flutter types.
enum HabitIconKind {
  book,
  language,
  examples,
  teach,
  reflection,
  focus,
  listen,
  walk;

  static HabitIconKind fromName(String name) {
    return HabitIconKind.values.firstWhere(
      (HabitIconKind value) => value.name == name,
      orElse: () => HabitIconKind.focus,
    );
  }
}
