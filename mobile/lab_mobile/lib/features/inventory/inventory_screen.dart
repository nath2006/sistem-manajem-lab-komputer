import 'package:flutter/material.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/visible_refresh.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';

part 'device_editor.dart';

typedef _Row = Map<String, Object?>;
typedef _Inventory = ({
  List<_Row> rows,
  DateTime? offline,
  Map<int, String> labs,
  String? scopeError,
});

class InventoryScreen extends StatelessWidget {
  const InventoryScreen({super.key, required this.api, required this.session});

  final MobileApi api;
  final Session session;

  @override
  Widget build(BuildContext context) => _InventoryBody(
    key: ValueKey((api, session.userId, session.role, session.token)),
    api: api,
    session: session,
  );
}

int? _id(Object? value) => switch (value) {
  final int id when id > 0 && id <= 2147483647 => id,
  _ => null,
};

String? _text(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};

Future<({List<_Row> rows, DateTime? offline})> _readRows(
  MobileApi api,
  String path,
) async {
  final response = await api.get(path);
  if (response case {'data': final List<Object?> rows}) {
    return (
      rows: [
        for (final row in rows)
          if (row is _Row) row else throw const FormatException(),
      ],
      offline: api.lastOfflineRead.value,
    );
  }
  throw const FormatException();
}

String _message(Object? error) => switch (error) {
  ApiFailure(status: 503, data: {'code': 'ASSET_SCHEMA_REQUIRED'}) =>
    'Inventaris aset belum tersedia di server. Hubungi admin.',
  ApiFailure(
    status: 409,
    data: {'message': 'Nomor inventaris sudah digunakan.'},
  ) =>
    'Nomor inventaris sudah digunakan.',
  ApiFailure(:final message) => message,
  _ => 'Respons server tidak dikenali. Coba muat ulang.',
};

class _InventoryBody extends StatefulWidget {
  const _InventoryBody({super.key, required this.api, required this.session});

  final MobileApi api;
  final Session session;

  @override
  State<_InventoryBody> createState() => _InventoryBodyState();
}

class _InventoryBodyState extends State<_InventoryBody>
    with WidgetsBindingObserver, VisibleRefresh<_InventoryBody> {
  bool _assets = false;
  late Future<_Inventory> _list = _load();
  Widget? _editor;
  String? _notice;
  bool _needsReview = false;
  int _reads = 0;

  bool get _managesDevices =>
      const {'Admin', 'Kepala Lab'}.contains(widget.session.role);

  // Handle errors before the next frame; FutureBuilder still receives them.
  Future<_Inventory> _load() {
    _reads++;
    return _fetch().whenComplete(() => _reads--)..ignore();
  }

  Future<_Inventory> _fetch() async {
    final assets = _assets;
    final data = await _readRows(
      widget.api,
      assets ? '/api/assets' : '/api/perangkat',
    );
    final labs = <int, String>{};
    String? scopeError;
    if (mounted && !assets && _managesDevices && data.offline == null) {
      try {
        final scope = await _readRows(widget.api, '/api/lab');
        if (scope.offline != null) {
          scopeError =
              'Pilihan laboratorium belum dapat diverifikasi. Muat ulang saat online.';
        } else {
          final session = widget.session;
          for (final row in scope.rows) {
            final id = _id(row['lab_id']);
            if (id != null &&
                (session.role == 'Admin' ||
                    _id(row['kepala_lab_id']) == session.userId)) {
              labs[id] = _text(row['nama_lab']) ?? 'Lab $id';
            }
          }
        }
      } on ApiFailure catch (error) {
        scopeError =
            'Tidak dapat memuat pilihan laboratorium. ${_message(error)}';
      } on FormatException {
        scopeError = 'Pilihan laboratorium tidak dikenali. Coba muat ulang.';
      }
    }
    return (
      rows: assets
          ? data.rows
          : data.rows.where((row) => _id(row['lab_id']) != null).toList(),
      offline: data.offline,
      labs: labs,
      scopeError: scopeError,
    );
  }

  void _select(bool assets) {
    if (_assets == assets) return;
    setState(() {
      _assets = assets;
      _list = _load();
    });
  }

  void _refresh() => setState(() {
    _list = _load();
  });

  @override
  Future<void> refreshVisibleData() async {
    if (_editor != null || _reads > 0) return;
    _refresh();
    try {
      await _list;
    } on Exception {
      // FutureBuilder displays the read failure.
    }
  }

  void _edit(_Inventory data, [_Row? row]) {
    setState(
      () => _editor = _DeviceEditor(
        api: widget.api,
        labs: data.labs,
        row: row,
        onClose: ({String? notice, bool review = false, bool reload = false}) {
          setState(() {
            _editor = null;
            _notice = notice;
            _needsReview = review;
            if (reload) _list = _load();
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      _editor ??
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ChoiceChip(
                  label: const Text('Perangkat lab'),
                  selected: !_assets,
                  onSelected: (_) => _select(false),
                ),
                ChoiceChip(
                  label: const Text('Aset sekolah'),
                  selected: _assets,
                  onSelected: (_) => _select(true),
                ),
                IconButton(
                  onPressed: _refresh,
                  tooltip: 'Muat ulang inventaris',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder(
              key: ValueKey(_assets),
              future: _list,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done &&
                    !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(
                      semanticsLabel: 'Memuat inventaris',
                    ),
                  );
                }
                if (snapshot.hasError) {
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (_notice case final String notice) Text(notice),
                      Text(_message(snapshot.error)),
                      TextButton(
                        onPressed: _refresh,
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  );
                }
                final data = snapshot.requireData;
                final writable =
                    snapshot.connectionState == ConnectionState.done &&
                    !_assets &&
                    !_needsReview &&
                    data.offline == null &&
                    data.labs.isNotEmpty;
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: data.rows.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      final offline = data.offline?.toLocal();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(switch ((_assets, widget.session.role)) {
                              (true, _) =>
                                'Daftar aset sekolah hanya untuk dibaca.',
                              (false, 'Teknisi') =>
                                'Teknisi tidak dapat menambah atau mengubah perangkat.',
                              _ => 'Daftar perangkat laboratorium.',
                            }),
                            if (offline != null)
                              Text(
                                'Offline. Data mungkin usang. Sinkronisasi terakhir: '
                                '${MaterialLocalizations.of(context).formatShortDate(offline)} '
                                '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(offline))}.',
                              ),
                            if (_notice case final String notice)
                              Semantics(liveRegion: true, child: Text(notice)),
                            if (_needsReview && !_assets && offline == null)
                              TextButton(
                                onPressed: () => setState(() {
                                  _needsReview = false;
                                  _notice = null;
                                }),
                                child: const Text('Saya sudah memeriksa hasil'),
                              ),
                            if (data.scopeError case final String error)
                              Text(error)
                            else if (!_assets &&
                                _managesDevices &&
                                offline == null &&
                                data.labs.isEmpty)
                              const Text(
                                'Tidak ada laboratorium yang dapat Anda kelola.',
                              ),
                            if (writable)
                              FilledButton(
                                onPressed: () => _edit(data),
                                child: const Text('Tambah perangkat'),
                              ),
                            if (data.rows.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text('Belum ada data inventaris.'),
                              ),
                          ],
                        ),
                      );
                    }
                    final row = data.rows[index - 1];
                    final place =
                        _text(row['nama_lab']) ?? _text(row['lokasi']);
                    final status = _text(row['status']);
                    final colors = Theme.of(context).colorScheme;
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      child: ExpansionTile(
                        key: ValueKey((_assets, row['perangkat_id'])),
                        leading: Icon(
                          Icons.inventory_2_outlined,
                          color: colors.primary,
                        ),
                        title: Text(
                          _text(row['nama_perangkat']) ??
                              'Perangkat tanpa nama',
                        ),
                        subtitle: Text([?place, ?status].join(' / ')),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          12,
                        ),
                        children: [
                          if (_text(row['penggunaan']) case final String use
                              when _assets)
                            Text('Penggunaan: $use'),
                          if (_text(row['kategori']) case final String category
                              when _assets)
                            Text('Kategori: $category'),
                          Text(
                            'Nomor inventaris: ${_text(row['nomor_inventaris']) ?? '-'}',
                          ),
                          Text(
                            'Spesifikasi: ${_text(row['spesifikasi']) ?? '-'}',
                          ),
                          if (writable &&
                              _id(row['perangkat_id']) != null &&
                              data.labs.containsKey(_id(row['lab_id'])))
                            TextButton(
                              onPressed: () => _edit(data, row),
                              child: const Text('Ubah perangkat'),
                            ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      );
}
