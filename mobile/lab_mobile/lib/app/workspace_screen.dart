import 'package:flutter/material.dart';

import 'package:lab_mobile/core/api.dart';
import 'package:lab_mobile/features/asset_qr/asset_qr_screen.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';
import 'package:lab_mobile/features/inventory/inventory_screen.dart';
import 'package:lab_mobile/features/schedule/schedule_screen.dart';
import 'package:lab_mobile/features/tickets/tickets_screen.dart';
import 'package:lab_mobile/theme/web_theme.dart';

class SessionWorkspace extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final role = session.role;
    final canBook = const {'Guru', 'Kepala Lab', 'Admin'}.contains(role);
    final canSeeSchedule = canBook || role == 'Koordinator Lab';
    final actions =
        <({String title, String hint, IconData icon, WidgetBuilder page})>[
          if (canSeeSchedule)
            (
              title: 'Jadwal laboratorium',
              hint: 'Lihat jadwal pemakaian mingguan',
              icon: Icons.calendar_month_outlined,
              page: (_) => ScheduleScreen(api: api, session: session),
            ),
          if (canBook)
            (
              title: 'Pengajuan laboratorium',
              hint: 'Buat dan pantau pengajuan sesuai peran',
              icon: Icons.assignment_outlined,
              page: (_) => BookingScreen(api: api, session: session),
            ),
          (
            title: 'Tiket layanan',
            hint: 'Lihat tiket yang dapat kamu akses',
            icon: Icons.confirmation_number_outlined,
            page: (_) => Scaffold(
              appBar: AppBar(title: const Text('Tiket layanan')),
              body: SafeArea(
                child: TicketsScreen(api: api, session: session),
              ),
            ),
          ),
          (
            title: 'Pindai QR aset',
            hint: 'Buka informasi publik perangkat',
            icon: Icons.qr_code_scanner,
            page: (_) => AssetQrScreen(api: api),
          ),
          if (role != 'Guru')
            (
              title: 'Inventaris',
              hint: 'Lihat perangkat dan aset sesuai izin',
              icon: Icons.inventory_2_outlined,
              page: (_) => Scaffold(
                appBar: AppBar(title: const Text('Inventaris')),
                body: SafeArea(
                  child: InventoryScreen(api: api, session: session),
                ),
              ),
            ),
        ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ruang kerja'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: onExit,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Keluar'),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius: BorderRadius.circular(webRadius),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.school_outlined, color: colors.onPrimary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                school,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  color: colors.onPrimary,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${session.name} - $role',
                                style: TextStyle(color: colors.onPrimary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Semantics(
                  header: true,
                  child: Text(
                    'Akses cepat',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                const SizedBox(height: 10),
                for (final action in actions)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      leading: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.primaryContainer,
                          borderRadius: BorderRadius.circular(webRadius),
                        ),
                        child: SizedBox.square(
                          dimension: 40,
                          child: Icon(
                            action.icon,
                            size: 20,
                            color: colors.onPrimaryContainer,
                          ),
                        ),
                      ),
                      title: Text(
                        action.title,
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Text(action.hint),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        api.clearOfflineIndicator();
                        await Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (context) => _ReadScope(
                              api: api,
                              child: action.page(context),
                            ),
                          ),
                        );
                        if (context.mounted) api.clearOfflineIndicator();
                      },
                    ),
                  ),
              ],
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
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: child),
          ValueListenableBuilder<DateTime?>(
            valueListenable: api.lastOfflineRead,
            builder: (context, at, _) {
              if (at == null) return const SizedBox.shrink();
              final date = MaterialLocalizations.of(
                context,
              ).formatShortDate(at);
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
      ),
    );
  }
}
