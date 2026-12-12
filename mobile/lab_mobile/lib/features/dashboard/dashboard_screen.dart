import 'package:flutter/material.dart';
import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/visible_refresh.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/theme/web_theme.dart';

typedef _Count = ({String label, int count});

const _statuses = {
  'new': 'Baru',
  'assigned': 'Ditugaskan',
  'in_progress': 'Dikerjakan',
  'pending': 'Menunggu',
  'resolved': 'Diselesaikan',
  'closed': 'Ditutup',
  'cancelled': 'Dibatalkan',
};

List<_Count> _counts(Object? value) {
  if (value is! List) throw const FormatException();
  return value.map((row) {
    if (row case {
      'label': final String label,
      'count': final int count,
    } when count >= 0) {
      return (label: label, count: count);
    }
    throw const FormatException();
  }).toList();
}

class _Insights {
  _Insights(Object? response) {
    if (response case {
      'data': {
        'tickets': {
          'available': final bool available,
          'rows': final Object rows,
        },
        'assets': final Object? assets,
      },
    }) {
      tickets = available ? _counts(rows) : null;
      if (assets case {
        'categories': final Object categories,
        'conditions': final Object conditions,
      }) {
        this.categories = _counts(categories);
        this.conditions = _counts(conditions);
      } else if (assets != null) {
        throw const FormatException();
      }
    } else {
      throw const FormatException();
    }
  }

  List<_Count>? tickets, categories, conditions;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.school,
    required this.session,
    required this.api,
    required this.shortcuts,
    required this.profile,
  });

  final String school;
  final Session session;
  final MobileApi api;
  final List<Widget> shortcuts;
  final Widget profile;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with WidgetsBindingObserver, VisibleRefresh<DashboardScreen> {
  late Future<_Insights> _future = _load();
  bool _loading = false;

  Future<_Insights> _load() async {
    _loading = true;
    try {
      return _Insights(await widget.api.get('/api/dashboard/insights'));
    } finally {
      _loading = false;
    }
  }

  @override
  Future<void> refreshVisibleData() => _refresh();

  Future<void> _refresh() async {
    if (_loading) return;
    final next = _load();
    setState(() {
      _future = next;
    });
    try {
      await next;
    } on Exception {
      // FutureBuilder owns the visible error state.
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            onPressed: _refresh,
            tooltip: 'Muat ulang dashboard',
            icon: const Icon(Icons.refresh),
          ),
          widget.profile,
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                children: [
                  Text(widget.school, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    '${widget.session.name} - ${widget.session.role}',
                    style: TextStyle(color: colors.onSurfaceVariant),
                  ),
                  const SizedBox(height: 24),
                  Semantics(
                    header: true,
                    child: Text(
                      'Ringkasan data',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  FutureBuilder<_Insights>(
                    future: _future,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done &&
                          !snapshot.hasData) {
                        return const LinearProgressIndicator(
                          semanticsLabel: 'Memuat dashboard',
                        );
                      }
                      if (snapshot.hasError) {
                        final error = snapshot.error;
                        return Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  error is ApiFailure
                                      ? error.message
                                      : 'Ringkasan belum dapat dimuat.',
                                ),
                                TextButton(
                                  onPressed: _refresh,
                                  child: const Text('Coba lagi'),
                                ),
                              ],
                            ),
                          ),
                        );
                      }
                      return _Summary(data: snapshot.requireData);
                    },
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    header: true,
                    child: Text(
                      'Akses cepat',
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...widget.shortcuts,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

int _total(Iterable<_Count> rows) =>
    rows.fold(0, (sum, row) => sum + row.count);

class _Summary extends StatelessWidget {
  const _Summary({required this.data});
  final _Insights data;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tickets = data.tickets;
    final metrics = <(IconData, String, String)>[
      if (data.categories case final categories?)
        (Icons.devices_outlined, 'Aset IT', '${_total(categories)}'),
      (
        Icons.confirmation_number_outlined,
        'Tiket terlihat',
        tickets == null ? '–' : '${_total(tickets)}',
      ),
      if (tickets != null) ...[
        (
          Icons.schedule_outlined,
          'Tiket aktif',
          '${_total(tickets.where((r) => !const {'resolved', 'closed', 'cancelled'}.contains(r.label)))}',
        ),
        (
          Icons.check_circle_outline,
          'Selesai / ditutup',
          '${_total(tickets.where((r) => const {'resolved', 'closed'}.contains(r.label)))}',
        ),
      ],
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, bounds) {
            final columns =
                bounds.maxWidth < 300 ||
                    MediaQuery.textScalerOf(context).scale(1) >= 1.4
                ? 1
                : bounds.maxWidth >= 620
                ? 4
                : 2;
            const gap = 10.0;
            final width = (bounds.maxWidth - (columns - 1) * gap) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final (index, (icon, label, count)) in metrics.indexed)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(webRadius),
                    ),
                    child: SizedBox(
                      width: columns == 2 && metrics.length == 3 && index == 0
                          ? bounds.maxWidth
                          : width,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                            Icon(icon, size: 19, color: colors.onPrimary),
                            Text(
                              count,
                              style: theme.textTheme.headlineSmall?.copyWith(
                                color: colors.onPrimary,
                              ),
                            ),
                            Text(
                              label,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.onPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _Breakdown(title: 'Tiket per status', rows: tickets, labels: _statuses),
        if (data.conditions case final conditions?)
          _Breakdown(title: 'Kondisi aset', rows: conditions),
      ],
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.title,
    required this.rows,
    this.labels = const {},
  });
  final String title;
  final List<_Count>? rows;
  final Map<String, String> labels;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final values = rows;
    final total = _total(values ?? []);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            if (values == null)
              const Text('Data tiket belum tersedia di server.')
            else if (values.isEmpty)
              const Text('Belum ada data.')
            else
              for (final row in values)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 4,
                  children: [
                    Row(
                      children: [
                        Expanded(child: Text(labels[row.label] ?? row.label)),
                        const SizedBox(width: 8),
                        Text('${row.count}'),
                      ],
                    ),
                    ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: total == 0 ? 0 : row.count / total,
                        color: colors.primary,
                        backgroundColor: colors.outlineVariant,
                        borderRadius: BorderRadius.circular(webRadius),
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
