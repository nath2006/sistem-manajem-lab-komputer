part of 'schedule_screen.dart';

class BookingScreen extends StatefulWidget {
  const BookingScreen({super.key, required this.api, required this.session});

  final MobileApi api;
  final Session session;

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen>
    with WidgetsBindingObserver, VisibleRefresh<BookingScreen> {
  final _form = GlobalKey<FormState>();
  final _rows = <ScheduleData>[];
  Set<int> get _blocked => _uncertainDecisions[widget.api] ??= <int>{};
  Future<void> _saving = Future.value();
  Future<void>? _draft;
  Future<_Read<Map<int, String>>>? _options;
  Future<_Read<List<ScheduleData>>>? _list;
  String? _notice;
  String? _draftError;
  bool _uncertain = false;
  bool _unavailable = false;
  bool _busy = false;
  bool _savingDraft = false;
  bool _history = false;

  bool get _teacherView => widget.session.role == _teacher;

  @override
  void initState() {
    super.initState();
    if (!_bookingRoles.contains(widget.session.role)) return;
    if (_teacherView) {
      _draft = _restore();
      _options = _labs(widget.api, widget.session);
      _options!.ignore();
    } else {
      _list = _readList();
    }
  }

  Future<void> _restore() async {
    final saved = await loadBookingDraft(widget.session);
    if (!mounted) return;
    setState(() {
      _uncertain = saved.any((row) => row[_draftLock] == true);
      _rows.addAll([
        for (final row in saved.where((row) => !row.containsKey(_draftLock)))
          {
            if (_id(row['lab_id']) case final int id) 'lab_id': id,
            for (final key in _fields.keys)
              if (row[key] case final String value) key: value,
          },
      ]);
      if (_rows.isEmpty) _rows.add({});
    });
  }

  Future<_Read<List<ScheduleData>>> _readList() =>
      _read(widget.api, _teacherView ? _statusPath : _pendingPath, _records)
        ..ignore();

  @override
  Future<void> refreshVisibleData() async {
    if (!_bookingRoles.contains(widget.session.role) ||
        _busy ||
        _savingDraft ||
        (_teacherView && !_history)) {
      return;
    }
    final list = _readList();
    setState(() {
      _list = list;
    });
    try {
      await list;
    } on Exception {
      // The list displays the read failure.
    }
  }

  void _openHistory() => setState(() {
    _history = true;
    _list = _readList();
  });

  Future<bool> _persist({bool? locked}) async {
    if (!_savingDraft) setState(() => _savingDraft = true);
    final snapshot = [
      if (locked ?? _uncertain) <String, Object?>{_draftLock: true},
      ..._rows.where((row) => row.isNotEmpty).map(ScheduleData.of),
    ];
    final save = _saving.then(
      (_) => saveBookingDraft(widget.session, snapshot),
    );
    // Serial writes prevent a slower, older draft from replacing a newer one.
    final queued = save.catchError((Object _) {});
    _saving = queued;
    try {
      await save;
      if (mounted && _draftError != null) setState(() => _draftError = null);
      return true;
    } catch (_) {
      if (mounted) {
        setState(
          () => _draftError =
              'Draft belum tersimpan di perangkat. Jangan tutup halaman sebelum menyimpan.',
        );
      }
      return false;
    } finally {
      if (mounted && identical(_saving, queued)) {
        setState(() => _savingDraft = false);
      }
    }
  }

  void _edit(ScheduleData row, String key, Object? value) {
    if (value == null || value == '') {
      row.remove(key);
    } else {
      row[key] = value;
    }
    unawaited(_persist());
  }

  Future<void> _review(Map<int, String> labs) async {
    if (_busy ||
        _uncertain ||
        _unavailable ||
        !(_form.currentState?.validate() ?? false)) {
      return;
    }
    final payload = [
      for (final row in _rows)
        <String, Object?>{
          'lab_id':
              row['lab_id'] ?? (labs.length == 1 ? labs.keys.single : null),
          for (final key in _fields.keys) key: (row[key] as String).trim(),
        },
    ];
    final accepted = await _confirm(
      'Tinjau ${payload.length} slot',
      'Kirim ${payload.length} slot',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Periksa seluruh slot. Pengajuan akan menunggu persetujuan.',
          ),
          for (var i = 0; i < payload.length; i++) ...[
            const SizedBox(height: 12),
            Text(
              '${i + 1}. ${_summary(payload[i], labs[payload[i]['lab_id']])}',
            ),
          ],
        ],
      ),
    );
    if (!mounted || !accepted || _busy) return;
    setState(() {
      _busy = true;
      _notice = null;
      for (var i = 0; i < payload.length; i++) {
        _rows[i]['lab_id'] = payload[i]['lab_id'];
      }
    });
    // Mark before POST: a killed app must not silently reopen an editable draft.
    if (!await _persist(locked: true)) {
      if (mounted) setState(() => _busy = false);
      return;
    }
    if (!mounted) return;
    String notice;
    var locked = false;
    var confirmed = false;
    try {
      final result = await widget.api.post(_bulkPath, {'jadwal': payload});
      confirmed =
          result is Map &&
          result['count'] is int &&
          result['count'] == payload.length &&
          result['message'] is String;
      locked = !confirmed;
      notice = confirmed
          ? '${payload.length} slot diterima dan menunggu persetujuan.'
          : 'Hasil belum pasti. Respons pengiriman tidak dikenali. Periksa status server.';
    } on ApiFailure catch (error) {
      locked = error.uncertain;
      final data = error.data;
      final index = data is Map ? data['index'] : null;
      if (error.status == 404 || error.status == 405 || error.status == 501) {
        locked = false;
        _unavailable = true;
        notice =
            'Pengajuan beberapa slot belum tersedia di server ini. Draft tidak dikirim ulang.';
      } else if (locked) {
        notice =
            'Hasil belum pasti. Periksa status server sebelum mengambil tindakan.';
      } else if (error.status == 400 &&
          index is int &&
          index >= 0 &&
          index < payload.length) {
        notice = 'Baris ${index + 1}: ${error.message}';
      } else {
        notice = error.message;
      }
    } catch (_) {
      locked = true;
      notice =
          'Hasil belum pasti. Periksa status server sebelum mengambil tindakan.';
    }
    if (!mounted) return;
    if (confirmed) {
      _rows
        ..clear()
        ..add({});
    }
    if (!locked) await _persist(locked: false);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _uncertain = locked;
      _notice = notice;
    });
    if (confirmed) _openHistory();
  }

  Future<bool> _confirm(String title, String action, Widget content) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          scrollable: true,
          content: content,
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;

  Future<void> _discard() async {
    final confirmed = await _confirm(
      'Hapus draft lokal?',
      'Hapus draft',
      const Text(
        'Penghapusan tidak membatalkan pengajuan yang mungkin sudah diterima server.',
      ),
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _uncertain = false;
      _notice = null;
      _rows
        ..clear()
        ..add({});
    });
    await _persist();
  }

  Future<void> _decide(ScheduleData item, bool approve) async {
    final id = _id(item['pengajuan_id']);
    if (_busy || id == null || _blocked.contains(id)) return;
    final action = approve ? 'approve' : 'reject';
    final label = approve ? 'Konfirmasi persetujuan' : 'Konfirmasi penolakan';
    final reasonForm = GlobalKey<FormState>();
    var reason = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(approve ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
        scrollable: true,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_summary(item)),
            if (!approve)
              Form(
                key: reasonForm,
                child: TextFormField(
                  decoration: const InputDecoration(
                    labelText: 'Alasan penolakan',
                  ),
                  minLines: 2,
                  maxLines: 4,
                  onChanged: (value) => reason = value.trim(),
                  validator: (_) =>
                      reason.isEmpty ? 'Isi alasan penolakan.' : null,
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (approve || (reasonForm.currentState?.validate() ?? false)) {
                Navigator.pop(context, true);
              }
            },
            child: Text(label),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true || _busy) return;
    setState(() {
      _busy = true;
      _notice = null;
    });
    String notice;
    var acknowledged = false;
    var conflict = false;
    try {
      final result = await widget.api.post('/api/pengajuan/$id/$action', {
        if (!approve) 'alasan_penolakan': reason,
      });
      acknowledged = result is Map && result['message'] is String;
      if (!acknowledged) _blocked.add(id);
      notice = acknowledged
          ? 'Server menerima keputusan. Memeriksa daftar menunggu.'
          : 'Hasil belum pasti. Hubungi administrator sebelum mengulang.';
    } on ApiFailure catch (error) {
      if (error.uncertain) _blocked.add(id);
      final detail = error.data;
      conflict = error.status == 409;
      notice = error.uncertain
          ? 'Hasil belum pasti. Hubungi administrator sebelum mengulang.'
          : conflict && detail is Map && detail['error'] is String
          ? detail['error'] as String
          : error.message;
    }
    if (!mounted) return;
    final readback = _readList();
    setState(() {
      _list = readback;
      _notice = notice;
    });
    try {
      final refreshed = await readback;
      final remains = refreshed.data.any(
        (row) => _id(row['pengajuan_id']) == id,
      );
      if (acknowledged || conflict) {
        if (remains || refreshed.offlineAt != null) {
          _blocked.add(id);
          notice =
              '$notice Daftar terbaru belum mengonfirmasi perubahan. Jangan ulangi keputusan.';
        } else if (acknowledged) {
          notice = approve ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.';
        }
      } else if (_blocked.contains(id) &&
          !remains &&
          refreshed.offlineAt == null) {
        notice =
            '$notice Pengajuan tidak lagi terlihat di daftar menunggu; hasil akhir tidak dapat dipastikan dari daftar ini.';
      }
    } on Object {
      if (acknowledged || conflict) _blocked.add(id);
      notice = '$notice Daftar menunggu tidak dapat diperiksa.';
    }
    if (mounted) {
      setState(() {
        _notice = notice;
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy && !_savingDraft,
    child: Scaffold(
      appBar: AppBar(
        title: Text(_teacherView ? 'Pengajuan Jadwal' : 'Pengajuan Menunggu'),
      ),
      body: !_bookingRoles.contains(widget.session.role)
          ? const Center(
              child: Text('Pengajuan tidak tersedia untuk peran ini.'),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_busy) const LinearProgressIndicator(),
                if (_notice case final message?) _notification(message),
                if (_draftError case final error?) ...[
                  _notification(error),
                  TextButton(
                    onPressed: _busy ? null : () => _persist(),
                    child: const Text('Simpan draft lagi'),
                  ),
                ],
                if (_teacherView)
                  if (_history) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _history = false),
                        icon: const Icon(Icons.arrow_back),
                        label: const Text('Kembali ke draft'),
                      ),
                    ),
                    const Text('Status pengajuan saya'),
                    _requestList(),
                  ] else ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _busy ? null : _openHistory,
                        icon: const Icon(Icons.history),
                        label: Text(
                          _uncertain
                              ? 'Periksa status server'
                              : 'Lihat status pengajuan',
                        ),
                      ),
                    ),
                    _editor(),
                  ]
                else
                  _requestList(),
              ],
            ),
    ),
  );

  Widget _editor() => FutureBuilder(
    future: _draft,
    builder: (context, draft) {
      if (draft.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      if (draft.hasError) {
        return _retry(draft.error, () => setState(() => _draft = _restore()));
      }
      return FutureBuilder(
        future: _options,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const LinearProgressIndicator();
          }
          if (snapshot.hasError) {
            return _retry(
              snapshot.error,
              () =>
                  setState(() => _options = _labs(widget.api, widget.session)),
            );
          }
          final options = snapshot.requireData;
          final editable = !_busy && !_uncertain;
          return Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_uncertain)
                  const Text(
                    'Draft terkunci sampai status ditinjau. Cocokkan lab, tanggal, jam, dan isi dengan data server. Hubungi administrator jika belum jelas; jangan kirim ulang.',
                  )
                else
                  const Text('Draft lokal - belum dikirim'),
                if (options.offlineAt case final time?) ...[
                  _offline(context, time),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(
                            () => _options = _labs(widget.api, widget.session),
                          ),
                    child: const Text('Perbarui laboratorium'),
                  ),
                ],
                if (options.data.isEmpty)
                  const Text('Tidak ada laboratorium yang dapat dipilih.'),
                for (var i = 0; i < _rows.length; i++)
                  _slot(i, options.data, editable),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: editable
                          ? () => setState(() => _rows.add({}))
                          : null,
                      icon: const Icon(Icons.add),
                      label: const Text('Tambah slot'),
                    ),
                    if (!_uncertain)
                      FilledButton(
                        onPressed:
                            editable &&
                                !_unavailable &&
                                options.offlineAt == null &&
                                options.data.isNotEmpty
                            ? () => _review(options.data)
                            : null,
                        child: const Text('Tinjau pengajuan'),
                      ),
                    if (_rows.any((row) => row.isNotEmpty))
                      TextButton(
                        onPressed: _busy || _uncertain ? null : _discard,
                        child: const Text('Hapus draft'),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );

  Widget _slot(int index, Map<int, String> labs, bool editable) {
    final row = _rows[index];
    return Card(
      key: ObjectKey(row),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Slot ${index + 1}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (_rows.length > 1)
                  IconButton(
                    tooltip: 'Hapus slot ${index + 1}',
                    onPressed: !editable
                        ? null
                        : () {
                            setState(() => _rows.removeAt(index));
                            unawaited(_persist());
                          },
                    icon: const Icon(Icons.delete_outline),
                  ),
              ],
            ),
            _labPicker(
              labs,
              _id(row['lab_id']) ??
                  (labs.length == 1 ? labs.keys.single : null),
              editable ? (value) => _edit(row, 'lab_id', value) : null,
            ),
            for (final field in _fields.entries)
              TextFormField(
                key: ValueKey('booking-$index-${field.key}'),
                initialValue: row[field.key] as String?,
                readOnly: !editable,
                keyboardType: switch (field.key) {
                  'tanggal_pakai' ||
                  'jam_mulai' ||
                  'jam_selesai' => TextInputType.datetime,
                  _ => TextInputType.text,
                },
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: field.value,
                  suffixIcon: field.key == 'tanggal_pakai' && editable
                      ? IconButton(
                          tooltip: 'Pilih tanggal slot ${index + 1}',
                          icon: const Icon(Icons.calendar_today),
                          onPressed: () => _pickDate(row, index),
                        )
                      : null,
                ),
                onChanged: (value) => _edit(row, field.key, value),
                validator: (value) => _validate(field.key, value, row),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate(ScheduleData row, int index) async {
    final year = DateTime.now().year;
    final first = DateTime(year - 5);
    final last = DateTime(year + 10, 12, 31);
    final saved = scheduleDate(row['tanggal_pakai']);
    final selected = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDate:
          saved == null ||
              saved.isBefore(first) ||
              saved.isAfter(last) ||
              saved.weekday > 5
          ? null
          : saved,
      selectableDayPredicate: (date) => date.weekday <= 5,
      helpText: 'Pilih tanggal',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (selected == null || !mounted) return;
    _edit(row, 'tanggal_pakai', scheduleDateLabel(selected));
    // Replace just this row so its form field picks up the selected date.
    setState(() => _rows[index] = ScheduleData.of(row));
  }

  String? _validate(String key, String? value, ScheduleData row) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return 'Wajib diisi.';
    if (key == 'tanggal_pakai') {
      final date = scheduleDate(text);
      if (date == null || date.weekday > 5) {
        return 'Gunakan tanggal Senin-Jumat (YYYY-MM-DD).';
      }
    }
    if (key == 'jam_mulai' || key == 'jam_selesai') {
      final minutes = scheduleMinutes(text);
      if (text.length != 5 || minutes == null) return 'Gunakan format HH:mm.';
      final start = scheduleMinutes((row['jam_mulai'] as String?)?.trim());
      if (key == 'jam_selesai' && start != null && minutes <= start) {
        return 'Jam selesai harus setelah jam mulai.';
      }
    }
    return null;
  }

  Widget _requestList() => FutureBuilder(
    future: _list,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      void refresh() => setState(() => _list = _readList());
      if (snapshot.hasError) return _retry(snapshot.error, refresh);
      final response = snapshot.requireData;
      final results = response.data;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextButton.icon(
            onPressed: _busy ? null : refresh,
            icon: const Icon(Icons.refresh),
            label: const Text('Perbarui daftar'),
          ),
          if (response.offlineAt case final time?) _offline(context, time),
          if (_uncertain && response.offlineAt == null) ...[
            _notification(_reconcile(results)),
            TextButton(
              onPressed: _discard,
              child: const Text('Hapus draft setelah ditinjau'),
            ),
          ],
          if (results.isEmpty)
            Text(
              _teacherView
                  ? 'Belum ada pengajuan.'
                  : 'Tidak ada pengajuan menunggu.',
            ),
          for (final item in results)
            Card(
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['status'] ?? 'Status tidak diketahui'}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(_summary(item)),
                    if (item['guru_nama'] case final String name)
                      Text('Guru: $name'),
                    if (item['alasan_penolakan'] case final String reason
                        when reason.isNotEmpty)
                      Text('Alasan penolakan: $reason'),
                    if (!_teacherView &&
                        item['status'] == 'Menunggu' &&
                        _id(item['pengajuan_id']) != null)
                      if (_blocked.contains(_id(item['pengajuan_id'])))
                        const Text(
                          'Jangan ulangi keputusan ini. Hubungi administrator.',
                        )
                      else
                        Wrap(
                          spacing: 8,
                          children: [
                            FilledButton(
                              onPressed: _busy || response.offlineAt != null
                                  ? null
                                  : () => _decide(item, true),
                              child: const Text('Setujui'),
                            ),
                            OutlinedButton(
                              onPressed: _busy || response.offlineAt != null
                                  ? null
                                  : () => _decide(item, false),
                              child: const Text('Tolak'),
                            ),
                          ],
                        ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  String _reconcile(List<ScheduleData> results) {
    final matches = _rows
        .where(
          (row) => results.any(
            (item) =>
                _id(row['lab_id']) != null &&
                _id(row['lab_id']) == _id(item['lab_id']) &&
                _requestDate(item['tanggal_pakai']) ==
                    (row['tanggal_pakai'] as String?)?.trim() &&
                scheduleMinutes(item['jam_mulai']) ==
                    scheduleMinutes((row['jam_mulai'] as String?)?.trim()) &&
                scheduleMinutes(item['jam_selesai']) ==
                    scheduleMinutes((row['jam_selesai'] as String?)?.trim()) &&
                [
                  'kelas',
                  'mata_pelajaran',
                  'kegiatan',
                ].every((key) => (row[key] as String?)?.trim() == item[key]),
          ),
        )
        .length;
    // ponytail: a matching status row is not proof without server-provided batch IDs.
    return '$matches dari ${_rows.length} slot memiliki kemungkinan kecocokan. Ini bukan konfirmasi pengiriman. Jangan kirim ulang tanpa kepastian.';
  }

  Widget _notification(String message) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Semantics(liveRegion: true, child: Text(message)),
  );
}

String _requestDate(Object? value) {
  if (value is! String) return '-';
  if (scheduleDate(value) != null) return value;
  final timestamp = DateTime.tryParse(value);
  return timestamp == null ? '-' : scheduleDateLabel(timestamp.toLocal());
}

String _summary(ScheduleData item, [String? lab]) =>
    '${lab ?? item['nama_lab'] ?? 'Laboratorium'}\n'
    '${_requestDate(item['tanggal_pakai'])}, ${item['jam_mulai'] ?? '-'} - ${item['jam_selesai'] ?? '-'}\n'
    '${item['kelas'] ?? '-'} / ${item['mata_pelajaran'] ?? '-'}\n${item['kegiatan'] ?? '-'}';
