part of 'tickets_screen.dart';

extension _TicketView on _TicketsViewState {
  Widget _input(
    String key,
    String label, {
    bool required = true,
    int max = 5000,
  }) => TextFormField(
    initialValue: _draft[key] as String?,
    enabled: _canEdit,
    decoration: InputDecoration(labelText: label),
    maxLength: max,
    maxLines: max == 200 ? 1 : 3,
    onChanged: (value) => _draft[key] = value.trim(),
    validator: (value) {
      final text = value?.trim() ?? '';
      if (required && text.isEmpty) return '$label wajib diisi.';
      return text.length > max ? '$label melebihi batas $max karakter.' : null;
    },
  );

  Widget _select(
    String key,
    String label,
    Map<Object, String> options, {
    bool required = true,
  }) {
    final selected = _draft[key];
    return DropdownButtonFormField<Object>(
      key: ValueKey((key, options.containsKey(selected))),
      initialValue: options.containsKey(selected) ? selected : null,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        if (!required)
          const DropdownMenuItem<Object>(
            value: '',
            child: Text('Tanpa perangkat'),
          ),
        for (final item in options.entries)
          DropdownMenuItem<Object>(
            value: item.key,
            child: Text(item.value, overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: !_canEdit
          ? null
          : (value) {
              if (value == '') {
                _draft.remove(key);
              } else {
                _draft[key] = value;
              }
            },
      validator: (value) => required && value == null ? 'Pilih $label.' : null,
    );
  }

  Map<Object, String> _optionMap(
    String key,
    String identifier,
    String name, {
    Object? exclude,
  }) => {
    for (final row in _objects(_choices?[key] ?? []))
      if (_positiveId(row[identifier]) case final id? when id != exclude)
        id: '${row[name] ?? id}',
  };

  Widget _editorForm(String action) {
    final creating = action == 'create';
    final choosingAssignee = action == 'assign' && _manager;
    final enabled =
        _canWrite &&
        (creating
            ? !_createUncertain
            : _ticket != null && _actions(_ticket!).contains(action)) &&
        (!choosingAssignee || _choices != null);
    return Form(
      key: _form,
      child: Column(
        spacing: 12,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _actionLabel(action),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (creating) ...[
            _input('title', 'Judul', max: 200),
            _input('description', 'Deskripsi'),
          ] else
            _input('note', 'Catatan'),
          if (creating || action == 'classify')
            for (final field in _classification.entries)
              _select(field.key, field.value.label, {
                for (final value in field.value.values) value: _label(value),
              }),
          if (_optionsError case final message?) ...[
            Text(message),
            TextButton(
              onPressed: _canEdit ? _loadChoices : null,
              child: const Text('Muat ulang pilihan'),
            ),
          ],
          if (creating && _choices != null)
            _select(
              'perangkat_id',
              'Perangkat (opsional)',
              _optionMap('devices', 'perangkat_id', 'nama_perangkat'),
              required: false,
            ),
          if (choosingAssignee && _choices != null)
            _select(
              'assignee_id',
              'Teknisi',
              _optionMap(
                'technicians',
                'user_id',
                'nama_lengkap',
                exclude: _positiveId(_ticket?['assignee_id']),
              ),
            ),
          if (action == 'resolve') ...[
            _input('resolution', 'Penyelesaian'),
            _input('root_cause', 'Akar masalah (opsional)', required: false),
          ],
          FilledButton(
            onPressed: enabled ? _submit : null,
            child: Text(creating ? 'Kirim laporan' : 'Simpan tindakan'),
          ),
        ],
      ),
    );
  }

  String _date(Object? value) {
    final date = value is String ? DateTime.tryParse(value)?.toLocal() : null;
    if (date == null) return '-';
    final local = MaterialLocalizations.of(context);
    return '${local.formatShortDate(date)} ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date), alwaysUse24HourFormat: true)}';
  }

  List<Widget> _detail(_Row row) => [
    Text('${row['title']}', style: Theme.of(context).textTheme.headlineSmall),
    Text(
      '${row['ticket_number'] ?? '-'} | ${row['priority'] ?? '-'} | ${_label(row['status'])}',
    ),
    const SizedBox(height: 8),
    Text('${row['description'] ?? '-'}'),
    const SizedBox(height: 8),
    if (row['type'] != null && row['category'] != null)
      Text('${_label(row['type'])} | ${_label(row['category'])}'),
    Text('Pelapor: ${row['reporter_name'] ?? '-'}'),
    Text('Teknisi: ${row['assignee_name'] ?? 'Belum ditugaskan'}'),
    if (row['nama_perangkat'] != null)
      Text('Perangkat: ${row['nama_perangkat']}'),
    if (row['nama_lab'] != null) Text('Lab: ${row['nama_lab']}'),
    if (row['resolution'] != null) Text('Penyelesaian: ${row['resolution']}'),
    if (row['root_cause'] != null) Text('Akar masalah: ${row['root_cause']}'),
    if (row['resolution_due_at'] != null)
      Text('Target penyelesaian: ${_date(row['resolution_due_at'])}'),
    if (row['response_breached'] == true || row['resolution_breached'] == true)
      const Text('Target SLA terlewati'),
    const SizedBox(height: 8),
    if (_editor == null)
      Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          for (final action in _actions(row))
            OutlinedButton(
              onPressed: _canWrite ? () => _edit(action) : null,
              child: Text(_actionLabel(action)),
            ),
        ],
      ),
    const SizedBox(height: 16),
    _TicketHistory(
      events: _objects(row['events']).reversed.toList(),
      date: _date,
    ),
  ];

  Widget _buildTicketView(BuildContext context) {
    final list = _id == null && _editor == null;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopScope(
      canPop: !_busy,
      child: ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              if (!list)
                IconButton(
                  onPressed: _busy ? null : _back,
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back),
                ),
              if (list)
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: _canWrite && !_createUncertain
                          ? () => _edit('create')
                          : null,
                      icon: const Icon(Icons.add, size: 20),
                      label: const Text('Laporkan tiket'),
                    ),
                  ),
                )
              else if (_editor == null)
                Expanded(
                  child: Text(
                    'Detail tiket',
                    style: theme.textTheme.titleLarge,
                  ),
                )
              else
                const Spacer(),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _busy ? null : _refresh,
                tooltip: 'Muat ulang tiket',
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_busy)
            const LinearProgressIndicator(semanticsLabel: 'Memuat tiket'),
          if (_cachedAt case final date?)
            Text(
              'Offline: data mungkin usang. Sinkron terakhir ${_date(date.toIso8601String())}.',
            ),
          if (_readError case final error?)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (_message case final message?)
            Semantics(liveRegion: true, child: Text(message)),
          if (_createUncertain && _editor == 'create' && _fresh)
            for (final row
                in _rows
                    .where(
                      (row) =>
                          _positiveId(row['reporter_id']) == _user &&
                          row['title'] == _draft['title'] &&
                          row['description'] == _draft['description'],
                    )
                    .take(3))
              Text(
                'Kemungkinan cocok: ${row['ticket_number'] ?? row['ticket_id']} | ${_date(row['created_at'])}',
              ),
          if (_blockedThrough.containsKey(_id) && _message == null)
            const Text(
              'Hasil sebelumnya belum pasti. Tindakan tetap dikunci sampai versi berubah.',
            ),
          if (_createUncertain && _id == null && _editor == null)
            const Text(
              'Pengiriman laporan sebelumnya belum pasti. Periksa daftar atau hubungi Admin.',
            ),
          if (_editor case final action?) _editorForm(action),
          if (_editor != null && _ticket != null) const SizedBox(height: 24),
          if (_ticket case final row?) ..._detail(row),
          if (list) ...[
            if (_rows.isEmpty && !_busy && _readError == null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 32,
                  ),
                  child: Column(
                    spacing: 8,
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: colors.primaryContainer,
                        foregroundColor: colors.onPrimaryContainer,
                        child: const Icon(Icons.inbox_outlined),
                      ),
                      Text(
                        'Belum ada tiket.',
                        style: theme.textTheme.titleMedium,
                        textAlign: TextAlign.center,
                      ),
                      Text(
                        _canWrite && !_createUncertain
                            ? 'Gunakan Laporkan tiket untuk melaporkan kendala laboratorium.'
                            : 'Tiket yang dapat Anda akses akan muncul di sini.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            for (final row in _rows)
              Card(
                child: ListTile(
                  title: Text('${row['title']}'),
                  subtitle: Text(
                    '${row['ticket_number'] ?? '-'} | ${row['priority'] ?? '-'} | ${_label(row['status'])}\n${row['assignee_name'] ?? 'Belum ditugaskan'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy
                      ? null
                      : () => _open(_positiveId(row['ticket_id'])!),
                ),
              ),
            if (_pages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: 'Halaman sebelumnya',
                    onPressed: _page > 1 && !_busy
                        ? () => _run(() => _readList(_page - 1))
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$_page / $_pages'),
                  IconButton(
                    tooltip: 'Halaman berikutnya',
                    onPressed: _page < _pages && !_busy
                        ? () => _run(() => _readList(_page + 1))
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
