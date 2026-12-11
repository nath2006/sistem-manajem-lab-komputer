import 'package:flutter/foundation.dart';

Uri? get apiOrigin {
  final uri = Uri.tryParse(const String.fromEnvironment('API_ORIGIN'));
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      (uri.path.isNotEmpty && uri.path != '/')) {
    return null;
  }
  return uri.scheme == 'https' ||
          (kDebugMode && uri.scheme == 'http' && uri.host == '10.0.2.2')
      ? uri
      : null;
}
