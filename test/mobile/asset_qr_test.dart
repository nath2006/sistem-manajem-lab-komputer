import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/asset_qr/asset_qr_screen.dart';

const id = 'c1b9b5dd-5d37-42c1-86eb-a181073139e0';

class QrApi extends MobileApi {
  final paths = <String>[];
  ApiFailure? failure;

  @override
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    paths.add(path);
    if (failure case final error?) throw error;
    return {
      'data': {
        'nama_perangkat': 'Komputer Uji',
        'nama_lab': 'Lab Uji',
        'spesifikasi': '<b>teks polos</b>',
        'harga_beli': 'Khusus pengadaan',
      },
    };
  }
}

Future<void> submitId(WidgetTester tester, String value) async {
  await tester.enterText(find.byType(TextField), value);
  await tester.tap(find.text('Cari aset'));
  await tester.pumpAndSettle();
}

void main() {
  test('accepts the web-issued QR at the configured deployment base', () {
    final base = Uri.parse('https://school.example/lab/');
    expect(
      scannedAssetId('https://school.example/lab/verifikasi-aset/$id', base),
      id,
    );
    expect(
      scannedAssetId('https://school.example/verifikasi-aset/$id', base),
      isNull,
    );
  });

  test('rejects every scan outside the exact issued URL shape', () {
    const path = '/verifikasi-aset/$id';
    final base = Uri.parse('https://school.example');
    for (final payload in [
      id,
      path,
      'http://school.example$path',
      'https://school.example:444$path',
      'https://evil.example$path',
      'https://school.example.evil.example$path',
      'https://school.example@evil.example$path',
      'https://@school.example$path',
      'https://school.example$path?',
      'https://school.example$path#',
      'https://school.example$path/private',
      'https://school.example$path/',
      'https://school.example/folder/..$path',
      'https://school.example/verifikasi-aset/%63${id.substring(1)}',
      'https://school.example/verifikasi-aset/${id.toUpperCase()}',
      'https://school.example/verifikasi-aset/${id.replaceFirst('-4', '-3')}',
    ]) {
      expect(scannedAssetId(payload, base), isNull, reason: payload);
    }
    expect(scannedAssetId('https://school.example$path', null), isNull);
  });

  testWidgets(
    'manual fallback validates before querying and shows public fields only',
    (tester) async {
      final api = QrApi();
      addTearDown(api.dispose);
      await tester.pumpWidget(MaterialApp(home: AssetQrScreen(api: api)));
      await submitId(tester, '$id/private');
      expect(api.paths, isEmpty);
      expect(find.text('Masukkan UUID aset yang valid.'), findsOneWidget);

      await submitId(tester, id);
      expect(api.paths, ['/api/asset-qr/$id']);
      expect(find.text('Komputer Uji'), findsOneWidget);
      expect(find.text('Lab Uji'), findsOneWidget);
      expect(find.text('<b>teks polos</b>'), findsOneWidget);
      expect(find.text('Khusus pengadaan'), findsNothing);
    },
  );

  for (final (failure, message) in [
    (const ApiFailure('not found', status: 404), 'Aset tidak ditemukan.'),
    (
      const ApiFailure(
        'schema required',
        status: 503,
        data: {'code': 'QR_SCHEMA_REQUIRED'},
      ),
      'Layanan QR belum siap di server. Hubungi pengelola lab.',
    ),
    (
      const ApiFailure('Server tidak dapat dijangkau. Periksa koneksi.'),
      'Server tidak dapat dijangkau. Periksa koneksi.',
    ),
  ]) {
    testWidgets('does not reuse old detail when lookup fails: $message', (
      tester,
    ) async {
      final api = QrApi();
      addTearDown(api.dispose);
      await tester.pumpWidget(MaterialApp(home: AssetQrScreen(api: api)));
      await submitId(tester, id);
      expect(find.text('Komputer Uji'), findsOneWidget);
      api.failure = failure;
      await submitId(tester, id);
      expect(find.text(message), findsOneWidget);
      expect(find.text('Komputer Uji'), findsNothing);
      expect(api.paths, ['/api/asset-qr/$id', '/api/asset-qr/$id']);
      if (failure.status != 404) {
        api.failure = null;
        await tester.tap(find.text('Coba lagi'));
        await tester.pumpAndSettle();
        expect(find.text('Komputer Uji'), findsOneWidget);
      }
    });
  }

  testWidgets(
    'rejects a foreign camera payload and guides denied permission',
    (tester) async {
      final api = QrApi();
      addTearDown(api.dispose);
      const scanner = MethodChannel(
        'dev.steenbakker.mobile_scanner/scanner/method',
      );
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(scanner, (
        call,
      ) async {
        return switch (call.method) {
          'state' => 0,
          'request' => false,
          _ => null,
        };
      });
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          scanner,
          null,
        );
      });

      await tester.pumpWidget(MaterialApp(home: AssetQrScreen(api: api)));
      await tester.tap(find.text('Pindai dengan kamera'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Izin kamera ditolak'), findsOneWidget);
      final onDetect = tester
          .widget<MobileScanner>(find.byType(MobileScanner))
          .onDetect!;
      onDetect(
        const BarcodeCapture(
          barcodes: [
            Barcode(
              format: BarcodeFormat.qrCode,
              rawValue: 'https://evil.example/verifikasi-aset/$id',
            ),
          ],
        ),
      );
      await tester.pump();
      expect(find.text('QR aset tidak dikenali.'), findsOneWidget);
      expect(api.paths, isEmpty);
      onDetect(
        const BarcodeCapture(
          barcodes: [
            Barcode(
              format: BarcodeFormat.qrCode,
              rawValue: 'https://school.example/verifikasi-aset/$id',
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(api.paths, ['/api/asset-qr/$id']);
      expect(find.byType(MobileScanner), findsNothing);
      expect(find.text('Komputer Uji'), findsOneWidget);
    },
    skip:
        const String.fromEnvironment('QR_PUBLIC_ORIGIN') !=
        'https://school.example',
  );
}
