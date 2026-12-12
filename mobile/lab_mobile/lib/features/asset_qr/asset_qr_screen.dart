import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:lab_mobile/core/visible_refresh.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/api_origin.dart' show apiOrigin;

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);
final _qrUrl = RegExp(r'^(https?://[^/?#@\\\s]+)(/[^?#\\\s]*)$');

bool _validBase(Uri? uri) =>
    uri != null &&
    (uri.scheme == 'https' || uri.scheme == 'http') &&
    uri.host.isNotEmpty &&
    !uri.authority.contains('@') &&
    !uri.hasQuery &&
    !uri.hasFragment;

String? scannedAssetId(String payload, Uri? base) {
  if (!_validBase(base)) return null;
  final match = _qrUrl.firstMatch(payload);
  if (match == null) return null;
  final origin = Uri.tryParse(match[1]!);
  if (!_validBase(origin) || origin!.origin != base!.origin) return null;

  // Compare the raw path, before Uri can normalize escapes and dot segments.
  final prefix =
      '${base.path.replaceFirst(RegExp(r'/$'), '')}/verifikasi-aset/';
  final path = match[2]!;
  if (!path.startsWith(prefix)) return null;
  final id = path.substring(prefix.length);
  return _uuid.hasMatch(id) ? id : null;
}

Uri? _configuredBase() {
  const value = String.fromEnvironment('QR_PUBLIC_ORIGIN');
  if (value.isEmpty) return apiOrigin;
  final uri = Uri.tryParse(value);
  return _validBase(uri) ? uri : null;
}

const _publicFields = {
  'nomor_inventaris': 'Nomor inventaris',
  'kategori': 'Kategori',
  'nama_lab': 'Laboratorium',
  'lokasi': 'Lokasi',
  'penggunaan': 'Penggunaan',
  'status': 'Kondisi',
  'spesifikasi': 'Spesifikasi',
};

class AssetQrScreen extends StatefulWidget {
  const AssetQrScreen({super.key, required this.api});

  final MobileApi api;

  @override
  State<AssetQrScreen> createState() => _AssetQrScreenState();
}

class _AssetQrScreenState extends State<AssetQrScreen>
    with WidgetsBindingObserver, VisibleRefresh<AssetQrScreen> {
  final _base = _configuredBase();
  final _manual = TextEditingController();
  bool _scanning = false;
  bool _loading = false;
  String? _message;
  String? _retryId;
  String? _displayedId;
  String? _name;
  Map<String, String> _details = {};

  @override
  void dispose() {
    _manual.dispose();
    super.dispose();
  }

  void _detect(BarcodeCapture capture) {
    if (!mounted || !_scanning || _loading) return;
    final ids = {
      for (final code in capture.barcodes)
        if (code.format == BarcodeFormat.qrCode && code.rawValue != null)
          ?scannedAssetId(code.rawValue!, _base),
    };
    if (ids.length == 1) {
      _lookup(ids.single);
    } else {
      final message = ids.isEmpty
          ? 'QR aset tidak dikenali.'
          : 'Arahkan kamera ke satu QR aset saja.';
      if (_message != message) setState(() => _message = message);
    }
  }

  void _clearResult() {
    _displayedId = null;
    _name = null;
    _details = {};
    _message = null;
    _retryId = null;
  }

  void _submitManual() {
    if (_loading) return;
    final id = _manual.text.trim();
    if (!_uuid.hasMatch(id)) {
      setState(() {
        _clearResult();
        _scanning = false;
        _message = 'Masukkan UUID aset yang valid.';
      });
      return;
    }
    _lookup(id);
  }

  @override
  Future<void> refreshVisibleData() async {
    final id = _displayedId ?? _retryId;
    if (id != null && !_scanning && !_loading && _manual.text.isEmpty) {
      await _lookup(id, automatic: true);
    }
  }

  Future<void> _lookup(String id, {bool automatic = false}) async {
    if (!automatic) {
      FocusScope.of(context).unfocus();
      _manual.clear();
    }
    setState(() {
      if (!automatic) _clearResult();
      _scanning = false;
      _loading = true;
    });
    try {
      final response = await widget.api.get('/api/asset-qr/$id');
      if (!mounted) return;
      final data = response is Map ? response['data'] : null;
      final name = data is Map ? data['nama_perangkat'] : null;
      if (data is! Map || name is! String || name.trim().isEmpty) {
        setState(() {
          _clearResult();
          _message = 'Respons aset tidak dikenali.';
          _retryId = id;
        });
        return;
      }
      setState(() {
        _clearResult();
        _displayedId = id;
        _name = name;
        _details = {
          for (final entry in _publicFields.entries)
            entry.value: switch (data[entry.key]) {
              final String value when value.trim().isNotEmpty => value,
              _ => '-',
            },
        };
      });
    } on ApiFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _clearResult();
        _message = switch (error.status) {
          404 => 'Aset tidak ditemukan.',
          503 => 'Layanan QR belum siap di server. Hubungi pengelola lab.',
          null => error.message,
          _ => 'Aset tidak dapat dimuat. Silakan coba lagi.',
        };
        _retryId = error.status == 404 ? null : id;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _cameraError(BuildContext context, MobileScannerException error) {
    // ponytail: guide to Android settings; add a settings intent when shared.
    final message = error.errorCode == MobileScannerErrorCode.permissionDenied
        ? 'Izin kamera ditolak. Buka Pengaturan > Aplikasi > aplikasi ini > Izin '
              '> Kamera. Setelah mengizinkan, tutup kamera lalu pindai kembali, '
              'atau masukkan UUID aset.'
        : 'Kamera tidak tersedia. Tutup kamera dan coba lagi, atau masukkan UUID aset.';
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Semantics(liveRegion: true, child: Text(message)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feedback = Semantics(
      liveRegion: true,
      child: Text(
        _message ?? '',
        style: TextStyle(color: theme.colorScheme.error),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi aset')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text(
                'Periksa aset sekolah',
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Pindai label QR sekolah atau masukkan UUID pada label. '
              'Hanya informasi publik yang ditampilkan.',
            ),
            const SizedBox(height: 12),
            if (_base == null)
              const Text(
                'Alamat pemindaian QR belum diatur. Gunakan UUID aset.',
              ),
            FilledButton.icon(
              onPressed: _loading || _base == null
                  ? null
                  : () => setState(() {
                      _scanning = !_scanning;
                      _clearResult();
                    }),
              icon: Icon(_scanning ? Icons.close : Icons.qr_code_scanner),
              label: Text(_scanning ? 'Tutup kamera' : 'Pindai dengan kamera'),
            ),
            if (_scanning) ...[
              const Text('Izin kamera diperlukan untuk membaca label QR.'),
              if (_message != null) feedback,
              AspectRatio(
                aspectRatio: 4 / 3,
                child: MobileScanner(
                  onDetect: _detect,
                  errorBuilder: _cameraError,
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 8),
            Semantics(
              header: true,
              child: Text(
                'Masukkan kode secara manual',
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _manual,
              enabled: !_loading,
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submitManual(),
              decoration: const InputDecoration(
                labelText: 'UUID aset',
                prefixIcon: Icon(Icons.tag),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _loading ? null : _submitManual,
              child: const Text('Cari aset'),
            ),
            if (_loading)
              const LinearProgressIndicator(semanticsLabel: 'Memuat aset'),
            if (!_scanning && _message != null) feedback,
            if (_retryId case final id?)
              TextButton(
                onPressed: () => _lookup(id),
                child: const Text('Coba lagi'),
              ),
            if (_name case final name?)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Informasi publik'),
                      Semantics(
                        header: true,
                        child: Text(name, style: theme.textTheme.titleLarge),
                      ),
                      for (final entry in _details.entries)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.key,
                                style: theme.textTheme.labelLarge,
                              ),
                              Text(entry.value),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
