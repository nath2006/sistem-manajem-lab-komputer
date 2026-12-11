import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/inventory/inventory_screen.dart';

const _pc = {
  'perangkat_id': 7,
  'nama_perangkat': 'PC Praktik',
  'lab_id': 2,
  'nama_lab': 'Lab Timur',
  'status': 'Rusak',
  'spesifikasi': 'RAM 8 GB',
};

class _InventoryApi extends MobileApi {
  final reads = <String>[];
  final writes = <(String, String, Map<String, Object?>)>[];
  ApiFailure? writeFailure;
  ApiFailure? labFailure;
  ApiFailure? assetsFailure;

  @override
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    reads.add(path);
    if (path == '/api/lab' && labFailure != null) throw labFailure!;
    if (path == '/api/assets' && assetsFailure != null) throw assetsFailure!;
    return switch (path) {
      '/api/perangkat' => {
        'data': [
          _pc,
          {'perangkat_id': 9, 'nama_perangkat': 'PC Barat', 'lab_id': 3},
          {'perangkat_id': 8, 'nama_perangkat': 'Printer TU', 'lab_id': null},
        ],
      },
      '/api/lab' => {
        'data': [
          {'lab_id': 2, 'nama_lab': 'Lab Timur', 'kepala_lab_id': 10},
          {'lab_id': 3, 'nama_lab': 'Lab Barat', 'kepala_lab_id': 11},
        ],
      },
      '/api/assets' => {
        'data': [
          {
            'perangkat_id': 8,
            'nama_perangkat': 'Printer TU',
            'penggunaan': 'Operasional',
            'lokasi': 'Tata Usaha',
            'status': 'Baik',
          },
        ],
      },
      _ => throw StateError('Unexpected read: $path'),
    };
  }

  @override
  Future<Object?> post(String path, Map<String, Object?> body) =>
      _write('POST', path, body);

  @override
  Future<Object?> put(String path, Map<String, Object?> body) =>
      _write('PUT', path, body);

  Future<Object?> _write(
    String method,
    String path,
    Map<String, Object?> body,
  ) async {
    writes.add((method, path, body));
    if (writeFailure case final ApiFailure failure) throw failure;
    return {
      'data': {'perangkat_id': 7, ...body},
    };
  }
}

Future<void> _open(WidgetTester tester, _InventoryApi api, String role) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: InventoryScreen(
          api: api,
          session: Session(name: 'Uji', role: role, token: 'mock', userId: 10),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Teknisi browses both inventories without write controls', (
    tester,
  ) async {
    final api = _InventoryApi();
    addTearDown(api.dispose);
    await _open(tester, api, 'Teknisi');
    expect(find.text('PC Praktik'), findsOneWidget);
    expect(find.text('Printer TU'), findsNothing);
    expect(find.text('Tambah perangkat'), findsNothing);
    expect(
      find.text('Teknisi tidak dapat menambah atau mengubah perangkat.'),
      findsOneWidget,
    );
    await tester.tap(find.text('PC Praktik'));
    await tester.pumpAndSettle();
    expect(find.text('Spesifikasi: RAM 8 GB'), findsOneWidget);
    expect(find.text('Ubah perangkat'), findsNothing);
    await tester.tap(find.text('Aset sekolah'));
    await tester.pumpAndSettle();
    expect(find.text('Printer TU'), findsOneWidget);
    expect(api.reads, ['/api/perangkat', '/api/assets']);
  });

  testWidgets('Kepala Lab creates only in an owned lab', (tester) async {
    final api = _InventoryApi();
    addTearDown(api.dispose);
    await _open(tester, api, 'Kepala Lab');
    await tester.tap(find.text('PC Barat'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah perangkat'), findsNothing);
    await tester.tap(find.text('Tambah perangkat'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nama perangkat wajib diisi.'), findsOneWidget);
    expect(api.writes, isEmpty);
    await tester.tap(find.text('Lab Timur'));
    await tester.pumpAndSettle();
    expect(find.text('Lab Barat'), findsNothing);
    await tester.tap(find.text('Lab Timur').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '  PC Baru  ');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final (method, path, body) = api.writes.single;
    expect((method, path), ('POST', '/api/perangkat/create'));
    expect(body, {
      'nama_perangkat': 'PC Baru',
      'spesifikasi': null,
      'nomor_inventaris': null,
      'lab_id': 2,
    });
    expect(api.reads.where((path) => path == '/api/perangkat'), hasLength(2));
  });

  testWidgets('Admin updates metadata without changing maintenance condition', (
    tester,
  ) async {
    final api = _InventoryApi();
    addTearDown(api.dispose);
    await _open(tester, api, 'Admin');
    await tester.tap(find.text('PC Praktik'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ubah perangkat'));
    await tester.pumpAndSettle();
    expect(find.text('Kondisi: Rusak'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).first, 'PC Diperbarui');
    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final (method, path, body) = api.writes.single;
    expect((method, path), ('PUT', '/api/perangkat/update/7'));
    expect(body, {'nama_perangkat': 'PC Diperbarui', 'spesifikasi': null});
  });

  testWidgets('Uncertain writes require a read, never an automatic resend', (
    tester,
  ) async {
    final api = _InventoryApi()
      ..writeFailure = const ApiFailure('Timeout', uncertain: true);
    addTearDown(api.dispose);
    await _open(tester, api, 'Kepala Lab');
    await tester.tap(find.text('Tambah perangkat'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'PC Baru');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Simpan'))
          .onPressed,
      isNull,
    );
    expect(find.text('PC Baru'), findsOneWidget);
    await tester.tap(find.text('Periksa inventaris'));
    await tester.pumpAndSettle();
    expect(api.reads.where((path) => path == '/api/perangkat'), hasLength(2));
    expect(find.text('Tambah perangkat'), findsNothing);
    expect(find.text('Saya sudah memeriksa hasil'), findsOneWidget);
    expect(api.writes, hasLength(1));
  });

  testWidgets('Offline device reads do not enable writes or fetch lab scope', (
    tester,
  ) async {
    final api = _InventoryApi()..lastOfflineRead.value = DateTime(2026, 12, 10);
    addTearDown(api.dispose);
    await _open(tester, api, 'Admin');
    expect(find.text('PC Praktik'), findsOneWidget);
    expect(find.textContaining('Offline. Data mungkin usang.'), findsOneWidget);
    expect(find.text('Tambah perangkat'), findsNothing);
    expect(api.reads, ['/api/perangkat']);
  });

  testWidgets('Refreshing recovers lab scope without losing read access', (
    tester,
  ) async {
    final api = _InventoryApi()
      ..labFailure = const ApiFailure(
        'Akses ditolak oleh server.',
        status: 403,
      );
    addTearDown(api.dispose);
    await _open(tester, api, 'Admin');
    expect(find.text('PC Praktik'), findsOneWidget);
    expect(find.textContaining('Akses ditolak oleh server.'), findsOneWidget);
    expect(find.text('Tambah perangkat'), findsNothing);
    api.labFailure = null;
    await tester.tap(find.byTooltip('Muat ulang inventaris'));
    await tester.pumpAndSettle();
    expect(find.text('Tambah perangkat'), findsOneWidget);
    expect(api.reads.where((path) => path == '/api/lab'), hasLength(2));
  });

  testWidgets('Unavailable asset schema leaves lab browsing available', (
    tester,
  ) async {
    final api = _InventoryApi()
      ..assetsFailure = const ApiFailure(
        'Unavailable',
        status: 503,
        data: {'code': 'ASSET_SCHEMA_REQUIRED'},
      );
    addTearDown(api.dispose);
    await _open(tester, api, 'Teknisi');
    await tester.tap(find.text('Aset sekolah'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Inventaris aset belum tersedia'),
      findsOneWidget,
    );
    await tester.tap(find.text('Perangkat lab'));
    await tester.pumpAndSettle();
    expect(find.text('PC Praktik'), findsOneWidget);
  });
}
