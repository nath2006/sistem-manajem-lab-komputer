import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/core/api_origin.dart';

const _storage = FlutterSecureStorage();

String? _key(Session session) {
  final origin = apiOrigin;
  if (origin == null || session.userId < 1) return null;
  return 'booking-v1:${origin.origin}:${session.userId}';
}

Future<List<Map<String, Object?>>> loadBookingDraft(Session session) async {
  final key = _key(session);
  if (key == null) return [];
  final value = await _storage.read(key: key);
  if (value == null) return [];
  final decoded = jsonDecode(value);
  if (decoded is! List) throw const FormatException('Draft tidak valid.');
  return decoded.map((item) => Map<String, Object?>.from(item as Map)).toList();
}

Future<void> saveBookingDraft(
  Session session,
  List<Map<String, Object?>> rows,
) async {
  final key = _key(session);
  if (key == null) return;
  if (rows.isEmpty) {
    await _storage.delete(key: key);
  } else {
    await _storage.write(key: key, value: jsonEncode(rows));
  }
}
