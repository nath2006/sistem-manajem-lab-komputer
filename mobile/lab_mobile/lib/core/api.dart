import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:lab_mobile/core/api_origin.dart';

class ApiFailure implements Exception {
  const ApiFailure(
    this.message, {
    this.status,
    this.data,
    this.uncertain = false,
  });

  final int? status;
  final String message;
  final Object? data;
  final bool uncertain;
}

class MobileApi {
  MobileApi({this.token, this.onUnauthorized, Uri? origin})
    : _origin = origin ?? apiOrigin;

  final Uri? _origin;
  final String? token;
  final VoidCallback? onUnauthorized;
  final _cache = <Uri, ({Object? data, DateTime at})>{};
  final lastOfflineRead = ValueNotifier<DateTime?>(null);
  final _client = HttpClient();
  bool _closed = false;
  int _cacheEpoch = 0;

  void clearOfflineIndicator() {
    if (!_closed) lastOfflineRead.value = null;
  }

  void dispose() {
    if (_closed) return;
    _closed = true;
    _client.close(force: true);
    _cache.clear();
    lastOfflineRead.dispose();
  }

  Future<Object?> get(String path, {Map<String, String>? query}) =>
      _request('GET', path, query: query);

  Future<Object?> post(String path, Map<String, Object?> body) =>
      _request('POST', path, body: body);

  Future<Object?> put(String path, Map<String, Object?> body) =>
      _request('PUT', path, body: body);

  Future<Object?> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
  }) async {
    if (_closed) throw const ApiFailure('Sesi sudah berakhir.');
    final origin = _origin;
    if (origin == null) throw const ApiFailure('Alamat server belum diatur.');
    if (!path.startsWith('/api/') || path.contains('..')) {
      throw const ApiFailure('Alamat layanan tidak valid.');
    }
    final uri = origin.replace(path: path, queryParameters: query);
    final reading = method == 'GET';
    final public =
        path.startsWith('/api/asset-qr/') || path == '/api/settings/public';
    final cacheable =
        reading &&
        token != null &&
        const {
          '/api/lab',
          '/api/jadwal-lab',
          '/api/pengajuan/status',
          '/api/tickets',
          '/api/perangkat',
          '/api/assets',
        }.contains(path);
    if (!reading) {
      _cacheEpoch++;
      _cache.clear();
      lastOfflineRead.value = null;
    }
    final epoch = _cacheEpoch;
    var sent = false;
    var timedOut = false;
    HttpClientRequest? activeRequest;
    try {
      return await (() async {
        final request = await _client.openUrl(method, uri);
        if (timedOut || _closed) {
          request.abort();
          throw const ApiFailure('Permintaan dibatalkan.');
        }
        activeRequest = request;
        request.followRedirects = false;
        request.headers.set(HttpHeaders.acceptHeader, 'application/json');
        if (!public && token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
        if (body != null) {
          request.headers.contentType = ContentType.json;
          request.write(jsonEncode(body));
        }
        sent = true;
        final response = await request.close();
        final status = response.statusCode;
        final noStore = (response.headers[HttpHeaders.cacheControlHeader] ?? [])
            .any((value) => value.toLowerCase().contains('no-store'));
        if (noStore) _cache.remove(uri);
        if (status == HttpStatus.unauthorized && !public && !_closed) {
          _cacheEpoch++;
          _cache.clear();
          scheduleMicrotask(() {
            if (!_closed) onUnauthorized?.call();
          });
        }
        final text = await utf8.decoder.bind(response).join();
        final ok = status >= 200 && status < 300;
        Object? data;
        try {
          if (text.isNotEmpty) data = jsonDecode(text);
        } on FormatException {
          if (ok) rethrow;
        }
        if (!ok) {
          if (status == 403 || status == 404) _cache.remove(uri);
          throw _httpFailure(
            status,
            data,
            uncertain: !reading && status >= 500,
          );
        }
        if (!_closed && !timedOut) {
          lastOfflineRead.value = null;
          if (cacheable && !noStore && epoch == _cacheEpoch) {
            // ponytail: bounded per-session cache, not a persistent database.
            if (_cache.length >= 24) _cache.remove(_cache.keys.first);
            _cache[uri] = (data: data, at: DateTime.now());
          }
        }
        return data;
      })().timeout(const Duration(seconds: 10));
    } on TimeoutException {
      timedOut = true;
      activeRequest?.abort();
      return _onConnectionFailure(uri, reading, sent);
    } on IOException {
      return _onConnectionFailure(uri, reading, sent);
    } on FormatException {
      throw ApiFailure(
        'Respons server tidak dikenali.',
        uncertain: !reading && sent,
      );
    }
  }

  Object? _onConnectionFailure(Uri uri, bool reading, bool sent) {
    final cached = reading && !_closed ? _cache[uri] : null;
    if (cached != null) {
      lastOfflineRead.value = cached.at;
      return cached.data;
    }
    throw ApiFailure(
      !reading && sent
          ? 'Hasil belum pasti. Periksa status server sebelum mengulang.'
          : 'Server tidak dapat dijangkau. Periksa koneksi.',
      uncertain: !reading && sent,
    );
  }
}

ApiFailure _httpFailure(int status, Object? data, {required bool uncertain}) {
  final detail = data is Map ? data['message'] ?? data['error'] : null;
  return ApiFailure(
    switch (status) {
      401 => 'Sesi berakhir. Silakan masuk kembali.',
      403 => 'Akses ditolak oleh server.',
      404 => 'Data atau layanan tidak ditemukan.',
      409 => 'Data telah berubah atau berbenturan. Periksa status terbaru.',
      400 when detail is String && detail.length <= 250 => detail,
      _ when uncertain =>
        'Hasil belum pasti. Periksa status server sebelum mengulang.',
      _ => 'Server belum dapat memproses permintaan ($status).',
    },
    status: status,
    data: data,
    uncertain: uncertain,
  );
}
