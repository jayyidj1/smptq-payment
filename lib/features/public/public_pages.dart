import 'package:flutter/material.dart';

import '../../core/app_models.dart';
import '../../core/app_theme.dart';
import '../../core/app_data.dart';
import '../../data/spps_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/school_logo.dart';
import '../../shared/ui.dart';

class PublicPortalPage extends StatelessWidget {
  const PublicPortalPage({
    super.key,
    required this.repository,
    required this.onAdminLogin,
    required this.onStudentLogin,
  });

  final SppsRepository repository;
  final ValueChanged<AppRole> onAdminLogin;
  final ValueChanged<int> onStudentLogin;

  void _open(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        title: 'Login Admin',
        description: 'Masuk ke panel pengelolaan sekolah.',
        icon: Icons.admin_panel_settings_outlined,
        onTap: () => _open(
          context,
          AdminLoginPage(repository: repository, onLogin: onAdminLogin),
        ),
      ),
      (
        title: 'Cek Pembayaran',
        description: 'Cek status tagihan menggunakan tahun ajaran dan NIS.',
        icon: Icons.search_outlined,
        onTap: () =>
            _open(context, PublicPaymentCheckPage(repository: repository)),
      ),
      (
        title: 'Login Siswa',
        description: 'Lihat tagihan, informasi, dan profil siswa.',
        icon: Icons.school_outlined,
        onTap: () => _open(
          context,
          StudentLoginPage(repository: repository, onLogin: onStudentLogin),
        ),
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final sideBySide =
                constraints.maxWidth >= 560 &&
                constraints.maxWidth > constraints.maxHeight;
            final compact = constraints.maxHeight < 720 || sideBySide;
            final veryCompact = constraints.maxHeight < 560;
            final pagePadding = compact ? 12.0 : 18.0;
            final gap = compact ? 10.0 : 16.0;

            Widget accessOptions() => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Pilih akses portal',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                SizedBox(height: compact ? 8 : 12),
                Expanded(
                  child: Column(
                    children: [
                      for (var index = 0; index < options.length; index++) ...[
                        if (index > 0) SizedBox(height: gap),
                        Expanded(
                          child: _PortalActionCard(
                            title: options[index].title,
                            description: options[index].description,
                            icon: options[index].icon,
                            onTap: options[index].onTap,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            );

            final header = _PortalHeader(
              compact: compact,
              veryCompact: veryCompact,
            );
            final layout = sideBySide
                ? Row(
                    children: [
                      Expanded(flex: 5, child: Center(child: header)),
                      SizedBox(width: gap),
                      Expanded(flex: 6, child: accessOptions()),
                    ],
                  )
                : Column(
                    children: [
                      header,
                      SizedBox(height: gap),
                      Expanded(child: accessOptions()),
                    ],
                  );

            return AppPageBackground(
              maxWidth: 980,
              scrollable: false,
              padding: EdgeInsets.all(pagePadding),
              child: SizedBox(
                height: constraints.maxHeight - (pagePadding * 2),
                child: layout,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PortalHeader extends StatelessWidget {
  const _PortalHeader({required this.compact, required this.veryCompact});

  final bool compact;
  final bool veryCompact;

  @override
  Widget build(BuildContext context) {
    final logoSize = veryCompact ? 52.0 : (compact ? 64.0 : 88.0);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(veryCompact ? 12 : (compact ? 14 : 22)),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white, AppColors.mintLight, AppColors.lime],
        ),
        borderRadius: BorderRadius.circular(compact ? 22 : 28),
        border: Border.all(color: AppColors.border),
        boxShadow: const [
          BoxShadow(
            color: Color(0x183C9B68),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .78),
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x223C9B68),
                  blurRadius: 18,
                  offset: Offset(0, 8),
                ),
              ],
            ),
            child: SchoolLogo(size: logoSize),
          ),
          SizedBox(height: veryCompact ? 7 : 10),
          if (veryCompact)
            Text(
              'Portal Pembayaran',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w800,
              ),
            )
          else
            const Chip(
              avatar: Icon(Icons.verified_rounded, size: 17),
              label: Text('Portal Pembayaran'),
            ),
          SizedBox(height: veryCompact ? 2 : 7),
          AppFitText(
            AppData.schoolName,
            textAlign: TextAlign.center,
            alignment: Alignment.center,
            style:
                (compact
                        ? Theme.of(context).textTheme.titleLarge
                        : Theme.of(context).textTheme.headlineMedium)
                    ?.copyWith(color: AppColors.primaryDark),
          ),
          if (!veryCompact) ...[
            const SizedBox(height: 4),
            Text(
              'Akses informasi dan layanan pembayaran dalam satu tempat.',
              textAlign: TextAlign.center,
              style: compact
                  ? Theme.of(context).textTheme.bodySmall
                  : Theme.of(context).textTheme.bodyLarge,
            ),
          ],
        ],
      ),
    );
  }
}

class _PortalActionCard extends StatelessWidget {
  const _PortalActionCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            constraints.maxWidth < 540 || constraints.maxHeight < 190;
        final veryCompact = constraints.maxHeight < 92;
        final iconTile = Container(
          width: veryCompact ? 42 : (compact ? 52 : 62),
          height: veryCompact ? 42 : (compact ? 52 : 62),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.mint, AppColors.lime],
            ),
            borderRadius: BorderRadius.circular(veryCompact ? 14 : 18),
          ),
          child: Icon(
            icon,
            size: veryCompact ? 22 : (compact ? 26 : 30),
            color: AppColors.primaryDark,
          ),
        );
        final text = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppFitText(
              title,
              style: veryCompact
                  ? Theme.of(context).textTheme.titleMedium
                  : Theme.of(context).textTheme.titleLarge,
            ),
            SizedBox(height: veryCompact ? 1 : 4),
            if (veryCompact)
              AppFitText(
                description,
                style: Theme.of(context).textTheme.bodySmall,
              )
            else
              Text(description),
          ],
        );
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey(title),
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Ink(
              padding: EdgeInsets.all(veryCompact ? 10 : (compact ? 14 : 22)),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Colors.white, AppColors.mintLight],
                ),
              ),
              child: compact
                  ? Row(
                      children: [
                        iconTile,
                        SizedBox(width: veryCompact ? 10 : 14),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, textConstraints) => FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: SizedBox(
                                width: textConstraints.maxWidth,
                                child: text,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          size: veryCompact ? 20 : 24,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        iconTile,
                        const Spacer(),
                        text,
                        const SizedBox(height: 12),
                        const Align(
                          alignment: Alignment.centerRight,
                          child: Icon(Icons.arrow_forward_rounded),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class AdminLoginPage extends StatefulWidget {
  const AdminLoginPage({
    super.key,
    required this.repository,
    required this.onLogin,
  });

  final SppsRepository repository;
  final ValueChanged<AppRole> onLogin;

  @override
  State<AdminLoginPage> createState() => _AdminLoginPageState();
}

class _AdminLoginPageState extends State<AdminLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _submitting = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final session = await widget.repository.loginAdmin(
        _email.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      widget.onLogin(
        session.role == 'SUPERUSER' ? AppRole.superuser : AppRole.user,
      );
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'API database tidak dapat dihubungi.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      title: 'Login Admin',
      subtitle: AppData.schoolName,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'Email',
              controller: _email,
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Email wajib diisi';
                }
                if (!value.contains('@')) return 'Format email tidak valid';
                return null;
              },
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Password',
              controller: _password,
              icon: Icons.lock_outline,
              obscureText: _obscurePassword,
              suffixIcon: IconButton(
                key: const ValueKey('toggle-admin-password-visibility'),
                tooltip: _obscurePassword
                    ? 'Tampilkan password'
                    : 'Sembunyikan password',
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
              validator: (value) => value == null || value.isEmpty
                  ? 'Password wajib diisi'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Memeriksa...' : 'Masuk'),
            ),
            const SizedBox(height: 14),
            Text(
              'Gunakan akun admin yang tersimpan di database.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class StudentLoginPage extends StatefulWidget {
  const StudentLoginPage({
    super.key,
    required this.repository,
    required this.onLogin,
  });

  final SppsRepository repository;
  final ValueChanged<int> onLogin;

  @override
  State<StudentLoginPage> createState() => _StudentLoginPageState();
}

class _StudentLoginPageState extends State<StudentLoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _nis = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _nis.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = null);
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    try {
      final session = await widget.repository.loginStudent(
        _nis.text.trim(),
        _password.text,
      );
      if (!mounted) return;
      widget.onLogin(session.student.id);
      Navigator.of(context).pop();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'API database tidak dapat dihubungi.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _AuthScaffold(
      title: 'Login Siswa',
      subtitle: AppData.schoolName,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTextField(
              label: 'NIS',
              controller: _nis,
              icon: Icons.badge_outlined,
              keyboardType: TextInputType.number,
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'NIS wajib diisi'
                  : null,
            ),
            const SizedBox(height: 14),
            AppTextField(
              label: 'Password',
              controller: _password,
              icon: Icons.lock_outline,
              obscureText: true,
              validator: (value) => value == null || value.isEmpty
                  ? 'Password wajib diisi'
                  : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Text(_submitting ? 'Memeriksa...' : 'Masuk'),
            ),
            const SizedBox(height: 14),
            Text(
              'Gunakan NIS dan password siswa yang tersimpan di database.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthScaffold extends StatelessWidget {
  const _AuthScaffold({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kembali ke Portal')),
      body: AppPageBackground(
        maxWidth: 430,
        child: SectionCard(
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: AppColors.mintLight,
                  shape: BoxShape.circle,
                ),
                child: const SchoolLogo(size: 78),
              ),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(subtitle, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _ResponsivePaymentForm extends StatelessWidget {
  const _ResponsivePaymentForm({
    required this.period,
    required this.onPeriodChanged,
    required this.nisController,
    required this.onSubmit,
  });

  final String period;
  final ValueChanged<String> onPeriodChanged;
  final TextEditingController nisController;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final fieldWidth = constraints.maxWidth < 610
            ? constraints.maxWidth
            : 280.0;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: fieldWidth,
              child: DropdownButtonFormField<String>(
                initialValue: period,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Tahun Ajaran',
                  prefixIcon: Icon(Icons.calendar_month_outlined),
                ),
                items: [AppData.activePeriod]
                    .map(
                      (value) => DropdownMenuItem(
                        value: value,
                        child: AppFitText(value),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) onPeriodChanged(value);
                },
              ),
            ),
            SizedBox(
              width: fieldWidth,
              child: AppTextField(
                label: 'NIS',
                controller: nisController,
                icon: Icons.badge_outlined,
                keyboardType: TextInputType.number,
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'NIS wajib diisi'
                    : null,
              ),
            ),
            SizedBox(
              width: constraints.maxWidth < 610 ? constraints.maxWidth : null,
              child: FilledButton.icon(
                onPressed: onSubmit,
                icon: const Icon(Icons.search_rounded),
                label: const Text('Cek pembayaran'),
              ),
            ),
          ],
        );
      },
    );
  }
}

class PublicPaymentCheckPage extends StatefulWidget {
  const PublicPaymentCheckPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<PublicPaymentCheckPage> createState() => _PublicPaymentCheckPageState();
}

class _PublicPaymentCheckPageState extends State<PublicPaymentCheckPage> {
  final _formKey = GlobalKey<FormState>();
  final _nis = TextEditingController();
  String _period = AppData.activePeriod;
  StudentBillingData? _data;
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _nis.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
      _data = null;
    });
    try {
      final data = await widget.repository.fetchPublicBilling(_nis.text.trim());
      if (mounted) setState(() => _data = data);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'API database tidak dapat dihubungi.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    if (_nis.text.trim().isNotEmpty) {
      await _search();
      return;
    }
    try {
      final bootstrap = await widget.repository.fetchBootstrap();
      AppData.applyBootstrap(bootstrap);
      if (mounted) {
        setState(() {
          _period = AppData.activePeriod;
          _error = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cek Pembayaran')),
      body: AppPageBackground(
        maxWidth: 1000,
        onRefresh: _refresh,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PageHeader(
              title: 'Cek Pembayaran Siswa',
              subtitle:
                  'Masukkan tahun ajaran dan NIS untuk melihat ringkasan tagihan.',
            ),
            const SizedBox(height: 18),
            SectionCard(
              child: Form(
                key: _formKey,
                child: _ResponsivePaymentForm(
                  period: _period,
                  onPeriodChanged: (value) => _period = value,
                  nisController: _nis,
                  onSubmit: _loading ? () {} : _search,
                ),
              ),
            ),
            if (_loading) ...[
              const SizedBox(height: 18),
              const Center(child: CircularProgressIndicator()),
            ],
            if (_error != null) ...[
              const SizedBox(height: 18),
              ErrorState(message: _error!, onRetry: _search),
            ],
            if (_data != null) ...[
              const SizedBox(height: 18),
              SectionCard(
                title: 'Data Siswa',
                child: Wrap(
                  spacing: 24,
                  children: [
                    LabeledValue('Tahun Ajaran', _period),
                    LabeledValue('NIS', _data!.student.nis),
                    LabeledValue('Nama Siswa', _data!.student.fullName),
                    LabeledValue('Nama Ibu', _data!.student.motherName),
                    LabeledValue('Kelas', _data!.student.className),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              _PublicBills(data: _data!),
            ],
          ],
        ),
      ),
    );
  }
}

class _PublicBills extends StatelessWidget {
  const _PublicBills({required this.data});

  final StudentBillingData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SectionCard(
          title: 'Wajib • Rutin Bulanan',
          child: data.monthly.isEmpty
              ? const EmptyState(message: 'Belum ada kewajiban rutin bulanan.')
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columnSpacing: 28,
                    horizontalMargin: 12,
                    dataRowMinHeight: 60,
                    dataRowMaxHeight: 84,
                    columns: const [
                      DataColumn(label: Text('Jenis')),
                      DataColumn(
                        label: SizedBox(
                          width: 112,
                          child: Text('Bulan', softWrap: false),
                        ),
                      ),
                      DataColumn(label: Text('Nominal')),
                      DataColumn(label: Text('Status')),
                    ],
                    rows: data.monthly
                        .map(
                          (bill) => DataRow(
                            cells: [
                              DataCell(
                                SizedBox(
                                  width: 190,
                                  child: Text(bill.name, softWrap: true),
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
              ? const EmptyState(message: 'Belum ada kewajiban sekali bayar.')
              : Column(
                  children: data.free
                      .map(
                        (bill) => ResponsiveListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(bill.name),
                          subtitle: Text(
                            '${bill.frequencyLabel} • Total ${_rupiah(bill.amount)} • Dibayar ${_rupiah(bill.paid)} • Sisa ${_rupiah(bill.remaining)}',
                          ),
                          trailing: StatusBadge(bill.statusLabel),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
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
