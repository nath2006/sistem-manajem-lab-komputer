import 'package:flutter/material.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/core/visible_refresh.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';

part 'ticket_contract.dart';
part 'ticket_history.dart';
part 'ticket_view.dart';

class TicketsScreen extends StatelessWidget {
  const TicketsScreen({super.key, required this.api, required this.session});

  final MobileApi api;
  final Session session;

  @override
  Widget build(BuildContext context) {
    if (!_roles.contains(session.role)) {
      return const Center(child: Text('Akses tiket tidak tersedia.'));
    }
    return _TicketsView(
      key: ValueKey((api, session.token, session.userId, session.role)),
      api: api,
      session: session,
    );
  }

  static ({bool submitting, bool editing, bool uncertain}) exitStatusOf(
    MobileApi api,
  ) {
    final local = _localTickets[api];
    return (
      submitting: local?.submitting ?? false,
      editing: local?.editor != null,
      uncertain:
          local != null &&
          (local.createUncertain || local.blockedThrough.isNotEmpty),
    );
  }
}

class _TicketsView extends StatefulWidget {
  const _TicketsView({super.key, required this.api, required this.session});

  final MobileApi api;
  final Session session;

  @override
  State<_TicketsView> createState() => _TicketsViewState();
}

// Keep the unresolved-write barrier when the ticket route is reopened.
final _localTickets = Expando<_TicketLocal>();

class _TicketLocal {
  final blockedThrough = <int, int>{};
  final draft = <String, Object?>{};
  bool submitting = false;
  bool createUncertain = false;
  int? id;
  String? editor;
}

class _TicketsViewState extends State<_TicketsView>
    with WidgetsBindingObserver, VisibleRefresh<_TicketsView> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final _local = _localTickets[_api] ??= _TicketLocal();
  Map<int, int> get _blockedThrough => _local.blockedThrough;
  Map<String, Object?> get _draft => _local.draft;
  bool get _createUncertain => _local.createUncertain;
  set _createUncertain(bool value) => _local.createUncertain = value;
  int? get _id => _local.id;
  set _id(int? value) => _local.id = value;
  String? get _editor => _local.editor;
  set _editor(String? value) => _local.editor = value;
  List<_Row> _rows = [];
  _Row? _ticket;
  _Row? _choices;

  String? _message;
  String? _readError;
  String? _optionsError;
  bool _busy = false;
  bool _fresh = false;
  DateTime? _cachedAt;
  int _page = 1, _pages = 1;

  MobileApi get _api => widget.api;
  int get _user => widget.session.userId;
  bool get _manager =>
      {'Admin', 'Koordinator Lab'}.contains(widget.session.role);
  bool get _technician => widget.session.role == 'Teknisi';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    await _refresh();
    if (mounted && (_editor == 'create' || (_editor == 'assign' && _manager))) {
      await _loadChoices();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Future<void> refreshVisibleData() async {
    if (_editor == null) await _refresh();
  }

  Future<void> _refresh() => _run(() async {
    if (_id case final id?) {
      await _readDetail(id);
    } else {
      await _readList(_page);
    }
  });

  Future<void> _readList(int page) async {
    _fresh = false;
    _readError = null;
    _cachedAt = null;
    try {
      final search = _editor == 'create' && _createUncertain
          ? _draft['title'] as String?
          : null;
      final response = _object(
        await _api.get(_path, query: {'page': '$page', 'q': ?search}),
      );
      if (!mounted) return;
      final rows = _objects(response['data']).map((row) => _row(row)).toList();
      final pages = _object(response['pagination'])['pages'];
      if (pages is! int || pages < 0) throw const FormatException();
      if (page > 1 && page > pages && _api.lastOfflineRead.value == null) {
        await _readList(1);
        return;
      }
      _rows = rows;
      _page = page;
      _pages = pages;
      _cachedAt = _api.lastOfflineRead.value;
      _fresh = _cachedAt == null;
    } on Object catch (error) {
      if (!mounted) return;
      _rows = [];
      _readError = _failure(error);
    }
  }

  Future<_Row?> _readDetail(int id) async {
    _fresh = false;
    _readError = null;
    _cachedAt = null;
    try {
      final response = _object(await _api.get('$_path/$id'));
      if (!mounted) return null;
      final row = _row(response['data'], expected: id);
      _objects(row['events']);
      _ticket = row;
      _cachedAt = _api.lastOfflineRead.value;
      if (_cachedAt != null) return null;
      _fresh = true;
      if (_blockedThrough[id] case final version?) {
        // Below the write barrier, the read cannot confirm safe follow-up actions.
        if (_version(row) <= version) return null;
        _blockedThrough.remove(id);
        _message =
            'Status terbaru dimuat; periksa status dan riwayat sebelum bertindak.';
      }
      return row;
    } on Object catch (error) {
      if (!mounted) return null;
      _ticket = null;
      _readError = _failure(error);
      return null;
    }
  }

  int _version(_Row row) => _positiveId(row['version'])!;

  void _jumpTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _open(int id) {
    _jumpTop();
    setState(() {
      _id = id;
      _ticket = null;
      _fresh = false;
      _message = null;
    });
    _refresh();
  }

  void _back() {
    _jumpTop();
    if (_editor != null) {
      final checkedReport = _editor == 'create' && _createUncertain;
      setState(() => _editor = null);
      if (checkedReport) _refresh();
      return;
    }
    setState(() {
      _id = null;
      _ticket = null;
      _message = null;
    });
    _refresh();
  }

  List<String> _actions(_Row row) {
    final status = row['status'];
    final assignee = _positiveId(row['assignee_id']);
    final reporter = _positiveId(row['reporter_id']) == _user;
    final worker = _manager || (_technician && assignee == _user);
    if (!_active.contains(status) && !_terminal.contains(status)) return [];
    return [
      if (_active.contains(status) && _manager) 'assign',
      if (_active.contains(status) && _manager) 'classify',
      if (_active.contains(status) && _technician && row['assignee_id'] == null)
        status == 'new' ? 'take' : 'assign',
      if (worker && status == 'assigned') 'start',
      if (worker && {'assigned', 'in_progress'}.contains(status)) 'pending',
      if (worker && status == 'pending') 'resume',
      if (worker && status == 'in_progress') 'resolve',
      if (status == 'resolved' && (_manager || (reporter && assignee != _user)))
        'close',
      if ({'resolved', 'closed'}.contains(status) && (_manager || reporter))
        'reopen',
      if ((_active.contains(status) || status == 'resolved') &&
          (_manager || reporter))
        'cancel',
      if (_active.contains(status) && row['escalated_at'] == null) 'escalate',
      if (_active.contains(status)) 'comment',
    ];
  }

  bool get _canWrite =>
      !_busy && _fresh && _user > 0 && !_blockedThrough.containsKey(_id);

  bool get _canEdit => !_busy && !(_editor == 'create' && _createUncertain);

  void _edit(String action) {
    _jumpTop();
    setState(() {
      final priorNote =
          _editor == null && action == 'start' && _draft['action'] == 'take'
          ? _draft['note']
          : null;
      _editor = action;
      _draft
        ..clear()
        ..addAll({'action': action, 'note': ?priorNote});
      _choices = null;
      _message = null;
      _optionsError = null;
      if (action == 'create' || action == 'classify') {
        for (final field in _classification.entries) {
          final current = _ticket?[field.key];
          _draft[field.key] = field.value.values.contains(current)
              ? current
              : field.value.values.first;
        }
      }
    });
    if (action == 'create' || (action == 'assign' && _manager)) _loadChoices();
  }

  Future<void> _loadChoices() => _run(() async {
    _optionsError = null;
    try {
      final response = _object(await _api.get('$_path/options'));
      if (!mounted) return;
      if (_api.lastOfflineRead.value != null) {
        _fresh = false;
        _optionsError = 'Koneksi terputus. Muat ulang data sebelum mengirim.';
        return;
      }
      _choices = _object(response['data']);
      _objects(_choices!['devices']);
      _objects(_choices!['technicians']);
    } on Object catch (error) {
      if (!mounted) return;
      _choices = null;
      _optionsError = _failure(error);
      if (error is ApiFailure && {401, 403}.contains(error.status)) {
        _fresh = false;
      }
    }
  });

  Future<_Row> _write(int? id, String action, _Row body) async {
    final response = action == 'classify'
        ? await _api.put('$_path/$id', body)
        : await _api.post(id == null ? _path : '$_path/$id/actions', body);
    return _row(_object(response)['data'], expected: id);
  }

  Future<void> _submit() async {
    if (!_canWrite || !(_form.currentState?.validate() ?? false)) return;
    final action = _editor!;
    final id = _id;
    if (id == null && (action != 'create' || _createUncertain)) return;
    if (id != null &&
        (_ticket == null || !_actions(_ticket!).contains(action))) {
      return;
    }
    final body = Map<String, Object?>.of(_draft);
    if (id == null || action == 'classify') body.remove('action');
    var version = id == null ? null : _version(_ticket!);
    if (version != null) body['version'] = version;
    if (_technician && {'assign', 'take'}.contains(action)) {
      body['assignee_id'] = _user;
    }
    if (action == 'take') body['action'] = 'assign';

    _jumpTop();
    await _run(() async {
      _local.submitting = true;
      _message = null;
      var assigned = false;
      try {
        final result = await _write(id, action, body);
        if (!mounted) return;
        if (id == null) {
          _editor = null;
          _draft.clear();
          final created = _positiveId(result['ticket_id'])!;
          _id = created;
          _blockedThrough[created] = _version(result) - 1;
          final current = await _readDetail(created);
          if (mounted) {
            _message = current != null
                ? 'Laporan tercatat.'
                : 'Server menerima laporan; detail belum dapat diperiksa.';
          }
          return;
        }
        final accepted = _version(result);
        if (accepted <= version!) throw const FormatException();
        _blockedThrough[id] = accepted - 1;
        if (action == 'take') {
          if (result['status'] != 'assigned' ||
              _positiveId(result['assignee_id']) != _user) {
            throw const FormatException();
          }
          assigned = true;
          final current = await _readDetail(id);
          if (!mounted) return;
          if (current == null ||
              current['status'] != 'assigned' ||
              _positiveId(current['assignee_id']) != _user ||
              _version(current) < _version(result)) {
            _editor = null;
            _message =
                'Penugasan tercatat; mulai tidak dikirim karena penugasan terbaru belum terverifikasi atau telah berubah.';
            return;
          }
          version = _version(current);
          final started = await _write(id, 'start', {
            'action': 'start',
            'note': body['note'],
            'version': version,
          });
          if (!mounted) return;
          if (_version(started) <= version! ||
              started['status'] != 'in_progress') {
            throw const FormatException();
          }
          _blockedThrough[id] = _version(started) - 1;
        }
        _editor = null;
        _draft.clear();
        final current = await _readDetail(id);
        if (!mounted) return;
        _message = current == null
            ? 'Server menerima tindakan; status terbaru belum dapat diperiksa.'
            : action == 'take' &&
                  current['status'] == 'in_progress' &&
                  _positiveId(current['assignee_id']) == _user
            ? 'Tiket ditugaskan kepada Anda dan pekerjaan dimulai.'
            : 'Tindakan tercatat. Status terbaru ditampilkan.';
      } on Object catch (error) {
        if (!mounted) return;
        final unknown = error is! ApiFailure || error.uncertain;
        if (unknown) {
          if (id == null) {
            _createUncertain = true;
          } else {
            final rejectedVersion = version!;
            if ((_blockedThrough[id] ?? 0) < rejectedVersion) {
              _blockedThrough[id] = rejectedVersion;
            }
          }
        }
        if (assigned || (unknown && id != null)) _editor = null;
        final prefix = assigned ? 'Penugasan tercatat. ' : '';
        if (id != null && !(error is ApiFailure && error.status == 401)) {
          await _readDetail(id);
        } else if (id == null && unknown) {
          await _readList(1);
        } else if (error is ApiFailure && {401, 403}.contains(error.status)) {
          _ticket = null;
          _fresh = false;
        }
        if (!mounted) return;
        if (unknown) {
          _message = id == null
              ? 'Hasil laporan belum pasti. Periksa daftar atau hubungi Admin; jangan kirim ulang laporan ini.'
              : _blockedThrough.containsKey(id)
              ? '${prefix}Hasil belum pasti. Muat ulang dan periksa riwayat; tindakan dikunci sementara.'
              : '${prefix}Hasil belum bisa dipastikan. Periksa status terbaru dan riwayat sebelum bertindak.';
        } else {
          _message =
              '$prefix${assigned ? 'Mulai tidak berhasil. ' : ''}${_failure(error)}';
        }
      } finally {
        _local.submitting = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) => _buildTicketView(context);
}
