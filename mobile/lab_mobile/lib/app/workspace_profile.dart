import 'package:flutter/material.dart';
import 'package:lab_mobile/features/auth/auth_api.dart';

class WorkspaceProfile extends StatelessWidget {
  const WorkspaceProfile({
    super.key,
    required this.session,
    required this.hasSchedule,
    required this.canBook,
    required this.onExit,
  });

  final Session session;
  final bool hasSchedule;
  final bool canBook;
  final VoidCallback? onExit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return PopupMenuButton<bool>(
      tooltip: 'Profil',
      icon: CircleAvatar(
        radius: 16,
        backgroundColor: colors.primaryContainer,
        foregroundColor: colors.onPrimaryContainer,
        child: const Icon(Icons.person_outline, size: 19),
      ),
      onSelected: (guide) {
        if (!guide) {
          onExit?.call();
          return;
        }
        showDialog<void>(
          context: context,
          builder: (_) => _WorkspaceGuide(
            hasSchedule: hasSchedule,
            canBook: canBook,
            role: session.role,
          ),
        );
      },
      itemBuilder: (context) => [
        PopupMenuItem<bool>(
          enabled: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(session.name, style: theme.textTheme.titleSmall),
              Text(session.role, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        const PopupMenuDivider(),
        const PopupMenuItem<bool>(
          value: true,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.tour_outlined),
            title: Text('Panduan aplikasi'),
          ),
        ),
        PopupMenuItem<bool>(
          value: false,
          enabled: onExit != null,
          child: const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.logout),
            title: Text('Keluar'),
          ),
        ),
      ],
    );
  }
}

class _WorkspaceGuide extends StatefulWidget {
  const _WorkspaceGuide({
    required this.hasSchedule,
    required this.canBook,
    required this.role,
  });
  final bool hasSchedule;
  final bool canBook;
  final String role;

  @override
  State<_WorkspaceGuide> createState() => _WorkspaceGuideState();
}

class _WorkspaceGuideState extends State<_WorkspaceGuide> {
  int _step = 0;

  @override
  Widget build(BuildContext context) {
    final steps = <(IconData, String, String)>[
      (
        Icons.dashboard_outlined,
        'Beranda',
        'Lihat ringkasan tiket dan data laboratorium yang tersedia untuk akun Anda',
      ),
      if (widget.hasSchedule)
        (
          Icons.calendar_month_outlined,
          'Jadwal',
          'Pilih laboratorium dan lihat pemakaian minggu ini',
        )
      else
        (
          Icons.inventory_2_outlined,
          'Inventaris',
          'Temukan perangkat laboratorium dan aset sekolah',
        ),
      (
        Icons.confirmation_number_outlined,
        'Tiket',
        'Laporkan kendala dan pantau penanganannya melalui riwayat tiket',
      ),
      if (widget.canBook)
        (
          Icons.assignment_outlined,
          'Pengajuan lab',
          'Buka Lainnya untuk mengajukan jadwal atau memeriksa status pengajuan',
        )
      else if (widget.role != 'Guru' && widget.hasSchedule)
        (
          Icons.inventory_2_outlined,
          'Inventaris',
          'Buka Lainnya untuk melihat perangkat dan aset sesuai akses Anda',
        ),
      (
        Icons.qr_code_scanner,
        'Pindai QR',
        'Buka Lainnya lalu pindai label perangkat untuk melihat informasi publik',
      ),
      (
        Icons.person_outline,
        'Profil',
        'Ketuk ikon profil untuk membuka panduan ini lagi atau keluar dari akun',
      ),
    ];
    final (icon, title, message) = steps[_step];
    final last = _step == steps.length - 1;
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      scrollable: true,
      icon: Icon(icon, color: colors.primary),
      title: Text(title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Text('Langkah ${_step + 1} dari ${steps.length}'),
          LinearProgressIndicator(value: (_step + 1) / steps.length),
          Text(message),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Tutup'),
        ),
        if (_step > 0)
          TextButton(
            onPressed: () => setState(() => _step--),
            child: const Text('Kembali'),
          ),
        FilledButton(
          onPressed: () =>
              last ? Navigator.pop(context) : setState(() => _step++),
          child: Text(last ? 'Selesai' : 'Lanjut'),
        ),
      ],
    );
  }
}
