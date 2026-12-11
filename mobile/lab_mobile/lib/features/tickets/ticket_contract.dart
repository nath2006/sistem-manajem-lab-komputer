part of 'tickets_screen.dart';

const _roles = {'Admin', 'Koordinator Lab', 'Kepala Lab', 'Teknisi', 'Guru'};
const _path = '/api/tickets';
const _terminal = {'resolved', 'closed', 'cancelled'};
const _active = {'new', 'assigned', 'in_progress', 'pending'};
const _labels = {
  'new': 'Baru',
  'assigned': 'Ditugaskan',
  'in_progress': 'Dalam pengerjaan',
  'pending': 'Menunggu',
  'resolved': 'Diselesaikan',
  'closed': 'Ditutup',
  'cancelled': 'Dibatalkan',
  'create': 'Laporkan tiket',
  'created': 'Tiket dibuat',
  'imported': 'Tiket diimpor',
  'take': 'Ambil dan mulai',
  'assign': 'Tugaskan teknisi',
  'start': 'Mulai pengerjaan',
  'resume': 'Lanjutkan pengerjaan',
  'pending_action': 'Tunda pengerjaan',
  'resolve': 'Catat penyelesaian',
  'close': 'Verifikasi dan tutup',
  'reopen': 'Buka kembali',
  'cancel': 'Batalkan tiket',
  'comment': 'Tambah komentar',
  'escalate': 'Eskalasi',
  'classify': 'Ubah klasifikasi',
  'classified': 'Klasifikasi diubah',
  'incident': 'Insiden',
  'service_request': 'Permintaan layanan',
  'hardware': 'Perangkat keras',
  'software': 'Perangkat lunak',
  'network': 'Jaringan',
  'account': 'Akun',
  'other': 'Lainnya',
  'high': 'Tinggi',
  'medium': 'Sedang',
  'low': 'Rendah',
};

const _classification = {
  'type': (label: 'Jenis', values: ['incident', 'service_request']),
  'category': (
    label: 'Kategori',
    values: ['hardware', 'software', 'network', 'account', 'other'],
  ),
  'impact': (label: 'Dampak', values: ['medium', 'high', 'low']),
  'urgency': (label: 'Urgensi', values: ['medium', 'high', 'low']),
};

typedef _Row = Map<String, Object?>;
String _label(Object? value) => _labels[value] ?? value?.toString() ?? '-';
String _actionLabel(String action) =>
    _label(action == 'pending' ? 'pending_action' : action);

int? _positiveId(Object? value) => switch (value) {
  int v when v > 0 && v <= 9007199254740991 => v,
  String v when RegExp(r'^[0-9]+$').hasMatch(v) => _positiveId(int.tryParse(v)),
  _ => null,
};

_Row _object(Object? value) {
  if (value is Map<String, Object?>) return value;
  throw const FormatException();
}

List<_Row> _objects(Object? value) {
  if (value is List) return value.map(_object).toList();
  throw const FormatException();
}

_Row _row(Object? value, {int? expected}) {
  final row = _object(value);
  final id = _positiveId(row['ticket_id']);
  if (id == null ||
      (expected != null && id != expected) ||
      _positiveId(row['version']) == null ||
      row['title'] is! String ||
      row['status'] is! String) {
    throw const FormatException();
  }
  return row;
}

String _failure(Object error) => switch (error) {
  ApiFailure(status: 401) => 'Sesi berakhir. Silakan masuk kembali.',
  ApiFailure(status: 403) => 'Akses ditolak oleh server.',
  ApiFailure(status: 404) => 'Tiket atau layanan tidak ditemukan.',
  ApiFailure(status: 409, data: final Map data)
      when '${data['message']}'.startsWith('Record a successful repair') =>
    'Catat perbaikan yang berhasil melalui menu perbaikan web terlebih dahulu.',
  ApiFailure(status: 409) =>
    'Tiket berubah atau tindakan berbenturan. Periksa status terbaru.',
  ApiFailure(status: 503) => 'Layanan tiket belum siap. Hubungi Admin.',
  ApiFailure(:final message) => message,
  _ => 'Respons tiket tidak dikenali. Muat ulang untuk memeriksa.',
};
