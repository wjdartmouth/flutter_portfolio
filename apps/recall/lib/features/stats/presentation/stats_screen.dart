import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/providers.dart';
import '../../../shared/utils/calendar_date.dart';
import '../../../shared/widgets/status_views.dart';
import '../../library/domain/due_label.dart';
import '../../library/domain/library_snapshot.dart';
import '../../library/presentation/library_controller.dart';
import '../../library/presentation/widgets/theme_mode_button.dart';
import '../domain/study_stats.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AsyncValue<LibrarySnapshot> library = ref.watch(
      libraryControllerProvider,
    );
    final DateTime today = CalendarDate.of(ref.watch(clockProvider)());

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: library.when(
          loading: () => const LoadingView(label: 'Loading stats'),
          error: (Object error, StackTrace stackTrace) {
            return ErrorView(
              message: 'Could not load your decks.',
              onRetry: () => ref.invalidate(libraryControllerProvider),
            );
          },
          data: (LibrarySnapshot snapshot) {
            if (snapshot.isEmpty) {
              return const MessageView(
                title: 'No decks yet',
                body: 'Stats appear after you add a deck.',
              );
            }
            return _StatsBody(
              stats: StudyStats.from(snapshot, today),
              today: today,
            );
          },
        ),
      ),
    );
  }
}

class _StatsBody extends StatelessWidget {
  const _StatsBody({required this.stats, required this.today});

  final StudyStats stats;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Recall',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: scheme.primary,
                      fontFamily: 'Fraunces',
                      fontStyle: FontStyle.italic,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text('Stats', style: theme.textTheme.displaySmall),
                ],
              ),
            ),
            const ThemeModeButton(),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatCard(
                label: 'Due today',
                value: '${stats.dueToday}',
                valueKey: const Key('due-today'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Reviews today',
                value: '${stats.reviewsToday}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _StatCard(
                label: 'This week',
                value: '${stats.reviewsThisWeek}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _StatCard(
                label: 'Remembered',
                value: formatRetention(stats.retention),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Remembered counts ratings other than Again. This week starts on Monday.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 28),
        Text('Decks', style: theme.textTheme.titleLarge),
        const SizedBox(height: 12),
        for (final DeckStat deck in stats.decks) ...<Widget>[
          Card(
            child: InkWell(
              onTap: () => context.push('/decks/${deck.deckId}'),
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(deck.name, style: theme.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            '${deck.cardCount == 1 ? '1 card' : '${deck.cardCount} cards'}'
                            ' · ${deck.dueCount == 0 ? 'nothing due' : '${deck.dueCount} due'}',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          if (deck.nextDue != null) ...<Widget>[
                            const SizedBox(height: 4),
                            Text(
                              describeDue(deck.nextDue!, today),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: scheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              value,
              key: valueKey,
              style: theme.textTheme.headlineSmall,
            ),
          ],
        ),
      ),
    );
  }
}
