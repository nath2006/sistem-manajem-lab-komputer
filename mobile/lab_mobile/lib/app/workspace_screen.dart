import 'package:flutter/material.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/asset_qr/asset_qr_screen.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/dashboard/dashboard_screen.dart';
import 'package:lab_mobile/features/inventory/inventory_screen.dart';
import 'package:lab_mobile/features/schedule/schedule_screen.dart';
import 'package:lab_mobile/features/tickets/tickets_screen.dart';
import 'package:lab_mobile/theme/web_theme.dart';

import 'workspace_profile.dart';

class SessionWorkspace extends StatefulWidget {
  const SessionWorkspace({
    super.key,
    required this.school,
    required this.session,
    required this.api,
    required this.onExit,
  });
  final String school;
  final Session session;
  final MobileApi api;
  final VoidCallback? onExit;

  @override
  State<SessionWorkspace> createState() => _SessionWorkspaceState();
}

class _SessionWorkspaceState extends State<SessionWorkspace> {
  final _visited = {0};
  int _index = 0;

  bool get _canBook =>
      const {'Guru', 'Kepala Lab', 'Admin'}.contains(widget.session.role);
  bool get _hasSchedule => _canBook || widget.session.role == 'Koordinator Lab';

  Widget get _profile => WorkspaceProfile(
    session: widget.session,
    hasSchedule: _hasSchedule,
    canBook: _canBook,
    onExit: widget.onExit == null ? null : _exit,
  );

  Future<void> _exit() async {
    final api = widget.api;
    final status = TicketsScreen.exitStatusOf(api);
    if (status.submitting) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tiket masih diproses. Tunggu hingga selesai.'),
        ),
      );
      return;
    }
    if (status.editing || status.uncertain) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Keluar dari akun?'),
          content: Text(
            status.uncertain
                ? 'Hasil tiket belum terverifikasi. Periksa daftar atau riwayat setelah masuk kembali dan jangan kirim ulang sebelum memeriksa.'
                : 'Isian tiket yang belum dikirim akan hilang.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Tetap keluar'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    if (mounted &&
        identical(api, widget.api) &&
        !TicketsScreen.exitStatusOf(api).submitting) {
      widget.onExit?.call();
    }
  }

  void _select(int index) {
    if (index == _index) return;
    FocusManager.instance.primaryFocus?.unfocus();
    widget.api.clearOfflineIndicator();
    setState(() {
      _visited.add(index);
      _index = index;
    });
  }

  Future<void> _open(Widget page) async {
    widget.api.clearOfflineIndicator();
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          body: _ReadScope(api: widget.api, child: page),
        ),
      ),
    );
    if (mounted) widget.api.clearOfflineIndicator();
  }

  Widget _inventory({bool rootTab = true}) => Scaffold(
    appBar: AppBar(
      title: const Text('Inventaris'),
      actions: [if (rootTab) _profile],
    ),
    body: SafeArea(
      child: InventoryScreen(api: widget.api, session: widget.session),
    ),
  );

  Widget _tile(String title, String hint, IconData icon, VoidCallback onTap) {
    final colors = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        leading: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(webRadius),
          ),
          child: SizedBox.square(
            dimension: 40,
            child: Icon(icon, size: 20, color: colors.onPrimaryContainer),
          ),
        ),
        title: Text(title),
        subtitle: Text(hint),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  Widget _qrTile() => _tile(
    'Pindai QR aset',
    'Periksa informasi publik perangkat',
    Icons.qr_code_scanner,
    () => _open(AssetQrScreen(api: widget.api)),
  );

  Widget _more() => Scaffold(
    appBar: AppBar(title: const Text('Lainnya'), actions: [_profile]),
    body: SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (_canBook)
                _tile(
                  'Pengajuan laboratorium',
                  'Ajukan dan pantau pemakaian lab',
                  Icons.assignment_outlined,
                  () => _open(
                    BookingScreen(api: widget.api, session: widget.session),
                  ),
                ),
              if (_hasSchedule && widget.session.role != 'Guru')
                _tile(
                  'Inventaris',
                  'Lihat perangkat dan aset sesuai izin',
                  Icons.inventory_2_outlined,
                  () => _open(_inventory(rootTab: false)),
                ),
              _qrTile(),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _page(int index) => switch (index) {
    0 => DashboardScreen(
      profile: _profile,
      school: widget.school,
      session: widget.session,
      api: widget.api,
      shortcuts: [
        _hasSchedule
            ? _tile(
                'Jadwal laboratorium',
                'Lihat pemakaian lab minggu ini',
                Icons.calendar_month_outlined,
                () => _select(1),
              )
            : _tile(
                'Inventaris perangkat',
                'Lihat perangkat dan aset sekolah',
                Icons.inventory_2_outlined,
                () => _select(1),
              ),
        _qrTile(),
      ],
    ),
    1 =>
      _hasSchedule
          ? ScheduleScreen(
              api: widget.api,
              session: widget.session,
              profile: _profile,
            )
          : _inventory(),
    2 => Scaffold(
      appBar: AppBar(title: const Text('Tiket layanan'), actions: [_profile]),
      body: SafeArea(
        child: TicketsScreen(api: widget.api, session: widget.session),
      ),
    ),
    _ => _more(),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopScope(
      canPop: _index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 0) _select(0);
      },
      child: Scaffold(
        body: _ReadScope(
          api: widget.api,
          child: IndexedStack(
            index: _index,
            children: [
              for (var index = 0; index < 4; index++)
                TickerMode(
                  enabled: index == _index,
                  child: _visited.contains(index)
                      ? _page(index)
                      : const SizedBox.shrink(),
                ),
            ],
          ),
        ),
        bottomNavigationBar: MediaQuery.viewInsetsOf(context).bottom > 0
            ? null
            : SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: Center(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Material(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                      color: colors.surface,
                      clipBehavior: Clip.antiAlias,
                      child: NavigationBarTheme(
                        data: NavigationBarThemeData(
                          iconTheme: WidgetStateProperty.resolveWith(
                            (states) => IconThemeData(
                              color: states.contains(WidgetState.selected)
                                  ? colors.onPrimary
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                          labelTextStyle: WidgetStateProperty.resolveWith(
                            (states) => theme.textTheme.labelSmall?.copyWith(
                              color: states.contains(WidgetState.selected)
                                  ? colors.primary
                                  : colors.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        child: NavigationBar(
                          selectedIndex: _index,
                          onDestinationSelected: _select,
                          height: 68,
                          backgroundColor: colors.surface,
                          surfaceTintColor: Colors.transparent,
                          indicatorColor: colors.primary,
                          elevation: 0,
                          destinations: [
                            const NavigationDestination(
                              icon: Icon(Icons.dashboard_outlined),
                              label: 'Beranda',
                            ),
                            if (_hasSchedule)
                              const NavigationDestination(
                                icon: Icon(Icons.calendar_month_outlined),
                                label: 'Jadwal',
                              )
                            else
                              const NavigationDestination(
                                icon: Icon(Icons.inventory_2_outlined),
                                label: 'Inventaris',
                              ),
                            const NavigationDestination(
                              icon: Icon(Icons.confirmation_number_outlined),
                              label: 'Tiket',
                            ),
                            const NavigationDestination(
                              icon: Icon(Icons.more_horiz),
                              label: 'Lainnya',
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

class _ReadScope extends StatelessWidget {
  const _ReadScope({required this.api, required this.child});
  final MobileApi api;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(child: child),
        ValueListenableBuilder<DateTime?>(
          valueListenable: api.lastOfflineRead,
          builder: (context, at, _) {
            if (at == null) return const SizedBox.shrink();
            final date = MaterialLocalizations.of(context).formatShortDate(at);
            final time = MaterialLocalizations.of(
              context,
            ).formatTimeOfDay(TimeOfDay.fromDateTime(at));
            return SafeArea(
              top: false,
              child: ListTile(
                leading: const Icon(Icons.cloud_off_outlined),
                dense: true,
                title: const Text('Offline - data dapat kedaluwarsa'),
                subtitle: Text(
                  'Terakhir tersinkron: $date $time. Buka ulang layar untuk menyegarkan.',
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
