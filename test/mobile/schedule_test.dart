import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/api_origin.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/schedule/schedule_model.dart';
import 'package:lab_mobile/features/schedule/schedule_screen.dart';

class _BookingApi extends MobileApi {
  _BookingApi(this.role);

  final String role;
  final calls = <String>[];
  Map<String, Object?>? sent;
  final weeks = <Map<String, String>>[];
  bool decided = false;
  ApiFailure? failure;
  Completer<Object?>? delayedLabs;

  @override
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    calls.add(path);
    if (path == '/api/lab' && delayedLabs != null) return delayedLabs!.future;
    if (path == '/api/jadwal-lab') weeks.add(query!);
    return switch (path) {
      '/api/lab' => {
        'data': [
          {'lab_id': 1, 'nama_lab': 'Lab Uji'},
        ],
      },
      '/api/settings/public' => {'data': settings},
      '/api/jadwal-lab' => {'success': true, 'data': []},
      '/api/pengajuan/menunggu' =>
        decided
            ? []
            : [
                {
                  'pengajuan_id': 2,
                  'nama_lab': 'Lab Uji',
                  'status': 'Menunggu',
                  'kelas': 'XI',
                  'mata_pelajaran': 'Informatika',
                  'kegiatan': 'Praktik',
                  'tanggal_pakai': monday,
                  'jam_mulai': '07:00',
                  'jam_selesai': '08:00',
                },
              ],
      '/api/pengajuan/status' => [],
      _ => throw StateError(path),
    };
  }

  @override
  Future<Object?> post(String path, Map<String, Object?> body) async {
    calls.add(path);
    sent = body;
    if (failure case final problem?) throw problem;
    decided = true;
    return {
      'message': 'Terkonfirmasi',
      'count': (body['jadwal'] as List?)?.length,
    };
  }
}

Widget _booking(_BookingApi api) => MaterialApp(
  home: BookingScreen(
    api: api,
    session: Session(name: 'Uji', role: api.role, token: 'mock', userId: 42),
  ),
);

const monday = '2026-12-07';
const settings = {
  'weekly_schedule': {
    'Senin': [
      {'type': 'lesson', 'start': '07:00', 'end': '08:00', 'lesson_number': 1},
      {'type': 'break', 'start': '08:00', 'end': '08:30'},
    ],
    'Selasa': [
      {'type': 'lesson', 'start': '07:00', 'end': '07:30', 'lesson_number': 3},
      {'type': 'lesson', 'start': '07:30', 'end': '08:30', 'lesson_number': 4},
    ],
    'Rabu': <Object>[],
    'Kamis': <Object>[],
    'Jumat': <Object>[],
  },
};

void main() {
  testWidgets(
    'a slow schedule poll keeps the table and stops follow-up reads when paused',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _BookingApi('Guru');
      addTearDown(api.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ScheduleScreen(
            api: api,
            session: Session(
              name: 'Uji',
              role: api.role,
              token: 'mock',
              userId: 42,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final table = find.byType(DataTable);
      final horizontal = find.byType(SingleChildScrollView);
      await tester.drag(horizontal, const Offset(-250, 0));
      await tester.pumpAndSettle();
      final position = tester
          .widget<SingleChildScrollView>(horizontal)
          .controller!
          .offset;
      expect(position, greaterThan(0));
      final delayed = api.delayedLabs = Completer<Object?>();
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(table, findsOneWidget);
      expect(
        tester.widget<SingleChildScrollView>(horizontal).controller!.offset,
        position,
      );
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      delayed.complete({
        'data': [
          {'lab_id': 1, 'nama_lab': 'Lab Uji'},
        ],
      });
      await tester.pumpAndSettle();
      expect(api.calls, [
        '/api/lab',
        '/api/settings/public',
        '/api/jadwal-lab',
        '/api/lab',
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    },
  );

  testWidgets(
    'weekly schedule shows one horizontally scrollable weekday table',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _BookingApi('Koordinator Lab');
      await tester.pumpWidget(
        MaterialApp(
          home: ScheduleScreen(
            api: api,
            session: const Session(
              name: 'Uji',
              role: 'Koordinator Lab',
              token: 'mock',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final table = tester.widget<DataTable>(find.byType(DataTable));
      final labels = table.columns
          .map((column) => (column.label as Text).data!)
          .toList();
      expect(labels.take(2), ['Waktu', 'Jam Pelajaran Ke']);
      expect(labels.skip(2).map((text) => text.split(' ').first), scheduleDays);
      final horizontal = tester.state<ScrollableState>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.right,
        ),
      );
      expect(horizontal.position.maxScrollExtent, greaterThan(0));
      final first = api.weeks.single;
      final from = scheduleDate(first['start_date'])!;
      final until = scheduleDate(first['end_date'])!;
      expect(from.weekday, DateTime.monday);
      expect(until.difference(from).inDays, 4);
      expect(first['lab_id'], '1');
      await tester.tap(find.byTooltip('Minggu berikutnya'));
      await tester.pumpAndSettle();
      expect(
        scheduleDate(api.weeks.last['start_date'])!.difference(from).inDays,
        7,
      );
    },
  );

  testWidgets('coordinator cannot open the booking workflow', (tester) async {
    final api = _BookingApi('Koordinator Lab');
    await tester.pumpWidget(_booking(api));
    await tester.pumpAndSettle();
    expect(
      find.text('Pengajuan tidak tersedia untuk peran ini.'),
      findsOneWidget,
    );
    expect(api.calls, isEmpty);
  });

  test('schedule splits day boundaries without inventing shared periods', () {
    final week = scheduleRows(settings, monday, []);
    expect(week.map((row) => row.time), [
      '07:00 - 07:30',
      '07:30 - 08:00',
      '08:00 - 08:30',
    ]);
    expect(week.first.lesson, '-');
    expect(week.first.days[0], 'JP 1 (07:00 - 08:00)\nKosong');
    expect(week.first.days[1], 'JP 3 (07:00 - 07:30)\nKosong');
    expect(week[1].days[1], 'JP 4 (07:30 - 08:30)\nKosong');
    expect(week.last.days[0], 'Istirahat');
    expect(week.last.days[4], 'Tidak tersedia');
  });

  testWidgets('approval conflict refreshes the pending list', (tester) async {
    final api = _BookingApi('Kepala Lab')
      ..failure = const ApiFailure(
        'Jadwal bentrok.',
        status: 409,
        data: {
          'error': 'Jadwal lab bentrok. Pengajuan ini secara otomatis ditolak.',
        },
      );
    await tester.pumpWidget(_booking(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setujui'));
    await tester.pumpAndSettle();
    api.decided = true;
    await tester.tap(find.text('Konfirmasi persetujuan'));
    await tester.pumpAndSettle();
    expect(api.calls, [
      '/api/pengajuan/menunggu',
      '/api/pengajuan/2/approve',
      '/api/pengajuan/menunggu',
    ]);
    expect(find.textContaining('secara otomatis ditolak'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
  });

  testWidgets('reject requires a reason and reads back before confirming', (
    tester,
  ) async {
    final api = _BookingApi('Admin');
    await tester.pumpWidget(_booking(api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tolak'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Konfirmasi penolakan'));
    await tester.pumpAndSettle();
    expect(find.text('Isi alasan penolakan.'), findsOneWidget);
    expect(api.sent, isNull);
    await tester.enterText(find.byType(TextFormField), '  Jadwal berubah  ');
    await tester.tap(find.text('Konfirmasi penolakan'));
    await tester.pumpAndSettle();
    expect(api.calls, [
      '/api/pengajuan/menunggu',
      '/api/pengajuan/2/reject',
      '/api/pengajuan/menunggu',
    ]);
    expect(api.sent, {'alasan_penolakan': 'Jadwal berubah'});
    expect(find.text('Pengajuan ditolak.'), findsOneWidget);
  });

  testWidgets(
    'bulk retains drafts on indexed 400 and never retries uncertain writes',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(410, 1500));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _BookingApi('Guru')
        ..failure = const ApiFailure(
          'Jadwal bentrok.',
          status: 400,
          data: {'index': 1},
        );
      FlutterSecureStorage.setMockInitialValues({});
      await tester.pumpWidget(_booking(api));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah slot'));
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        final names = {
          'tanggal_pakai': monday,
          'jam_mulai': i == 0 ? '07:00' : '07:30',
          'jam_selesai': i == 0 ? '07:30' : '08:00',
          'kelas': 'XI',
          'mata_pelajaran': 'Informatika',
          'kegiatan': 'Praktik ${i + 1}',
        };
        for (final entry in names.entries) {
          final field = find.byKey(ValueKey('booking-$i-${entry.key}'));
          await tester.ensureVisible(field);
          await tester.enterText(field, entry.value);
          await tester.pump();
        }
      }
      Future<void> submit() async {
        await tester.ensureVisible(find.text('Tinjau pengajuan'));
        await tester.tap(find.text('Tinjau pengajuan'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Kirim 2 slot'));
        await tester.pumpAndSettle();
      }

      await submit();
      expect(api.sent?['jadwal'], hasLength(2));
      expect(find.textContaining('Baris 2: Jadwal bentrok.'), findsOneWidget);
      expect(find.text('Praktik 2'), findsOneWidget);
      api.failure = const ApiFailure('Respons terputus.', uncertain: true);
      await submit();
      final readsBefore = api.calls
          .where((p) => p == '/api/pengajuan/status')
          .length;
      await tester.ensureVisible(find.text('Periksa status server'));
      await tester.tap(find.text('Periksa status server'));
      await tester.pumpAndSettle();
      expect(
        api.calls.where((p) => p == '/api/pengajuan/status'),
        hasLength(readsBefore + 1),
      );
      expect(
        api.calls.where((p) => p == '/api/pengajuan/create-bulk'),
        hasLength(2),
      );
      expect(find.textContaining('Hasil belum pasti'), findsOneWidget);
      expect(find.text('Tinjau pengajuan'), findsNothing);
      if (apiOrigin != null) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pumpAndSettle();
        await tester.pumpWidget(_booking(api));
        await tester.pumpAndSettle();
        expect(find.text('Periksa status server'), findsOneWidget);
        expect(find.text('Praktik 2'), findsOneWidget);
        expect(find.text('Tinjau pengajuan'), findsNothing);
        expect(
          api.calls.where((p) => p == '/api/pengajuan/create-bulk'),
          hasLength(2),
        );
      }
    },
  );
}
