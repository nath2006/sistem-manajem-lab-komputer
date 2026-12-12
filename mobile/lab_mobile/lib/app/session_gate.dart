import 'package:flutter/material.dart';
import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/auth/sign_in_screen.dart';
import 'package:lab_mobile/features/schedule/booking_drafts.dart';
import 'package:lab_mobile/features/tickets/tickets_screen.dart';

import 'workspace_screen.dart';

class SessionGate extends StatefulWidget {
  const SessionGate({
    super.key,
    required this.name,
    required this.logo,
    required this.authenticate,
    required this.endSession,
  });

  final String name;
  final Uri? logo;
  final Future<Session> Function(String, String) authenticate;
  final Future<void> Function(String) endSession;

  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  // ponytail: in-memory session only; add OS secure storage if persistence is needed.
  Session? _session;
  MobileApi? _api;
  String? _message;
  bool _busy = false;

  @override
  void dispose() {
    _api?.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _message = null;
      _busy = true;
    });
    try {
      final session = await widget.authenticate(
        _username.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      _username.clear();
      _password.clear();
      setState(() {
        _session = session;
        _api = MobileApi(
          token: session.token,
          onUnauthorized: () => _expire(session),
        );
      });
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _message = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _expire(Session session) {
    if (!mounted || !identical(_session, session)) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    _clearSession();
    setState(() => _message = 'Sesi berakhir. Silakan masuk kembali.');
  }

  void _clearSession() {
    _api?.dispose();
    _api = null;
    _session = null;
  }

  Future<void> _exit(Session session) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      var hasDraft = false;
      try {
        hasDraft = (await loadBookingDraft(session)).isNotEmpty;
      } catch (_) {
        hasDraft = true;
      }
      if (!mounted || !identical(_session, session)) return;
      if (hasDraft) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Keluar dan hapus draft?'),
            content: const Text(
              'Draft pengajuan yang belum dikirim di perangkat ini akan dihapus.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Keluar dan hapus'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted || !identical(_session, session)) {
          return;
        }
      }
      if (TicketsScreen.exitStatusOf(_api!).submitting) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tiket masih diproses. Tunggu hingga selesai.'),
          ),
        );
        return;
      }
      setState(_clearSession);
      final notes = <String>[];
      try {
        await saveBookingDraft(session, []);
      } catch (_) {
        notes.add('Draft gagal dihapus. Draft tetap terpisah untuk akun ini.');
      }
      try {
        await widget.endSession(session.token);
      } on AuthFailure {
        notes.add('Sudah keluar di perangkat ini. Server tidak mengonfirmasi.');
      }
      if (mounted && notes.isNotEmpty) {
        setState(() => _message = notes.join(' '));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session != null) {
      return ExcludeFocus(
        excluding: _busy,
        child: AbsorbPointer(
          absorbing: _busy,
          child: SessionWorkspace(
            school: widget.name,
            session: session,
            api: _api!,
            onExit: _busy ? null : () => _exit(session),
          ),
        ),
      );
    }
    return SignInScreen(
      school: widget.name,
      logo: widget.logo,
      formKey: _form,
      username: _username,
      password: _password,
      busy: _busy,
      message: _message,
      onSubmit: _submit,
    );
  }
}
