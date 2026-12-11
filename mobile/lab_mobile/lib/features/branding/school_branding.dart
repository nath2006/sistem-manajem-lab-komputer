import 'dart:convert';
import 'dart:io';

import 'package:lab_mobile/core/api_origin.dart';

Uri? schoolLogo(Object? raw) {
  final origin = apiOrigin;
  if (origin == null || raw is! String || raw.trim().isEmpty) return null;
  final logo = origin.resolveUri(Uri.tryParse(raw.trim()) ?? Uri());
  if (logo.path.isEmpty || logo.path == '/' || logo.userInfo.isNotEmpty) {
    return null;
  }
  if (logo.host.isEmpty) return null;
  return logo.scheme == 'https' ||
          (logo.scheme == 'http' && logo.origin == origin.origin)
      ? logo
      : null;
}

Future<Object?> fetchSchoolSettings() async {
  final origin = apiOrigin;
  if (origin == null) return null;
  final client = HttpClient();
  try {
    return await (() async {
      final request = await client.getUrl(
        origin.resolve('/api/settings/public'),
      );
      request.followRedirects = false;
      final response = await request.close();
      if (response.statusCode != HttpStatus.ok) return null;
      return jsonDecode(await utf8.decoder.bind(response).join());
    })().timeout(const Duration(seconds: 5));
  } finally {
    client.close(force: true);
  }
}
