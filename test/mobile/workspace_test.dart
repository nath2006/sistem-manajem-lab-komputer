import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lab_mobile/app/workspace_screen.dart';
import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/theme/web_theme.dart';

import 'tickets_test.dart' as tickets;

class _WorkspaceApi extends MobileApi {
  _WorkspaceApi({this.fails = false});

  bool fails;
  final reads = <String>[];
  final ticketApi = tickets.FakeApi()..empty = true;

  @override
  Future<Object?> post(String path, Map<String, Object?> body) =>
      ticketApi.post(path, body);

  @override
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    reads.add(path);
    if (path == '/api/dashboard/insights') {
      if (fails) throw const ApiFailure('Data tidak tersedia.');
      return {
        'data': {
          'tickets': {
            'available': true,
            'rows': [
              {'label': 'new', 'count': 3},
              {'label': 'closed', 'count': 2},
            ],
          },
          'assets': null,
        },
      };
    }
    if (path.startsWith('/api/tickets'))
      return ticketApi.get(path, query: query);
    throw StateError('Unexpected read $path');
  }
}

Future<void> _mount(
  WidgetTester tester,
  _WorkspaceApi api,
  String role, {
  VoidCallback? onExit,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: webTheme(schoolPrimary('#FFFF00')),
      home: SessionWorkspace(
        school: 'Sekolah Uji',
        session: Session(name: 'Penguji', role: role, token: 'test', userId: 8),
        api: api,
        onExit: onExit ?? () {},
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'logout guards pending and uncertain ticket writes from Beranda',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 950));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = _WorkspaceApi();
      addTearDown(api.dispose);
      final response = Completer<Object?>();
      api.ticketApi.onPost = (_) => response.future;
      var exits = 0;
      await _mount(tester, api, 'Guru', onExit: () => exits++);
      Finder tab(String name) => find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(name),
      );
      await tester.tap(tab('Tiket'));
      await tester.pumpAndSettle();
      await tickets.tap(tester, 'Laporkan tiket');
      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Proyektor mati',
      );
      await tester.enterText(find.byType(TextFormField).at(1), 'Tidak menyala');
      await tester.pumpAndSettle();
      final submit = find.text('Kirim laporan');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pump();
      expect(api.ticketApi.posts, hasLength(1));
      await tester.tap(tab('Beranda'));
      await tester.pumpAndSettle();
      Future<void> logout() async {
        await tester.tap(find.byTooltip('Profil'));
        await tester.pumpAndSettle();
        await tickets.tap(tester, 'Keluar');
      }

      await logout();
      expect(exits, 0);
      expect(
        find.text('Tiket masih diproses. Tunggu hingga selesai.'),
        findsOneWidget,
      );
      response.completeError(const ApiFailure('Waktu habis', uncertain: true));
      await tester.pumpAndSettle();
      await logout();
      expect(exits, 0);
      expect(find.textContaining('jangan kirim ulang'), findsOneWidget);
      await tickets.tap(tester, 'Batal');
      await logout();
      await tickets.tap(tester, 'Tetap keluar');
      expect(exits, 1);
      expect(api.ticketApi.posts, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('top profile opens a replayable guide without changing tabs', (
    tester,
  ) async {
    final api = _WorkspaceApi();
    addTearDown(api.dispose);
    await _mount(tester, api, 'Guru');
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Keluar'), findsOneWidget);
    await tester.tap(find.text('Panduan aplikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 1 dari 6'), findsOneWidget);
    await tester.tap(find.text('Lanjut'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 2 dari 6'), findsOneWidget);
    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Panduan aplikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Langkah 1 dari 6'), findsOneWidget);
    expect(api.reads, ['/api/dashboard/insights']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('polls only the visible workspace tab every 30 seconds', (
    tester,
  ) async {
    final api = _WorkspaceApi();
    addTearDown(api.dispose);
    await _mount(tester, api, 'Guru');
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(
      api.reads.where((path) => path == '/api/dashboard/insights'),
      hasLength(2),
    );
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Tiket'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(
      api.reads.where((path) => path == '/api/dashboard/insights'),
      hasLength(2),
    );
    expect(api.reads.where((path) => path == '/api/tickets'), hasLength(2));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Guru starts on dashboard and tabs keep one mounted ticket list',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 740);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final api = _WorkspaceApi();
      addTearDown(api.dispose);
      await _mount(tester, api, 'Guru');
      final bar = find.byType(NavigationBar);
      expect(tester.widget<NavigationBar>(bar).selectedIndex, 0);
      expect(
        tester.widget<NavigationBar>(bar).indicatorColor,
        const Color(0xff7c5d14),
      );
      expect(find.text('Ringkasan data'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(api.reads, ['/api/dashboard/insights']);
      final tickets = find.descendant(of: bar, matching: find.text('Tiket'));
      await tester.tap(tickets);
      await tester.pumpAndSettle();
      expect(find.text('Belum ada tiket.'), findsOneWidget);
      await tester.tap(
        find.descendant(of: bar, matching: find.text('Beranda')),
      );
      await tester.pumpAndSettle();
      await tester.tap(tickets);
      await tester.pumpAndSettle();
      expect(api.reads.where((path) => path == '/api/tickets'), hasLength(1));
      await tester.tap(
        find.descendant(of: bar, matching: find.text('Lainnya')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pengajuan laboratorium'), findsOneWidget);
      expect(find.text('Pindai QR aset'), findsOneWidget);
      expect(find.text('Inventaris'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Teknisi sees the inventory tab and can retry a dashboard error',
    (tester) async {
      final api = _WorkspaceApi(fails: true);
      addTearDown(api.dispose);
      await _mount(tester, api, 'Teknisi');
      expect(find.text('Data tidak tersedia.'), findsOneWidget);
      expect(find.text('Inventaris'), findsOneWidget);
      expect(find.text('Jadwal'), findsNothing);
      expect(find.text('5'), findsNothing);
      api.fails = false;
      await tester.tap(find.text('Coba lagi'));
      await tester.pumpAndSettle();
      expect(find.text('5'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
