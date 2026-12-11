import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:lab_mobile/core/api.dart';

void main() {
  test(
    'network fallback is scoped to the same account and cached URI',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final origin = Uri.parse('http://127.0.0.1:${server.port}');
      Future<dynamic>? closing;
      Future<dynamic> close() => closing ??= server.close(force: true);
      addTearDown(close);
      final api = MobileApi(origin: origin, token: 'account-one');
      final other = MobileApi(origin: origin, token: 'account-two');
      addTearDown(api.dispose);
      addTearDown(other.dispose);
      server.listen((request) async {
        request.response.write(
          jsonEncode({
            'authorization': request.headers.value('authorization'),
            'lab': request.uri.queryParameters['lab_id'],
          }),
        );
        await request.response.close();
      });
      const query = {'lab_id': '1'};
      expect(await api.get('/api/jadwal-lab', query: query), {
        'authorization': 'Bearer account-one',
        'lab': '1',
      });
      await close();
      expect(await api.get('/api/jadwal-lab', query: query), isA<Map>());
      expect(api.lastOfflineRead.value, isNotNull);
      await expectLater(
        other.get('/api/jadwal-lab', query: query),
        throwsA(isA<ApiFailure>()),
      );
      await expectLater(
        api.get('/api/jadwal-lab', query: {'lab_id': '2'}),
        throwsA(isA<ApiFailure>()),
      );
    },
  );

  test(
    'QR request has no bearer and no-store responses cannot be read offline',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final api = MobileApi(
        origin: Uri.parse('http://127.0.0.1:${server.port}'),
        token: 'account-one',
      );
      Future<dynamic>? closing;
      Future<dynamic> close() => closing ??= server.close(force: true);
      addTearDown(close);
      addTearDown(api.dispose);
      server.listen((request) async {
        request.response.headers.set('Cache-Control', 'private, no-store');
        request.response.write(
          jsonEncode({'authorization': request.headers.value('authorization')}),
        );
        await request.response.close();
      });
      expect(await api.get('/api/asset-qr/public'), {'authorization': null});
      expect(await api.get('/api/perangkat'), {
        'authorization': 'Bearer account-one',
      });
      await close();
      await expectLater(api.get('/api/perangkat'), throwsA(isA<ApiFailure>()));
      expect(api.lastOfflineRead.value, isNull);
    },
  );

  test('fresh data clears the offline marker after reconnection', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final api = MobileApi(
      origin: Uri.parse('http://127.0.0.1:${server.port}'),
      token: 'account-one',
    );
    addTearDown(api.dispose);
    var offline = false;
    var revision = 1;
    server.listen((request) async {
      if (offline) {
        (await request.response.detachSocket(writeHeaders: false)).destroy();
        return;
      }
      request.response.write(jsonEncode({'revision': revision}));
      await request.response.close();
    });
    expect(await api.get('/api/tickets'), {'revision': 1});
    offline = true;
    expect(await api.get('/api/tickets'), {'revision': 1});
    expect(api.lastOfflineRead.value, isNotNull);
    offline = false;
    revision = 2;
    expect(await api.get('/api/tickets'), {'revision': 2});
    expect(api.lastOfflineRead.value, isNull);
  });
}
