part of 'tickets_screen.dart';

class _TicketHistory extends StatelessWidget {
  const _TicketHistory({required this.events, required this.date});

  final List<_Row> events;
  final String Function(Object?) date;

  static IconData _icon(Object? action) => switch (action) {
    'created' || 'imported' => Icons.assignment_outlined,
    'assign' => Icons.assignment_ind_outlined,
    'start' || 'resume' => Icons.play_arrow_outlined,
    'pending' => Icons.schedule_outlined,
    'resolve' => Icons.build_outlined,
    'close' => Icons.check_circle_outline,
    'reopen' => Icons.undo,
    'cancel' => Icons.close,
    'escalate' => Icons.arrow_upward,
    'classified' => Icons.edit_outlined,
    _ => Icons.chat_bubble_outline,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text('Riwayat', style: theme.textTheme.titleMedium),
            ),
            const SizedBox(height: 12),
            if (events.isEmpty) Text('Belum ada riwayat.', style: secondary),
            for (final (index, event) in events.indexed)
              Stack(
                children: [
                  // Each segment reaches the next marker, even when its note wraps.
                  if (events.length > 1)
                    PositionedDirectional(
                      start: 15,
                      top: index == 0 ? 16 : 0,
                      width: 2,
                      bottom: index == events.length - 1 ? null : 0,
                      height: index == events.length - 1 ? 16 : null,
                      child: ColoredBox(color: colors.outlineVariant),
                    ),
                  Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: 44,
                      bottom: index == events.length - 1 ? 0 : 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          _actionLabel('${event['action'] ?? '-'}'),
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          '${event['actor_name'] ?? 'Sistem'} | ${date(event['created_at'])}',
                          style: secondary,
                        ),
                        if (event['to_status'] case final String to
                            when to != event['from_status'])
                          Text(
                            event['from_status'] == null
                                ? _label(to)
                                : '${_label(event['from_status'])} ke ${_label(to)}',
                            style: secondary,
                          ),
                        if (event['note'] case final String note
                            when note.trim().isNotEmpty)
                          Text(note),
                      ],
                    ),
                  ),
                  PositionedDirectional(
                    start: 0,
                    top: 0,
                    child: ExcludeSemantics(
                      child: CircleAvatar(
                        radius: 16,
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: Icon(_icon(event['action']), size: 16),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
