import 'dart:async';

import 'package:flutter/material.dart';

mixin VisibleRefresh<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  Timer? _visibleTimer;
  bool _visible = false;
  bool _refreshing = false;
  bool _foreground = true;

  Future<void> refreshVisibleData();

  bool get canRefreshVisibleData => mounted && _visible && _foreground;

  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    _foreground =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    binding.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible =
        TickerMode.valuesOf(context).enabled &&
        (ModalRoute.isCurrentOf(context) ?? true);
    _syncTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncTimer();
    if (_foreground && _visible) unawaited(_tick());
  }

  void _syncTimer() {
    if (_foreground && _visible) {
      _visibleTimer ??= Timer.periodic(
        const Duration(seconds: 30),
        (_) => _tick(),
      );
    } else {
      _visibleTimer?.cancel();
      _visibleTimer = null;
    }
  }

  Future<void> _tick() async {
    if (!canRefreshVisibleData || _refreshing) return;
    _refreshing = true;
    try {
      await refreshVisibleData();
    } finally {
      _refreshing = false;
    }
  }

  @override
  void dispose() {
    _visibleTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}
