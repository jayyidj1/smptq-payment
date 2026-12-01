import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_models.dart';
import '../../core/app_theme.dart';
import '../../core/app_data.dart';
import '../../data/spps_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/school_logo.dart';
import '../../shared/ui.dart';

class StudentShell extends StatefulWidget {
  const StudentShell({
    super.key,
    required this.repository,
    required this.studentId,
    required this.onLogout,
    required this.onOpenPortal,
  });

  final SppsRepository repository;
  final int studentId;
  final VoidCallback onLogout;
  final VoidCallback onOpenPortal;

  @override
  State<StudentShell> createState() => _StudentShellState();
}

class _StudentShellState extends State<StudentShell> {
  int _index = 0;
  late Future<StudentBillingData> _data;

  static const _titles = ['Dashboard Siswa', 'Tagihan Wajib', 'Profil Siswa'];

  @override
  void initState() {
    super.initState();
    _data = widget.repository.fetchStudentBilling(widget.studentId);
  }

  Future<void> _reload() async {
    final request = widget.repository.fetchStudentBilling(widget.studentId);
    setState(() {
      _data = request;
    });
    try {
      await request;
    } catch (_) {
      // FutureBuilder menampilkan error koneksi dan tombol coba lagi.
    }
  }

  Future<void> _changePassword() async {
    final result = await showFeatureForm(
      context,
      title: 'Ubah Password Siswa',
      fields: const [
        InputSpec('Password Lama', kind: InputKind.password),
        InputSpec('Password Baru', kind: InputKind.password),
        InputSpec('Konfirmasi Password', kind: InputKind.password),
      ],
    );
    if (result == null || !mounted) return;
    if (result['Password Baru'] != result['Konfirmasi Password']) {
      showAppMessage(context, 'Konfirmasi password tidak cocok.');
      return;
    }
    try {
      await widget.repository.changeCurrentPassword(
        oldPassword: result['Password Lama']!,
        newPassword: result['Password Baru']!,
      );
      if (mounted) {
        showAppMessage(context, 'Password Supabase Auth berhasil diperbarui.');
      }
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _StudentDashboard(data: _data, onRetry: _reload),
      _StudentBills(
        data: _data,
        repository: widget.repository,
        onRetry: _reload,
      ),
      _StudentProfile(
        data: _data,
        repository: widget.repository,
        studentId: widget.studentId,
        onChanged: _reload,
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const SchoolLogo(size: 36),
            const SizedBox(width: 10),
            Flexible(
              child: AppFitText(
                _titles[_index],
                style: Theme.of(context).appBarTheme.titleTextStyle,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh data database',
            onPressed: _reload,
            icon: const Icon(Icons.refresh_rounded),
          ),
          PopupMenuButton<String>(
            icon: const CircleAvatar(
              backgroundColor: AppColors.mintLight,
              child: Icon(
                Icons.person_outline_rounded,
                color: AppColors.primaryDark,
              ),
            ),
            onSelected: (value) {
              switch (value) {
                case 'profile':
                  setState(() => _index = 2);
                case 'password':
                  _changePassword();
                case 'portal':
                  widget.onOpenPortal();
                case 'logout':
                  widget.onLogout();
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'profile', child: Text('Profil')),
              PopupMenuItem(value: 'password', child: Text('Ubah Password')),
              PopupMenuItem(
                value: 'portal',
                child: Text('Kembali ke Portal Publik'),
              ),
              PopupMenuDivider(),
              PopupMenuItem(value: 'logout', child: Text('Logout')),
            ],
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.canvas, Colors.white, AppColors.mintLight],
          ),
        ),
        child: IndexedStack(index: _index, children: pages),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (value) => setState(() => _index = value),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Dashboard',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long_rounded),
            label: 'Tagihan',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}

class _StudentDashboard extends StatelessWidget {
  const _StudentDashboard({required this.data, required this.onRetry});

  final Future<StudentBillingData> data;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _StudentFuturePage(
      data: data,
      onRetry: onRetry,
      builder: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PageHeader(
            title: 'Assalamu’alaikum, ${data.student.fullName}',
            subtitle:
                'Ringkasan tagihan pribadi dari database tahun ajaran aktif.',
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              MetricCard(
                label: 'Sisa Wajib Rutin Bulanan',
                value: _rupiah(data.remainingMonthly),
                icon: Icons.calendar_month_outlined,
              ),
              MetricCard(
                label: 'Sisa Wajib Sekali Bayar',
                value: _rupiah(data.remainingFree),
                icon: Icons.payments_outlined,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Informasi Published',
            child: data.information.isEmpty
                ? const EmptyState(message: 'Belum ada informasi.')
                : Column(
                    children: data.information
                        .map(
                          (item) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.mintLight,
                              child: Icon(Icons.campaign_outlined),
                            ),
                            title: Text(item.title),
                            subtitle: Text(item.plainDescription),
                          ),
                        )
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _StudentBills extends StatelessWidget {
  const _StudentBills({
    required this.data,
    required this.repository,
    required this.onRetry,
  });

  final Future<StudentBillingData> data;
  final SppsRepository repository;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return _StudentFuturePage(
      data: data,
      onRetry: onRetry,
      builder: (data) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PageHeader(
            title: 'Tagihan Wajib Siswa',
            subtitle:
                'SPP tampil sebagai rutin bulanan; baju/seragam dan kewajiban sejenis tampil sebagai sekali bayar.',
          ),
          const SizedBox(height: 12),
          const _SimulationNotice(),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Ringkasan',
            child: Wrap(
              spacing: 12,
              children: [
                LabeledValue('Tahun Ajaran', AppData.activePeriod),
                LabeledValue(
                  'Total Sisa Rutin Bulanan',
                  _rupiah(data.remainingMonthly),
                ),
                LabeledValue(
                  'Total Sisa Sekali Bayar',
                  _rupiah(data.remainingFree),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Wajib • Rutin Bulanan',
            child: data.monthly.isEmpty
                ? const EmptyState(
                    message:
                        'Belum ada kewajiban rutin bulanan yang di-assign admin.',
                  )
                : SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 28,
                      horizontalMargin: 12,
                      dataRowMinHeight: 68,
                      dataRowMaxHeight: 96,
                      columns: const [
                        DataColumn(label: Text('Jenis Wajib')),
                        DataColumn(
                          label: SizedBox(
                            width: 112,
                            child: Text('Bulan', softWrap: false),
                          ),
                        ),
                        DataColumn(label: Text('Nominal')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('Tanggal Bayar')),
                        DataColumn(label: Text('Aksi')),
                      ],
                      rows: data.monthly
                          .map(
                            (bill) => DataRow(
                              cells: [
                                DataCell(
                                  Text(
                                    '${bill.name}\nWajib • ${bill.frequencyLabel}',
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 112,
                                    child: Text(
                                      bill.month,
                                      maxLines: 1,
                                      overflow: TextOverflow.visible,
                                      softWrap: false,
                                    ),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 116,
                                    child: Text(_rupiah(bill.amount)),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 124,
                                    child: StatusBadge(bill.statusLabel),
                                  ),
                                ),
                                DataCell(
                                  SizedBox(
                                    width: 112,
                                    child: Text(bill.paymentDate.ifEmpty('-')),
                                  ),
                                ),
                                DataCell(
                                  bill.isPaid
                                      ? const Text('-')
                                      : bill.isUpcoming
                                      ? const SizedBox(
                                          width: 112,
                                          child: Text('Belum bisa'),
                                        )
                                      : _DummyPayButton(
                                          repository: repository,
                                          billingType: 'BULAN',
                                          billingId: bill.id,
                                          billName:
                                              '${bill.name} - ${bill.month}',
                                          amount: bill.amount,
                                          onCompleted: onRetry,
                                        ),
                                ),
                              ],
                            ),
                          )
                          .toList(),
                    ),
                  ),
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Wajib • Sekali Bayar',
            child: data.free.isEmpty
                ? const EmptyState(
                    message:
                        'Belum ada kewajiban sekali bayar yang di-assign admin.',
                  )
                : Column(
                    children: data.free
                        .map(
                          (bill) => ResponsiveListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(bill.name),
                            subtitle: Text(
                              'Wajib • ${bill.frequencyLabel}\nTotal ${_rupiah(bill.amount)} • Dibayar ${_rupiah(bill.paid)} • Sisa ${_rupiah(bill.remaining)}',
                            ),
                            trailing: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                StatusBadge(bill.statusLabel),
                                if (!bill.isPaid)
                                  _DummyPayButton(
                                    repository: repository,
                                    billingType: 'BEBAS',
                                    billingId: bill.id,
                                    billName: bill.name,
                                    amount: bill.remaining,
                                    onCompleted: onRetry,
                                  ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SimulationNotice extends StatelessWidget {
  const _SimulationNotice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD54F)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.science_outlined, color: Color(0xFF8D6E00)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'SIMULASI/DUMMY: nomor VA tidak terhubung ke bank. Jangan melakukan transfer sungguhan.',
              style: TextStyle(
                color: Color(0xFF5D4A00),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DummyPayButton extends StatefulWidget {
  const _DummyPayButton({
    required this.repository,
    required this.billingType,
    required this.billingId,
    required this.billName,
    required this.amount,
    required this.onCompleted,
  });

  final SppsRepository repository;
  final String billingType;
  final int billingId;
  final String billName;
  final double amount;
  final Future<void> Function() onCompleted;

  @override
  State<_DummyPayButton> createState() => _DummyPayButtonState();
}

class _DummyPayButtonState extends State<_DummyPayButton> {
  bool _loading = false;

  Future<String?> _chooseBank() {
    return showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheetContext) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Pilih Virtual Account',
              style: Theme.of(
                sheetContext,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text('Semua pilihan berikut hanya untuk simulasi.'),
            const SizedBox(height: 4),
            Text('${widget.billName} • ${_rupiah(widget.amount)}'),
            const SizedBox(height: 14),
            for (final bank in const [
              ('BRI', 'Bank Rakyat Indonesia'),
              ('BNI', 'Bank Negara Indonesia'),
              ('BCA', 'Bank Central Asia'),
              ('MANDIRI', 'Bank Mandiri'),
            ])
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.mintLight,
                    child: Icon(
                      Icons.account_balance_outlined,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  title: Text(
                    bank.$1,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(bank.$2),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.pop(sheetContext, bank.$1),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pay() async {
    final bankCode = await _chooseBank();
    if (bankCode == null || !mounted) return;
    setState(() => _loading = true);
    try {
      final session = await widget.repository.createDummyStudentPayment(
        billingType: widget.billingType,
        billingId: widget.billingId,
        bankCode: bankCode,
      );
      if (!mounted) return;
      setState(() => _loading = false);
      final result = await showDialog<DummyPaymentResult>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DummyGatewayDialog(
          repository: widget.repository,
          session: session,
          billName: widget.billName,
        ),
      );
      if (!mounted || result == null) return;
      if (!result.isPaid) {
        showAppMessage(context, 'Nomor VA simulasi sudah kedaluwarsa.');
        return;
      }
      await widget.onCompleted();
      if (mounted) {
        showAppMessage(
          context,
          'Simulasi pembayaran selesai. Kwitansi ${result.receiptNumber}.',
        );
      }
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FilledButton.tonalIcon(
      onPressed: _loading ? null : _pay,
      icon: _loading
          ? const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.account_balance_wallet_outlined, size: 18),
      label: Text(_loading ? 'Membuat VA' : 'Bayar VA'),
    );
  }
}

class _DummyGatewayDialog extends StatefulWidget {
  const _DummyGatewayDialog({
    required this.repository,
    required this.session,
    required this.billName,
  });

  final SppsRepository repository;
  final DummyPaymentSession session;
  final String billName;

  @override
  State<_DummyGatewayDialog> createState() => _DummyGatewayDialogState();
}

class _DummyGatewayDialogState extends State<_DummyGatewayDialog> {
  bool _completing = false;
  String? _error;

  Future<void> _copyVa() async {
    await Clipboard.setData(ClipboardData(text: widget.session.vaNumber));
    if (mounted) showAppMessage(context, 'Nomor VA simulasi disalin.');
  }

  Future<void> _complete() async {
    setState(() {
      _completing = true;
      _error = null;
    });
    try {
      final result = await widget.repository.completeDummyStudentPayment(
        widget.session.sessionId,
      );
      if (mounted) Navigator.pop(context, result);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _completing = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AppColors.mintLight,
                    child: Icon(
                      Icons.account_balance_outlined,
                      color: AppColors.primaryDark,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'VA ${session.bankCode}',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const Text('Payment Gateway Simulasi'),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Tutup',
                    onPressed: _completing
                        ? null
                        : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3CD),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'SIMULASI / DUMMY — JANGAN TRANSFER SUNGGUHAN',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF6B5200),
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                widget.billName,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 4),
              Text(
                _rupiah(session.amount),
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Nomor Virtual Account',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                decoration: BoxDecoration(
                  color: AppColors.mintLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.primary.withAlpha(70)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        session.vaNumber,
                        style: const TextStyle(
                          fontSize: 20,
                          letterSpacing: 1.2,
                          fontWeight: FontWeight.w900,
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Salin nomor VA',
                      onPressed: _copyVa,
                      icon: const Icon(Icons.copy_rounded),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Berlaku sampai ${_formatDateTime(session.expiresAt)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 16),
              const Text(
                'Untuk demo, klik Done tanpa melakukan transfer. Tagihan akan ditandai lunas di database Supabase dan langsung terlihat oleh admin.',
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _completing ? null : _complete,
                icon: _completing
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.done_rounded),
                label: Text(
                  _completing ? 'Menyimpan...' : 'Done — Tandai Lunas',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentProfile extends StatelessWidget {
  const _StudentProfile({
    required this.data,
    required this.repository,
    required this.studentId,
    required this.onChanged,
  });

  final Future<StudentBillingData> data;
  final SppsRepository repository;
  final int studentId;
  final Future<void> Function() onChanged;

  Future<void> _edit(BuildContext context, StudentRecord student) async {
    final result = await showFeatureForm(
      context,
      title: 'Edit Profil Siswa',
      fields: [
        InputSpec(
          'Jenis Kelamin',
          kind: InputKind.select,
          options: const ['Laki-laki', 'Perempuan'],
          initialValue: student.genderLabel,
        ),
        InputSpec('Tempat Lahir', initialValue: student.bornPlace),
        InputSpec(
          'Tanggal Lahir',
          kind: InputKind.date,
          initialValue: student.bornDate,
        ),
        InputSpec('Hobi', required: false, initialValue: student.hobby),
        InputSpec('Telepon', required: false, initialValue: student.phone),
        InputSpec(
          'Alamat',
          kind: InputKind.multiline,
          initialValue: student.address,
        ),
        InputSpec('Nama Ibu', initialValue: student.motherName),
        InputSpec('Nama Ayah', initialValue: student.fatherName),
        InputSpec('Telepon Orang Tua', initialValue: student.parentPhone),
      ],
    );
    if (result == null || !context.mounted) return;
    try {
      await repository.updateStudentProfile(studentId, {
        'gender': result['Jenis Kelamin'] == 'Perempuan' ? 'P' : 'L',
        'born_place': result['Tempat Lahir'],
        'born_date': result['Tanggal Lahir'],
        'hobby': result['Hobi'],
        'phone': result['Telepon'],
        'address': result['Alamat'],
        'mother_name': result['Nama Ibu'],
        'father_name': result['Nama Ayah'],
        'parent_phone': result['Telepon Orang Tua'],
      });
      if (!context.mounted) return;
      showAppMessage(context, 'Profil tersimpan ke database.');
      await onChanged();
    } on ApiException catch (error) {
      if (context.mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _StudentFuturePage(
      data: data,
      onRetry: onChanged,
      builder: (data) {
        final student = data.student;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: 'Profil Siswa',
              subtitle: 'Data identitas dari tabel student.',
              actions: [
                FilledButton.icon(
                  onPressed: () => _edit(context, student),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit Profil'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SectionCard(
              child: Column(
                children: [
                  const CircleAvatar(
                    radius: 44,
                    backgroundColor: AppColors.mintLight,
                    child: Icon(Icons.person_outline, size: 44),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 12,
                    children: [
                      LabeledValue('NIS', student.nis),
                      LabeledValue('NISN', student.nisn.ifEmpty('-')),
                      LabeledValue('Nama Lengkap', student.fullName),
                      LabeledValue('Jenis Kelamin', student.genderLabel),
                      LabeledValue(
                        'Tempat/Tanggal Lahir',
                        '${student.bornPlace.ifEmpty('-')}, ${student.bornDate.ifEmpty('-')}',
                      ),
                      LabeledValue('Hobi', student.hobby.ifEmpty('-')),
                      LabeledValue('Telepon', student.phone.ifEmpty('-')),
                      LabeledValue('Alamat', student.address.ifEmpty('-')),
                      LabeledValue('Nama Ibu', student.motherName.ifEmpty('-')),
                      LabeledValue(
                        'Nama Ayah',
                        student.fatherName.ifEmpty('-'),
                      ),
                      LabeledValue(
                        'Telepon Orang Tua',
                        student.parentPhone.ifEmpty('-'),
                      ),
                      LabeledValue('Kelas', student.className),
                      LabeledValue('Status', student.statusLabel),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StudentFuturePage extends StatelessWidget {
  const _StudentFuturePage({
    required this.data,
    required this.onRetry,
    required this.builder,
  });

  final Future<StudentBillingData> data;
  final Future<void> Function() onRetry;
  final Widget Function(StudentBillingData data) builder;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StudentBillingData>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ErrorState(
            message: error is ApiException
                ? error.message
                : 'Data siswa tidak dapat dimuat.',
            onRetry: () => onRetry(),
          );
        }
        return AppPageBackground(
          maxWidth: 1100,
          onRefresh: onRetry,
          child: builder(snapshot.requireData),
        );
      },
    );
  }
}

String _rupiah(num value) {
  final digits = value.round().toString();
  final buffer = StringBuffer('Rp');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

String _formatDateTime(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)} WIB';
}

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}
