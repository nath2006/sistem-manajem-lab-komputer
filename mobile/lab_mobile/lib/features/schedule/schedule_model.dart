typedef ScheduleData = Map<String, Object?>;
typedef ScheduleRow = ({String time, String lesson, List<String> days});
typedef _Period = ({int start, int end, bool pause, int? number});

const scheduleDays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat'];
final _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)(?::00)?$');
final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

int? scheduleMinutes(Object? value) {
  if (value is! String) return null;
  final match = _timePattern.firstMatch(value);
  if (match == null || match.end != value.length) return null;
  return int.parse(match[1]!) * 60 + int.parse(match[2]!);
}

DateTime? scheduleDate(Object? value) {
  if (value is! String || !_datePattern.hasMatch(value) || value.length != 10) {
    return null;
  }
  final date = DateTime.tryParse('${value}T00:00:00Z');
  return date != null && scheduleDateLabel(date) == value ? date : null;
}

String scheduleDateLabel(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${_two(date.month)}-${_two(date.day)}';
String _two(int value) => value.toString().padLeft(2, '0');
String _clock(int minutes) => '${_two(minutes ~/ 60)}:${_two(minutes % 60)}';
String _range(int start, int end) => '${_clock(start)} - ${_clock(end)}';

List<List<_Period>> _periods(ScheduleData settings) {
  final weekly = settings['weekly_schedule'];
  if (weekly == null) {
    final start = scheduleMinutes(settings['schedule_start']);
    final end = scheduleMinutes(settings['schedule_end']);
    final duration = settings['lesson_duration'];
    if (start == null ||
        end == null ||
        duration is! int ||
        duration < 1 ||
        duration > end - start) {
      throw const FormatException('Pengaturan jam sekolah tidak tersedia.');
    }
    final periods = <_Period>[
      for (var i = start; i < end; i += duration)
        (
          start: i,
          end: i + duration < end ? i + duration : end,
          pause: false,
          number: null,
        ),
    ];
    return List.filled(5, periods);
  }
  if (weekly is! Map || weekly.length != scheduleDays.length) {
    throw const FormatException('Pengaturan jadwal mingguan tidak valid.');
  }
  return [for (final day in scheduleDays) _dayPeriods(weekly[day])];
}

List<_Period> _dayPeriods(Object? value) {
  const invalid = FormatException('Pengaturan jadwal mingguan tidak valid.');
  if (value is! List) throw invalid;
  final result = <_Period>[];
  final numbers = <int>{};
  for (final item in value) {
    if (item is! Map) throw invalid;
    final start = scheduleMinutes(item['start']);
    final end = scheduleMinutes(item['end']);
    final type = item['type'];
    final number = item['lesson_number'];
    if (start == null ||
        end == null ||
        start >= end ||
        (type != 'lesson' && type != 'break') ||
        (item.containsKey('lesson_number') &&
            (type == 'break' ||
                number is! int ||
                number < 1 ||
                !numbers.add(number)))) {
      throw invalid;
    }
    result.add((
      start: start,
      end: end,
      pause: type == 'break',
      number: number as int?,
    ));
  }
  result.sort((a, b) => a.start.compareTo(b.start));
  for (var i = 1; i < result.length; i++) {
    if (result[i].start < result[i - 1].end) throw invalid;
  }
  return result;
}

List<ScheduleRow> scheduleRows(
  ScheduleData settings,
  String monday,
  List<ScheduleData> bookings,
) {
  final periods = _periods(settings);
  final firstDay = scheduleDate(monday)!;
  final dates = [
    for (var i = 0; i < 5; i++)
      scheduleDateLabel(firstDay.add(Duration(days: i))),
  ];
  final byDay = List.generate(
    5,
    (_) => <({int start, int end, ScheduleData item})>[],
  );
  final points = <int>{
    for (final day in periods)
      for (final interval in day) ...[interval.start, interval.end],
  };
  for (final item in bookings) {
    final day = dates.indexWhere((date) => date == item['tanggal']);
    final start = scheduleMinutes(item['jam_mulai']);
    final end = scheduleMinutes(item['jam_selesai']);
    if (day < 0 || start == null || end == null || start >= end) {
      throw const FormatException('Data jadwal laboratorium tidak valid.');
    }
    byDay[day].add((start: start, end: end, item: item));
    points.addAll([start, end]);
  }
  final boundaries = points.toList()..sort();
  return [
    for (var i = 0; i + 1 < boundaries.length; i++)
      _scheduleRow(
        boundaries[i],
        boundaries[i + 1],
        [
          for (final day in periods)
            day
                .where(
                  (period) =>
                      period.start <= boundaries[i] &&
                      period.end > boundaries[i],
                )
                .firstOrNull,
        ],
        [
          for (final day in byDay)
            [
              for (final booking in day.where(
                (b) => b.start <= boundaries[i] && b.end > boundaries[i],
              ))
                if (booking.start == boundaries[i])
                  '${booking.item['status'] ?? 'Jadwal tercatat'}: ${[booking.item['mata_pelajaran'], booking.item['kelas'], booking.item['nama_guru'], booking.item['kegiatan']].whereType<String>().where((text) => text.isNotEmpty).join(' / ')}'
                else
                  'Jadwal berlanjut',
            ],
        ],
      ),
  ];
}

ScheduleRow _scheduleRow(
  int start,
  int end,
  List<_Period?> periods,
  List<List<String>> bookings,
) {
  final lessons = periods.whereType<_Period>().where((p) => !p.pause).toList();
  final shared = lessons.isNotEmpty && lessons.every((p) => p == lessons.first);
  final onlyBreak = lessons.isEmpty && periods.any((p) => p?.pause == true);
  return (
    time: _range(start, end),
    lesson: onlyBreak
        ? ''
        : shared && lessons.first.start == start
        ? '${lessons.first.number ?? '-'}'
        : '-',
    days: [
      for (var i = 0; i < periods.length; i++)
        [
          if (periods[i] case final period?
              when !shared && !period.pause && period.start == start)
            'JP ${period.number ?? '-'} (${_range(period.start, period.end)})',
          if (periods[i] == null) 'Tidak tersedia',
          if (periods[i]?.pause == true) 'Istirahat',
          if (bookings[i].isNotEmpty)
            ...bookings[i]
          else if (periods[i]?.pause == false)
            'Kosong',
        ].join('\n'),
    ],
  );
}
