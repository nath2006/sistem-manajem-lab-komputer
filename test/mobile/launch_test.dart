import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/app/app.dart';
import 'package:lab_mobile/theme/web_theme.dart';

void main() {
  testWidgets(
    'workspace cannot be operated while logout checks drafts',
    (tester) async {
      const channel = MethodChannel(
        'plugins.it_nomads.com/flutter_secure_storage',
      );
      final messenger = tester.binding.defaultBinaryMessenger;
      final draft = Completer<String?>();
      var reads = 0;
      var exits = 0;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method != 'read') return null;
        reads++;
        return draft.future;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MainApp(
          loadSettings: () async => {'data': <String, Object?>{}},
          authenticate: (_, _) async => const Session(
            name: 'Guru Uji',
            role: 'Guru',
            token: 'uji',
            userId: 8,
          ),
          endSession: (_) async {
            exits++;
          },
        ),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.first, 'guru-uji');
      await tester.enterText(fields.last, 'uji');
      await tester.tap(find.text('Masuk'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Profil'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      expect(reads, 1);
      expect(exits, 0);
      final navigation = find.byType(NavigationBar);
      await tester.tap(
        find.descendant(of: navigation, matching: find.text('Tiket')),
        warnIfMissed: false,
      );
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navigation).selectedIndex, 0);
      draft.complete();
      await tester.pumpAndSettle();
      expect(exits, 1);
      expect(find.text('Masuk ke akun'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    skip: !const bool.hasEnvironment('API_ORIGIN'),
  );

  test('school primary matches the web token fixtures', () {
    const fixtures = {
      '#800000': 0xff6e1212,
      '#FFFF00': 0xff7c5d14,
      '#FAFAFA': 0xff636363,
      '#000000': 0xff000000,
      '#2563EB': 0xff1f50bd,
      '#16A34A': 0xff127135,
      '#FF0000': 0xffbd1f1f,
      'invalid': 0xff6e1212,
    };
    for (final fixture in fixtures.entries) {
      expect(
        schoolPrimary(fixture.key),
        Color(fixture.value),
        reason: fixture.key,
      );
    }
  });
  testWidgets('shows the lab entry point and responds to Masuk', (
    tester,
  ) async {
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke akun'), findsOneWidget);
    final context = tester.element(find.byType(Scaffold));
    expect(Theme.of(context).colorScheme.primary, const Color(0xff6e1212));
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Nama pengguna wajib diisi.'), findsOneWidget);
  });

  testWidgets('public settings apply the school name and web primary', (
    tester,
  ) async {
    await tester.pumpWidget(
      MainApp(
        loadSettings: () async => {
          'data': {'school_name': 'Sekolah Uji', 'primary_color': '#FFFF00'},
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sekolah Uji'), findsOneWidget);
    final context = tester.element(find.byType(Scaffold));
    expect(Theme.of(context).colorScheme.primary, const Color(0xff7c5d14));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('brand changes on resume and while open without resetting form', (
    tester,
  ) async {
    Object? color = '#2563EB';
    var failure = false;
    var requests = 0;
    await tester.pumpWidget(
      MainApp(
        loadSettings: () async {
          requests++;
          if (failure) throw const FormatException('invalid response');
          return {
            'data': {'primary_color': color},
          };
        },
      ),
    );
    await tester.pumpAndSettle();
    Color primary() =>
        Theme.of(tester.element(find.byType(Scaffold))).colorScheme.primary;
    expect(primary(), const Color(0xff1f50bd));
    await tester.enterText(find.byType(TextFormField).first, 'guru-uji');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    color = '#16A34A';
    final before = requests;
    await tester.pump(const Duration(seconds: 30));
    expect(requests, before);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(primary(), const Color(0xff127135));
    expect(find.text('guru-uji'), findsOneWidget);

    color = '#FFFF00';
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(primary(), const Color(0xff7c5d14));
    color = 'bukan warna';
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(primary(), const Color(0xff7c5d14));
    failure = true;
    await tester.pump(const Duration(seconds: 30));
    await tester.pumpAndSettle();
    expect(primary(), const Color(0xff7c5d14));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('rejected login stays on form; valid session can exit locally', (
    tester,
  ) async {
    await tester.pumpWidget(
      MainApp(
        authenticate: (username, password) async {
          expect(username, 'guru-uji');
          if (password == 'salah')
            throw const AuthFailure('Kredensial ditolak.');
          return const Session(
            name: 'Guru Uji',
            role: 'Guru',
            token: 'token-uji',
          );
        },
        endSession: (token) async {
          expect(token, 'token-uji');
          throw const AuthFailure('Server offline.');
        },
      ),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.first, 'guru-uji');
    await tester.enterText(fields.last, 'salah');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Kredensial ditolak.'), findsOneWidget);
    expect(find.text('Keluar'), findsNothing);
    await tester.enterText(fields.last, 'benar');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Guru Uji - Guru'), findsOneWidget);
    expect(find.text('Akses cepat'), findsOneWidget);
    expect(find.text('Jadwal laboratorium'), findsOneWidget);
    expect(find.text('Inventaris'), findsNothing);
    await tester.tap(find.byTooltip('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Guru Uji - Guru'), findsNothing);
    expect(
      find.text('Sudah keluar di perangkat ini. Server tidak mengonfirmasi.'),
      findsOneWidget,
    );
    expect(find.text('Masuk'), findsOneWidget);
  });

  testWidgets(
    'sign in fits a narrow screen with large text and password toggle',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 1.4;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const MainApp());
      final show = find.byTooltip('Tampilkan kata sandi');
      await tester.ensureVisible(show);
      await tester.tap(show);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Sembunyikan kata sandi'), findsOneWidget);
      final submit = find.text('Masuk');
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('Nama pengguna wajib diisi.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
