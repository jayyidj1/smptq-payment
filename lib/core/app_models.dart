import 'package:flutter/material.dart';

enum AppRole { superuser, user, student }

extension AppRoleLabel on AppRole {
  String get label => switch (this) {
    AppRole.superuser => 'SUPERUSER',
    AppRole.user => 'USER',
    AppRole.student => 'Siswa',
  };

  bool get isAdmin => this != AppRole.student;
  bool get isSuperuser => this == AppRole.superuser;
}

enum AdminPageId {
  dashboard,
  periods,
  classes,
  majors,
  students,
  graduation,
  promotion,
  studentPayments,
  pos,
  paymentTypes,
  expenses,
  income,
  financialReport,
  recap,
  information,
  schoolSettings,
  months,
  users,
  backup,
  logs,
  holidayImport,
  profile,
}

class AdminDestination {
  const AdminDestination({
    required this.id,
    required this.label,
    required this.icon,
    required this.group,
    this.superuserOnly = false,
    this.hiddenSupport = false,
  });

  final AdminPageId id;
  final String label;
  final IconData icon;
  final String group;
  final bool superuserOnly;
  final bool hiddenSupport;
}

const adminDestinations = <AdminDestination>[
  AdminDestination(
    id: AdminPageId.dashboard,
    label: 'Dashboard',
    icon: Icons.dashboard_outlined,
    group: 'Utama',
  ),
  AdminDestination(
    id: AdminPageId.periods,
    label: 'Tahun Pelajaran',
    icon: Icons.date_range_outlined,
    group: 'Master Data',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.classes,
    label: 'Kelas',
    icon: Icons.meeting_room_outlined,
    group: 'Master Data',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.majors,
    label: 'Program Keahlian',
    icon: Icons.school_outlined,
    group: 'Master Data',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.students,
    label: 'Siswa',
    icon: Icons.groups_outlined,
    group: 'Master Data',
  ),
  AdminDestination(
    id: AdminPageId.graduation,
    label: 'Kelulusan',
    icon: Icons.workspace_premium_outlined,
    group: 'Master Data',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.promotion,
    label: 'Kenaikan Kelas',
    icon: Icons.trending_up,
    group: 'Master Data',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.studentPayments,
    label: 'Pembayaran Siswa',
    icon: Icons.payments_outlined,
    group: 'Pembayaran',
  ),
  AdminDestination(
    id: AdminPageId.pos,
    label: 'Pos Keuangan',
    icon: Icons.account_balance_wallet_outlined,
    group: 'Keuangan',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.paymentTypes,
    label: 'Jenis Pembayaran',
    icon: Icons.receipt_long_outlined,
    group: 'Keuangan',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.expenses,
    label: 'Pengeluaran',
    icon: Icons.arrow_circle_up_outlined,
    group: 'Pemasukan/Pengeluaran',
  ),
  AdminDestination(
    id: AdminPageId.income,
    label: 'Pemasukan',
    icon: Icons.arrow_circle_down_outlined,
    group: 'Pemasukan/Pengeluaran',
  ),
  AdminDestination(
    id: AdminPageId.financialReport,
    label: 'Laporan Keuangan',
    icon: Icons.assessment_outlined,
    group: 'Laporan',
  ),
  AdminDestination(
    id: AdminPageId.recap,
    label: 'Rekapitulasi',
    icon: Icons.table_chart_outlined,
    group: 'Laporan',
  ),
  AdminDestination(
    id: AdminPageId.information,
    label: 'Informasi',
    icon: Icons.campaign_outlined,
    group: 'Informasi',
  ),
  AdminDestination(
    id: AdminPageId.schoolSettings,
    label: 'Sekolah',
    icon: Icons.settings_outlined,
    group: 'Pengaturan',
  ),
  AdminDestination(
    id: AdminPageId.months,
    label: 'Bulan',
    icon: Icons.calendar_month_outlined,
    group: 'Pengaturan',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.users,
    label: 'Manajemen Pengguna',
    icon: Icons.manage_accounts_outlined,
    group: 'Sistem',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.backup,
    label: 'Backup Data',
    icon: Icons.backup_outlined,
    group: 'Sistem',
    superuserOnly: true,
  ),
  AdminDestination(
    id: AdminPageId.logs,
    label: 'Log Aktivitas',
    icon: Icons.history_outlined,
    group: 'Pendukung',
    superuserOnly: true,
    hiddenSupport: true,
  ),
  AdminDestination(
    id: AdminPageId.holidayImport,
    label: 'Import Hari Libur',
    icon: Icons.event_available_outlined,
    group: 'Pendukung',
    superuserOnly: true,
    hiddenSupport: true,
  ),
  AdminDestination(
    id: AdminPageId.profile,
    label: 'Profil Admin',
    icon: Icons.person_outline,
    group: 'Akun',
    hiddenSupport: true,
  ),
];

enum InputKind {
  text,
  number,
  email,
  password,
  date,
  multiline,
  select,
  upload,
}

class InputSpec {
  const InputSpec(
    this.label, {
    this.kind = InputKind.text,
    this.required = true,
    this.options = const [],
    this.initialValue,
    this.helperText,
  });

  final String label;
  final InputKind kind;
  final bool required;
  final List<String> options;
  final String? initialValue;
  final String? helperText;
}

class ModuleSpec {
  const ModuleSpec({
    required this.title,
    required this.description,
    required this.searchHint,
    required this.pageSize,
    required this.columns,
    required this.rows,
    required this.fields,
    this.batchFields = const [],
    this.deleteBlockedMessage,
  });

  final String title;
  final String description;
  final String searchHint;
  final int pageSize;
  final List<String> columns;
  final List<List<String>> rows;
  final List<InputSpec> fields;
  final List<InputSpec> batchFields;
  final String? deleteBlockedMessage;
}
