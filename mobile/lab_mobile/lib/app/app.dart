import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/branding/school_branding.dart';
import 'package:lab_mobile/theme/web_theme.dart';

import 'session_gate.dart';

class MainApp extends StatefulWidget {
  const MainApp({
    super.key,
    this.loadSettings,
    this.authenticate = signIn,
    this.endSession = signOut,
  });

  final Future<Object?> Function()? loadSettings;
  final Future<Session> Function(String, String) authenticate;
  final Future<void> Function(String) endSession;

  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> with WidgetsBindingObserver {
  static final _validColor = RegExp(r'^#[0-9a-fA-F]{6}$');
  String _name = 'Sekolah Anda';
  Color _primary = schoolPrimary(null);
  Uri? _logo;
  Timer? _refreshTimer;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
      _startRefresh();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startRefresh();
    } else {
      _refreshTimer?.cancel();
      _refreshTimer = null;
    }
  }

  void _startRefresh() {
    if (widget.loadSettings == null || _refreshTimer != null) return;
    unawaited(_refresh());
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => _refresh(),
    );
  }

  Future<void> _refresh() async {
    final load = widget.loadSettings;
    if (load == null || _loading) return;
    _loading = true;
    try {
      final response = await load();
      if (!mounted || response is! Map || response['data'] is! Map) return;
      final data = response['data'] as Map;
      final rawName = data['school_name'];
      final rawColor = data['primary_color'];
      final name = rawName is String && rawName.trim().isNotEmpty
          ? rawName.trim()
          : _name;
      final primary = rawColor is String && _validColor.hasMatch(rawColor)
          ? schoolPrimary(rawColor)
          : _primary;
      final logo = data.containsKey('logo_url')
          ? schoolLogo(data['logo_url'])
          : _logo;
      if (name == _name && primary == _primary && logo == _logo) return;
      setState(() {
        _name = name;
        _primary = primary;
        _logo = logo;
      });
    } on Exception {
      // Public branding is optional; a failed refresh must not erase valid settings.
    } finally {
      _loading = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Manajemen Lab Komputer',
      debugShowCheckedModeBanner: false,
      theme: webTheme(_primary),
      home: SessionGate(
        authenticate: widget.authenticate,
        endSession: widget.endSession,
        name: _name,
        logo: _logo,
      ),
    );
  }
}
