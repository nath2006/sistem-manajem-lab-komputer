part of 'inventory_screen.dart';

class _DeviceEditor extends StatefulWidget {
  const _DeviceEditor({
    required this.api,
    required this.labs,
    required this.row,
    required this.onClose,
  });

  final MobileApi api;
  final Map<int, String> labs;
  final _Row? row;
  final void Function({String? notice, bool review, bool reload}) onClose;

  @override
  State<_DeviceEditor> createState() => _DeviceEditorState();
}

class _DeviceEditorState extends State<_DeviceEditor> {
  final _form = GlobalKey<FormState>();
  final _fields = <String, String>{};
  late final _originalLab = _id(widget.row?['lab_id']);
  late int? _lab =
      _originalLab ??
      (widget.labs.length == 1 ? widget.labs.keys.single : null);
  bool _busy = false;
  bool _uncertain = false;
  bool _blocked = false;
  String? _error;

  Future<void> _save() async {
    if (_busy || _blocked || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    final row = widget.row;
    final body = <String, Object?>{
      for (final entry in _fields.entries)
        if (row == null || entry.value != (_text(row[entry.key]) ?? ''))
          entry.key: _text(entry.value),
      if (row == null || _lab != _originalLab) 'lab_id': _lab,
    };
    if (body.isEmpty) {
      setState(() => _error = 'Tidak ada perubahan untuk disimpan.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // The legacy writer defaults or preserves condition and photo when omitted.
      final id = _id(row?['perangkat_id']);
      final response = id == null
          ? await widget.api.post('/api/perangkat/create', body)
          : await widget.api.put('/api/perangkat/update/$id', body);
      if (response case {
        'data': {'perangkat_id': final int saved},
      } when _id(saved) != null && (id == null || id == saved)) {
        if (mounted) {
          widget.onClose(notice: 'Perangkat berhasil disimpan.', reload: true);
        }
      } else {
        throw const ApiFailure(
          'Respons simpan tidak dikenali.',
          uncertain: true,
        );
      }
    } on ApiFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _uncertain = error.uncertain;
        _blocked = _uncertain || const {401, 403, 404}.contains(error.status);
        _error = _uncertain
            ? 'Hasil belum pasti. Periksa inventaris sebelum mencoba lagi.'
            : _message(error);
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(
    String key,
    String label,
    int limit, {
    bool required = false,
    int lines = 1,
  }) => TextFormField(
    initialValue: _text(widget.row?[key]),
    decoration: InputDecoration(labelText: label),
    enabled: !_busy && !_blocked,
    maxLines: lines,
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) return '$label wajib diisi.';
      if (text.runes.length > limit) return 'Maksimal $limit karakter.';
      return null;
    },
    onSaved: (value) => _fields[key] = value?.trim() ?? '',
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.row == null ? 'Tambah perangkat' : 'Ubah perangkat',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          _field('nama_perangkat', 'Nama perangkat', 100, required: true),
          DropdownButtonFormField<int>(
            initialValue: _lab,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Laboratorium'),
            items: [
              for (final lab in widget.labs.entries)
                DropdownMenuItem(
                  value: lab.key,
                  child: Text(lab.value, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _busy || _blocked ? null : (value) => _lab = value,
            validator: (value) =>
                widget.labs.containsKey(value) ? null : 'Pilih laboratorium.',
          ),
          _field('nomor_inventaris', 'Nomor inventaris (opsional)', 50),
          _field('spesifikasi', 'Spesifikasi (opsional)', 16000, lines: 3),
          const SizedBox(height: 12),
          Text(
            'Kondisi: ${_text(widget.row?['status']) ?? (widget.row == null ? 'Baik' : '-')}',
          ),
          const Text('Kondisi dikelola melalui pemeriksaan dan perbaikan.'),
          if (_error case final String error)
            Semantics(
              liveRegion: true,
              child: Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy || _blocked ? null : _save,
            child: Text(_busy ? 'Menyimpan...' : 'Simpan'),
          ),
          TextButton(
            onPressed: _busy
                ? null
                : () => widget.onClose(
                    notice: _uncertain
                        ? 'Hasil simpan "${_fields['nama_perangkat']}" belum pasti. Periksa perangkat di daftar; hubungi admin jika belum jelas.'
                        : null,
                    review: _uncertain,
                    reload: _blocked,
                  ),
            child: Text(_blocked ? 'Periksa inventaris' : 'Batal'),
          ),
        ],
      ),
    ),
  );
}
