import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/tickets/tickets_screen.dart';

Map<String, Object?> ticket({
  String status = 'new',
  int version = 2,
  int? assignee,
}) => {
  'ticket_id': 7,
  'ticket_number': 'TKT-000007',
  'title': 'Proyektor mati',
  'description': 'Tidak menyala saat pelajaran.',
  'status': status,
  'priority': 'P2',
  'version': version,
  'assignee_id': assignee,
  'reporter_id': 8,
  'events': [
    {'action': 'created', 'note': 'Laporan diterima', 'actor_name': 'Guru'},
  ],
};

class FakeApi implements MobileApi {
  @override
  final lastOfflineRead = ValueNotifier<DateTime?>(null);
  var row = ticket();
  bool empty = false;
  final posts = <Map<String, Object?>>[];
  final writePaths = <String>[];
  final reads = <String>[];
  Object? Function(Map<String, Object?>)? onPost;
  String? lastWriteMethod;

  @override
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    reads.add(path);

    return switch (path) {
      '/api/tickets' => {
        'data': empty ? <Map<String, Object?>>[] : [row],
        'pagination': {'pages': 1},
      },
      '/api/tickets/7' => {'data': row},
      '/api/tickets/options' => {
        'data': {
          'devices': <Object?>[],
          'technicians': [
            {'user_id': 4, 'nama_lengkap': 'Teknisi Uji'},
          ],
        },
      },
      _ => throw StateError('Unexpected GET $path'),
    };
  }

  @override
  Future<Object?> post(String path, Map<String, Object?> body) async {
    lastWriteMethod = 'POST';
    writePaths.add(path);
    posts.add(body);
    return onPost!(body);
  }

  @override
  Future<Object?> put(String path, Map<String, Object?> body) async {
    lastWriteMethod = 'PUT';
    writePaths.add(path);
    posts.add(body);
    return onPost!(body);
  }

  @override
  Never noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> open(
  WidgetTester tester,
  FakeApi api, {
  String role = 'Teknisi',
  int id = 4,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: TicketsScreen(
          api: api,
          session: Session(
            name: 'Penguji',
            role: role,
            token: 'test',
            userId: id,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, String text) async {
  final control = find.text(text);
  await tester.ensureVisible(control);
  await tester.tap(control);
  await tester.pumpAndSettle();
}

Future<void> take(WidgetTester tester) async {
  await tap(tester, 'Proyektor mati');
  await tap(tester, 'Ambil dan mulai');
  await tester.enterText(find.byType(TextFormField), 'Cek proyektor');
  await tap(tester, 'Simpan tindakan');
}

Future<void> report(WidgetTester tester) async {
  await tap(tester, 'Laporkan tiket');
  await tester.enterText(
    find.byType(TextFormField).at(0),
    '  Proyektor mati  ',
  );
  await tester.enterText(find.byType(TextFormField).at(1), 'Tidak menyala');
  await tester.drag(find.byType(ListView), const Offset(0, -250));
  await tester.pumpAndSettle();
  await tap(tester, 'Kirim laporan');
}

void main() {
  testWidgets(
    'empty list drops repeated title and report fields have spacing',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await open(tester, FakeApi()..empty = true, role: 'Guru', id: 8);
      expect(find.text('Tiket bantuan'), findsNothing);
      expect(find.text('Belum ada tiket.'), findsOneWidget);
      expect(find.byTooltip('Muat ulang tiket'), findsOneWidget);
      await tap(tester, 'Laporkan tiket');
      final select = find.byType(DropdownButtonFormField<Object>);
      expect(
        tester.getTopLeft(select.at(1)).dy -
            tester.getBottomLeft(select.first).dy,
        greaterThanOrEqualTo(12),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'action form leaves room for details and history uses event markers',
    (tester) async {
      final api = FakeApi()..row = ticket(status: 'assigned', assignee: 4);
      final events = api.row['events'] as List<Map<String, String>>;
      events.add({
        'action': 'assign',
        'actor_name': 'Admin',
        'from_status': 'new',
        'to_status': 'assigned',
      });
      await open(tester, api);
      await tap(tester, 'Proyektor mati');
      await tap(tester, 'Mulai pengerjaan');
      final save = find.widgetWithText(FilledButton, 'Simpan tindakan');
      final title = find.text('Proyektor mati');
      expect(
        tester.getTopLeft(title).dy - tester.getBottomLeft(save).dy,
        greaterThanOrEqualTo(24),
      );
      final page = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Riwayat'),
        250,
        scrollable: page,
      );
      await tester.scrollUntilVisible(
        find.text('Laporan diterima'),
        200,
        scrollable: page,
      );
      expect(find.byIcon(Icons.assignment_ind_outlined), findsOneWidget);
      expect(find.byIcon(Icons.assignment_outlined), findsOneWidget);
      expect(find.text('Baru ke Ditugaskan'), findsOneWidget);
    },
  );

  testWidgets(
    'Teknisi starts with the fresh readback version after self-assignment',
    (tester) async {
      final api = FakeApi();
      api.onPost = (body) {
        if (body['action'] == 'assign') {
          api.row = ticket(status: 'assigned', version: 5, assignee: 4);
          return {'data': ticket(status: 'assigned', version: 3, assignee: 4)};
        }
        api.row = ticket(status: 'in_progress', version: 6, assignee: 4);
        return {'data': api.row};
      };
      await open(tester, api);
      await take(tester);
      expect(api.posts, [
        {
          'action': 'assign',
          'assignee_id': 4,
          'note': 'Cek proyektor',
          'version': 2,
        },
        {'action': 'start', 'note': 'Cek proyektor', 'version': 5},
      ]);
      expect(find.textContaining('Dalam pengerjaan'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.textContaining('Laporan diterima'),
        300,
      );
      expect(find.textContaining('Laporan diterima'), findsOneWidget);
    },
  );

  testWidgets('unknown role does not read tickets', (tester) async {
    final api = FakeApi();
    await open(tester, api, role: 'Pengunjung');
    expect(api.reads, isEmpty);
    expect(find.text('Akses tiket tidak tersedia.'), findsOneWidget);
  });

  testWidgets(
    'a failed start preserves assignment and offers an explicit start',
    (tester) async {
      final api = FakeApi();
      api.onPost = (body) {
        if (body['action'] == 'assign') {
          api.row = ticket(status: 'assigned', version: 3, assignee: 4);
          return {'data': api.row};
        }
        throw const ApiFailure('Conflict', status: 409);
      };
      await open(tester, api);
      await take(tester);
      expect(api.posts.map((body) => body['action']), ['assign', 'start']);
      expect(
        find.textContaining('Penugasan tercatat. Mulai tidak berhasil.'),
        findsOneWidget,
      );
      expect(find.textContaining('Ditugaskan'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Mulai pengerjaan'),
            )
            .onPressed,
        isNotNull,
      );
      expect(find.text('Ambil dan mulai'), findsNothing);
    },
  );

  testWidgets(
    'uncertain assign never sends start or retries at the same version',
    (tester) async {
      final api = FakeApi()
        ..onPost = (_) => throw const ApiFailure('Timeout', uncertain: true);
      await open(tester, api);
      await take(tester);
      expect(api.posts.map((body) => body['action']), ['assign']);
      expect(find.textContaining('Hasil belum pasti'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ambil dan mulai'),
            )
            .onPressed,
        isNull,
      );
      api.row = ticket(status: 'assigned', version: 3, assignee: 4);
      await tester.tap(find.byTooltip('Muat ulang tiket'));
      await tester.pumpAndSettle();
      expect(api.posts, hasLength(1));
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Mulai pengerjaan'),
            )
            .onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'uncertain start keeps the assigned ticket locked until readback advances',
    (tester) async {
      final api = FakeApi();
      api.onPost = (body) {
        if (body['action'] == 'assign') {
          api.row = ticket(status: 'assigned', version: 3, assignee: 4);
          return {'data': api.row};
        }
        throw const ApiFailure('Timeout', uncertain: true);
      };
      await open(tester, api);
      await take(tester);
      expect(
        find.textContaining('Penugasan tercatat. Hasil belum pasti.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Mulai pengerjaan'),
            )
            .onPressed,
        isNull,
      );
      api.row = ticket(status: 'in_progress', version: 4, assignee: 4);
      await tester.tap(find.byTooltip('Muat ulang tiket'));
      await tester.pumpAndSettle();
      expect(api.posts.map((body) => body['action']), ['assign', 'start']);
      expect(find.textContaining('Dalam pengerjaan'), findsOneWidget);
    },
  );

  testWidgets(
    'cached ticket details show an offline warning and cannot be mutated',
    (tester) async {
      final api = FakeApi()..lastOfflineRead.value = DateTime.utc(2026);
      await open(tester, api);
      await tap(tester, 'Proyektor mati');
      expect(
        find.textContaining('Offline: data mungkin usang.'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ambil dan mulai'),
            )
            .onPressed,
        isNull,
      );
      expect(api.posts, isEmpty);
    },
  );

  testWidgets(
    'a stale readback after accepted assignment keeps actions disabled',
    (tester) async {
      final api = FakeApi()
        ..onPost = (_) => {
          'data': ticket(status: 'assigned', version: 3, assignee: 4),
        };
      await open(tester, api);
      await take(tester);
      expect(api.posts, hasLength(1));
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Ambil dan mulai'),
            )
            .onPressed,
        isNull,
      );
    },
  );

  testWidgets('Guru submits the verified create envelope without a device', (
    tester,
  ) async {
    final api = FakeApi();
    api.onPost = (body) {
      api.row = {...ticket(version: 1), ...body};
      return {'data': api.row};
    };
    await open(tester, api, role: 'Guru', id: 8);
    await report(tester);
    expect(api.writePaths, ['/api/tickets']);
    expect(api.posts.single, {
      'title': 'Proyektor mati',
      'description': 'Tidak menyala',
      'type': 'incident',
      'category': 'hardware',
      'impact': 'medium',
      'urgency': 'medium',
    });
    expect(api.reads.last, '/api/tickets/7');
    expect(find.text('Laporan tercatat.'), findsOneWidget);
    expect(find.text('Mulai pengerjaan'), findsNothing);
  });

  testWidgets('uncertain report lists potential matches without resending', (
    tester,
  ) async {
    final api = FakeApi();
    api.onPost = (body) {
      api.row = {...ticket(version: 1), ...body};
      throw const ApiFailure('Timeout', uncertain: true);
    };
    await open(tester, api, role: 'Guru', id: 8);
    await report(tester);
    expect(api.writePaths, ['/api/tickets']);
    expect(find.textContaining('Hasil laporan belum pasti'), findsOneWidget);
    expect(
      find.textContaining('Kemungkinan cocok: TKT-000007'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Muat ulang tiket'));
    await tester.pumpAndSettle();
    expect(api.writePaths, ['/api/tickets']);
  });

  testWidgets(
    'Admin reclassifies using the ticket endpoint and current version',
    (tester) async {
      final api = FakeApi();
      api.onPost = (body) {
        api.row = {...ticket(version: 3), 'category': body['category']};
        return {'data': api.row};
      };
      await open(tester, api, role: 'Admin', id: 9);
      await tap(tester, 'Proyektor mati');
      await tap(tester, 'Ubah klasifikasi');
      await tester.enterText(
        find.byType(TextFormField),
        'Klasifikasi diperiksa',
      );
      await tester.drag(find.byType(ListView), const Offset(0, -200));
      await tester.pumpAndSettle();
      await tap(tester, 'Simpan tindakan');
      expect(api.writePaths, ['/api/tickets/7']);
      expect(api.lastWriteMethod, 'PUT');
      expect(api.posts.single, {
        'note': 'Klasifikasi diperiksa',
        'version': 2,
        'type': 'incident',
        'category': 'hardware',
        'impact': 'medium',
        'urgency': 'medium',
      });
      expect(api.reads.last, '/api/tickets/7');
    },
  );

  testWidgets('Koordinator Lab can assign a technician from server options', (
    tester,
  ) async {
    final api = FakeApi();
    api.onPost = (body) {
      api.row = ticket(status: 'assigned', assignee: 4, version: 3);
      return {'data': api.row};
    };
    await open(tester, api, role: 'Koordinator Lab', id: 9);
    await tap(tester, 'Proyektor mati');
    await tap(tester, 'Tugaskan teknisi');
    await tester.enterText(find.byType(TextFormField), 'Mohon diperiksa');
    await tester.tap(find.byType(DropdownButtonFormField<Object>));
    await tester.pumpAndSettle();
    await tap(tester, 'Teknisi Uji');
    await tap(tester, 'Simpan tindakan');
    expect(api.posts.single, {
      'action': 'assign',
      'assignee_id': 4,
      'version': 2,
      'note': 'Mohon diperiksa',
    });
  });
}
