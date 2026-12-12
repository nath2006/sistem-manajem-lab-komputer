import 'dart:async';

import 'package:flutter/material.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/visible_refresh.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/schedule/booking_drafts.dart';
import 'package:lab_mobile/features/schedule/schedule_model.dart';

part 'booking_screen.dart';

const _teacher = 'Guru';
const _head = 'Kepala Lab';
const _bookingRoles = {_teacher, _head, 'Admin'};
const _scheduleRoles = {..._bookingRoles, 'Koordinator Lab'};
const _statusPath = '/api/pengajuan/status';
const _pendingPath = '/api/pengajuan/menunggu';
const _bulkPath = '/api/pengajuan/create-bulk';
const _draftLock = '_hasil_belum_pasti';
final _uncertainDecisions = Expando<Set<int>>();
const _fields = {
  'tanggal_pakai': 'Tanggal (YYYY-MM-DD)',
  'jam_mulai': 'Jam mulai (HH:mm)',
  'jam_selesai': 'Jam selesai (HH:mm)',
  'kelas': 'Kelas',
  'mata_pelajaran': 'Mata pelajaran',
  'kegiatan': 'Kegiatan',
};

typedef _Read<T> = ({T data, DateTime? offlineAt});

ScheduleData _object(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException('Respons server tidak dikenali.');
}

List<ScheduleData> _records(Object? value) {
  if (value is List) return value.map(_object).toList();
  throw const FormatException('Daftar dari server tidak dikenali.');
}

Future<_Read<T>> _read<T>(
  MobileApi api,
  String path,
  T Function(Object?) parse, {
  Map<String, String>? query,
}) async {
  final value = await api.get(path, query: query);
  return (data: parse(value), offlineAt: api.lastOfflineRead.value);
}

int? _id(Object? value) {
  if (value is int && value > 0) return value;
  if (value is String && RegExp(r'^[1-9][0-9]*$').hasMatch(value)) {
    return int.tryParse(value);
  }
  return null;
}

Future<_Read<Map<int, String>>> _labs(
  MobileApi api,
  Session session, {
  bool managed = false,
}) => _read(api, '/api/lab', (value) {
  final result = <int, String>{};
  for (final lab in _records(_object(value)['data'])) {
    final id = _id(lab['lab_id']);
    final name = lab['nama_lab'];
    if (id == null || name is! String || name.trim().isEmpty) {
      throw const FormatException('Data laboratorium tidak valid.');
    }
    if (!managed ||
        session.role != _head ||
        _id(lab['kepala_lab_id']) == session.userId) {
      result[id] = name;
    }
  }
  return result;
});

String _readError(Object? error) => switch (error) {
  ApiFailure(:final message) => message,
  FormatException(:final message) => message,
  _ => 'Data tidak dapat dimuat.',
};

Widget _retry(Object? error, VoidCallback onRetry) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(_readError(error)),
    TextButton(onPressed: onRetry, child: const Text('Muat ulang')),
  ],
);

Widget _offline(BuildContext context, DateTime time) => Text(
  'Offline. Sinkronisasi terakhir: ${scheduleDateLabel(time)} '
  '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(time))}. Data mungkin sudah berubah.',
);

DropdownButtonFormField<int> _labPicker(
  Map<int, String> labs,
  int? lab,
  ValueChanged<int?>? change,
) => DropdownButtonFormField<int>(
  initialValue: labs.containsKey(lab) ? lab : null,
  isExpanded: true,
  decoration: const InputDecoration(labelText: 'Laboratorium'),
  items: [
    for (final option in labs.entries)
      DropdownMenuItem(
        value: option.key,
        child: Text(option.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: change,
  validator: (value) => value == null ? 'Pilih laboratorium.' : null,
);

DateTime _monday(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day - date.weekday + 1);

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.api,
    required this.session,
    this.profile,
  });

  final MobileApi api;
  final Session session;
  final Widget? profile;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with WidgetsBindingObserver, VisibleRefresh<ScheduleScreen> {
  final _horizontal = ScrollController();
  DateTime _week = _monday(DateTime.now());
  int? _lab;
  late Future<_Read<Map<int, String>>> _options;
  Future<_Read<List<ScheduleRow>>?>? _timetable;
  ScheduleData? _lastSettings;
  DateTime? _settingsAt;
  int _settingsGeneration = 0;

  @override
  void initState() {
    super.initState();
    if (_scheduleRoles.contains(widget.session.role)) _options = _loadOptions();
  }

  @override
  void dispose() {
    _horizontal.dispose();
    super.dispose();
  }

  Future<_Read<Map<int, String>>> _loadOptions({bool automatic = false}) async {
    final previous = automatic ? _options : null;
    final result = await _labs(widget.api, widget.session, managed: true);
    if (!mounted) return result;
    if (previous != null && !canRefreshVisibleData) return previous;
    final selected = result.data.containsKey(_lab)
        ? _lab
        : result.data.keys.firstOrNull;
    final previousWeek = selected == _lab ? _timetable : null;
    setState(() {
      _lab = selected;
      _timetable = selected == null
          ? null
          : (_loadWeek(
              selected,
              _week,
              automatic: automatic,
              previous: previousWeek,
            )..ignore());
    });
    return result;
  }

  Future<_Read<List<ScheduleRow>>?> _loadWeek(
    int lab,
    DateTime week, {
    bool automatic = false,
    Future<_Read<List<ScheduleRow>>?>? previous,
  }) async {
    final generation = ++_settingsGeneration;
    final start = scheduleDateLabel(week);
    final end = scheduleDateLabel(week.add(const Duration(days: 4)));
    // Keep validated school settings in memory only, not protected schedule data.
    ScheduleData settings;
    DateTime? staleSettingsAt;
    try {
      settings = _object(
        _object(await widget.api.get('/api/settings/public'))['data'],
      );
      scheduleRows(settings, start, const []);
      if (mounted && generation == _settingsGeneration) {
        _lastSettings = settings;
        _settingsAt = DateTime.now();
      }
    } on ApiFailure catch (error) {
      final previous = _lastSettings;
      if (error.status != null || previous == null) rethrow;
      settings = previous;
      staleSettingsAt = _settingsAt;
    }
    if (automatic &&
        (!canRefreshVisibleData || generation != _settingsGeneration)) {
      return await previous;
    }
    final result = await _read(
      widget.api,
      '/api/jadwal-lab',
      (response) {
        return scheduleRows(
          settings,
          start,
          _records(_object(response)['data']),
        );
      },
      query: {'start_date': start, 'end_date': end, 'lab_id': '$lab'},
    );
    return (data: result.data, offlineAt: result.offlineAt ?? staleSettingsAt);
  }

  @override
  Future<void> refreshVisibleData() => _refreshOptions(automatic: true);

  Future<void> _refreshOptions({bool automatic = false}) async {
    if (!_scheduleRoles.contains(widget.session.role)) return;
    final options = _loadOptions(automatic: automatic);
    options.ignore();
    setState(() {
      _options = options;
    });
    try {
      await options;
      await _timetable;
    } on Exception {
      // The active FutureBuilder reports the failure.
    }
  }

  void _showWeek(DateTime week, int? lab) {
    setState(() {
      _week = week;
      _lab = lab;
      _timetable = lab == null ? null : (_loadWeek(lab, week)..ignore());
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Jadwal Laboratorium'),
      actions: [?widget.profile],
    ),
    body: !_scheduleRoles.contains(widget.session.role)
        ? const Center(child: Text('Jadwal tidak tersedia untuk peran ini.'))
        : FutureBuilder(
            future: _options,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: _retry(snapshot.error, _refreshOptions),
                );
              }
              final options = snapshot.requireData;
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (options.offlineAt case final time?)
                    _offline(context, time),
                  if (options.data.isEmpty)
                    const Text('Tidak ada laboratorium yang dapat ditampilkan.')
                  else ...[
                    _labPicker(
                      options.data,
                      _lab,
                      (lab) => _showWeek(_week, lab),
                    ),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Minggu sebelumnya',
                          onPressed: () => _showWeek(
                            _week.subtract(const Duration(days: 7)),
                            _lab,
                          ),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Text(
                          '${scheduleDateLabel(_week)} s.d. ${scheduleDateLabel(_week.add(const Duration(days: 4)))}',
                        ),
                        IconButton(
                          tooltip: 'Minggu berikutnya',
                          onPressed: () => _showWeek(
                            _week.add(const Duration(days: 7)),
                            _lab,
                          ),
                          icon: const Icon(Icons.chevron_right),
                        ),
                        TextButton(
                          onPressed: () =>
                              _showWeek(_monday(DateTime.now()), _lab),
                          child: const Text('Minggu ini'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FutureBuilder(
                      key: ValueKey((_lab, _week)),
                      future: _timetable,
                      builder: (context, schedule) {
                        if (schedule.connectionState ==
                                ConnectionState.waiting &&
                            !schedule.hasData) {
                          return const LinearProgressIndicator();
                        }
                        final result = schedule.data;
                        if (result == null) {
                          return _retry(
                            schedule.error,
                            () => _showWeek(_week, _lab),
                          );
                        }
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (result.offlineAt case final time?)
                              _offline(context, time),
                            if (result.data.isEmpty)
                              const Text(
                                'Tidak ada jam pelajaran yang dijadwalkan minggu ini.',
                              ),
                            const Text(
                              'Geser tabel untuk melihat semua hari. Ketersediaan dikonfirmasi saat pengajuan.',
                            ),
                            const SizedBox(height: 8),
                            _table(context, result.data),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              );
            },
          ),
  );

  Widget _table(BuildContext context, List<ScheduleRow> rows) {
    final colors = Theme.of(context).colorScheme;
    return Scrollbar(
      controller: _horizontal,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontal,
        scrollDirection: Axis.horizontal,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: DataTable(
            border: TableBorder.all(color: colors.outline),
            headingRowColor: WidgetStatePropertyAll(colors.primary),
            headingTextStyle: TextStyle(
              color: colors.onPrimary,
              fontWeight: FontWeight.w600,
            ),
            columnSpacing: 16,
            horizontalMargin: 12,
            dataRowMaxHeight: double.infinity,
            columns: [
              const DataColumn(label: Text('Waktu')),
              const DataColumn(label: Text('Jam Pelajaran Ke')),
              for (var d = 0; d < scheduleDays.length; d++)
                DataColumn(
                  label: Text(
                    '${scheduleDays[d]} ${scheduleDateLabel(_week.add(Duration(days: d))).substring(5)}',
                  ),
                ),
            ],
            rows: [
              for (final row in rows)
                DataRow(
                  cells: [
                    DataCell(Text(row.time)),
                    DataCell(Text(row.lesson)),
                    for (final day in row.days)
                      DataCell(
                        SizedBox(
                          width: 142,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(day),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
