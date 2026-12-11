import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:lab_mobile/core/api_origin.dart';

class Session {
  const Session({
    required this.name,
    required this.role,
    required this.token,
    this.userId = 0,
  });

  final String name;
  final String role;
  final String token;
  final int userId;
}

Future<Session> signIn(String username, String password) {
  return _authRequest('/api/auth/login', (request) async {
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({'username': username, 'password': password}));
    final response = await request.close();
    if (response.statusCode == HttpStatus.unauthorized) {
      throw const AuthFailure('Nama pengguna atau kata sandi salah.');
    }
    if (response.statusCode != HttpStatus.ok) {
      throw const AuthFailure('Server belum bisa memproses masuk. Coba lagi.');
    }
    final data = jsonDecode(await utf8.decoder.bind(response).join());
    if (data
        case {
          'token': final String token,
          'fullName': final String name,
          'role': final String role,
          'userId': final int userId,
        }
        when userId > 0 &&
            RegExp(r'^[\w-]+\.[\w-]+\.[\w-]+$').hasMatch(token) &&
            const {
              'Admin',
              'Kepala Lab',
              'Koordinator Lab',
              'Teknisi',
              'Guru',
            }.contains(role)) {
      return Session(name: name, role: role, token: token, userId: userId);
    }
    throw const AuthFailure('Respons masuk tidak dikenali.');
  });
}

Future<void> signOut(String token) {
  return _authRequest('/api/auth/logout', (request) async {
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw const AuthFailure('Server tidak mengonfirmasi keluar.');
    }
    await response.drain<void>();
  });
}

Future<T> _authRequest<T>(
  String path,
  Future<T> Function(HttpClientRequest) send,
) async {
  final origin = apiOrigin;
  if (origin == null) throw const AuthFailure('Alamat server belum diatur.');
  final client = HttpClient();
  try {
    return await (() async {
      final request = await client.postUrl(origin.resolve(path));
      request.followRedirects = false;
      return send(request);
    })().timeout(const Duration(seconds: 10));
  } on IOException {
    throw const AuthFailure('Server tidak dapat dijangkau. Periksa koneksi.');
  } on TimeoutException {
    throw const AuthFailure('Server terlalu lama merespons. Coba lagi.');
  } on FormatException {
    throw const AuthFailure('Respons server tidak dikenali.');
  } finally {
    client.close(force: true);
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;
}
