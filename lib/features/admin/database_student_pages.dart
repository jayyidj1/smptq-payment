import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_models.dart';
import '../../core/app_data.dart';
import '../../data/spps_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/ui.dart';
import 'database_master_pages.dart';

class DatabaseStudentManagementPage extends StatefulWidget {
  const DatabaseStudentManagementPage({
    super.key,
    required this.role,
    required this.repository,
  });

  final AppRole role;
  final SppsRepository repository;

  @override
  State<DatabaseStudentManagementPage> createState() =>
      _DatabaseStudentManagementPageState();
}

class _DatabaseStudentManagementPageState
    extends State<DatabaseStudentManagementPage> {
  List<StudentRecord> _students = const [];
  final _selected = <int>{};
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _bulkDeleting = false;
  int _page = 0;

  bool get _canMutate => widget.role.isSuperuser;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final students = await widget.repository.fetchStudents();
      if (mounted) {
        setState(() {
          _students = students;
          _selected.clear();
          _page = 0;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'API database tidak tersedia.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStudentForm([StudentRecord? student]) async {
    final classNames = AppData.classOptions.values.toList();
    if (classNames.isEmpty) {
      showAppMessage(context, 'Tambahkan kelas terlebih dahulu.');
      return;
    }
    final result = await showFeatureForm(
      context,
      title: student == null ? 'Tambah Siswa' : 'Edit Siswa',
      submitLabel: 'Simpan ke Database',
      fields: [
        InputSpec('NIS', kind: InputKind.number, initialValue: student?.nis),
        InputSpec('NISN', kind: InputKind.number, initialValue: student?.nisn),
        InputSpec('Nama Lengkap', initialValue: student?.fullName),
        InputSpec(
          'Jenis Kelamin',
          kind: InputKind.select,
          options: const ['Laki-laki', 'Perempuan'],
          initialValue: student?.genderLabel ?? 'Laki-laki',
        ),
        InputSpec('Tempat Lahir', initialValue: student?.bornPlace),
        InputSpec(
          'Tanggal Lahir',
          kind: InputKind.date,
          initialValue: student?.bornDate,
        ),
        InputSpec('Hobi', required: false, initialValue: student?.hobby),
        InputSpec('Telepon', required: false, initialValue: student?.phone),
        InputSpec(
          'Alamat',
          kind: InputKind.multiline,
          initialValue: student?.address,
        ),
        InputSpec('Nama Ibu', initialValue: student?.motherName),
        InputSpec('Nama Ayah', initialValue: student?.fatherName),
        InputSpec('Telepon Orang Tua', initialValue: student?.parentPhone),
        InputSpec(
          'Kelas',
          kind: InputKind.select,
          options: classNames,
          initialValue: student?.className ?? classNames.first,
        ),
        InputSpec(
          'Status',
          kind: InputKind.select,
          options: const ['Aktif', 'Nonaktif'],
          initialValue: student?.statusLabel ?? 'Aktif',
        ),
        if (student == null)
          const InputSpec('Password Awal', kind: InputKind.password),
        if (student == null)
          const InputSpec('Konfirmasi Password', kind: InputKind.password),
      ],
    );
    if (result == null || !mounted) return;
    final password = result['Password Awal'];
    if (student == null && password != result['Konfirmasi Password']) {
      showAppMessage(context, 'Konfirmasi password tidak cocok.');
      return;
    }
    final classEntry = AppData.classOptions.entries.firstWhere(
      (entry) => entry.value == result['Kelas'],
    );
    final record = StudentRecord(
      id: student?.id ?? 0,
      nis: result['NIS'] ?? '',
      nisn: result['NISN'] ?? '',
      fullName: result['Nama Lengkap'] ?? '',
      gender: result['Jenis Kelamin'] == 'Perempuan' ? 'P' : 'L',
      bornPlace: result['Tempat Lahir'] ?? '',
      bornDate: result['Tanggal Lahir'] ?? '',
      image: student?.image ?? '',
      phone: result['Telepon'] ?? '',
      hobby: result['Hobi'] ?? '',
      address: result['Alamat'] ?? '',
      motherName: result['Nama Ibu'] ?? '',
      fatherName: result['Nama Ayah'] ?? '',
      parentPhone: result['Telepon Orang Tua'] ?? '',
      classId: classEntry.key,
      className: classEntry.value,
      majorsId: student?.majorsId ?? 0,
      majorsName: student?.majorsName ?? '',
      isActive: result['Status'] == 'Aktif',
    );
    try {
      await widget.repository.saveStudent(record, password: password);
      if (!mounted) return;
      showAppMessage(context, 'Data siswa tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _resetPassword(StudentRecord student) async {
    final result = await showFeatureForm(
      context,
      title: 'Reset Password ${student.fullName}',
      fields: const [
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
      await widget.repository.resetStudentPassword(
        student.id,
        result['Password Baru']!,
      );
      if (mounted) showAppMessage(context, 'Password tersimpan ke database.');
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _delete(StudentRecord student) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus siswa?',
      message: '${student.fullName} (${student.nis})',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.deleteStudent(student.id);
      if (!mounted) return;
      showAppMessage(context, 'Siswa dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty || _bulkDeleting || !_canMutate) return;
    final count = _selected.length;
    final confirmed = await confirmAction(
      context,
      title: 'Hapus $count siswa?',
      message:
          'Data siswa terpilih dan akun loginnya akan dihapus dari Supabase.',
      confirmLabel: 'Hapus $count Siswa',
    );
    if (!confirmed || !mounted) return;
    setState(() => _bulkDeleting = true);
    try {
      final deleted = await widget.repository.deleteStudents(
        _selected.toList(),
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted siswa dan akun terkait dihapus.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _bulkDeleting = false);
    }
  }

  Future<void> _copyImportTemplate() async {
    final senior = AppData.schoolLevel == 'SMK/SMA/SMU/MA';
    final columns = [
      'NIS',
      'NISN',
      'Nama Lengkap',
      'L/P',
      'Tempat Lahir',
      'yyyy-mm-dd',
      'Hobi',
      'Telepon',
      'Alamat',
      'Nama Ibu',
      'Nama Ayah',
      'Telepon Orang Tua',
      'ID Kelas',
      if (senior) 'ID Program',
    ];
    await Clipboard.setData(ClipboardData(text: columns.join('\t')));
    if (mounted) showAppMessage(context, 'Template import disalin.');
  }

  Future<void> _importStudents() async {
    final senior = AppData.schoolLevel == 'SMK/SMA/SMU/MA';
    final result = await showFeatureForm(
      context,
      title: 'Import Siswa dari Data Tab-separated',
      submitLabel: 'Import ke Database',
      fields: [
        InputSpec(
          'Data Siswa',
          kind: InputKind.multiline,
          helperText:
              '${senior ? 14 : 13} kolom per baris. Password awal dibuat dari tanggal lahir ddmmyyyy.',
        ),
      ],
    );
    if (result == null || !mounted) return;
    final items = <Map<String, dynamic>>[];
    var invalid = 0;
    for (final line in result['Data Siswa']!.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final columns = line.split('\t').map((value) => value.trim()).toList();
      if (columns.length != (senior ? 14 : 13)) {
        invalid++;
        continue;
      }
      final bornDate = DateTime.tryParse(columns[5]);
      final classId = int.tryParse(columns[12]);
      final majorId = senior ? int.tryParse(columns[13]) : null;
      if (columns[0].isEmpty ||
          columns[2].isEmpty ||
          bornDate == null ||
          classId == null ||
          !AppData.classOptions.containsKey(classId)) {
        invalid++;
        continue;
      }
      final password =
          '${bornDate.day.toString().padLeft(2, '0')}'
          '${bornDate.month.toString().padLeft(2, '0')}'
          '${bornDate.year}';
      items.add({
        'nis': columns[0],
        'nisn': columns[1],
        'full_name': columns[2],
        'gender': columns[3].toUpperCase().startsWith('P') ? 'P' : 'L',
        'born_place': columns[4],
        'born_date': columns[5],
        'hobby': columns[6],
        'phone': columns[7],
        'address': columns[8],
        'mother_name': columns[9],
        'father_name': columns[10],
        'parent_phone': columns[11],
        'class_id': classId,
        'majors_id': majorId,
        'password': password,
      });
    }
    if (items.isEmpty) {
      showAppMessage(context, 'Tidak ada baris valid untuk diimport.');
      return;
    }
    try {
      final summary = await widget.repository.importStudents(items);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Hasil Import Database'),
          content: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              LabeledValue('Sukses', dbText(summary['success'], '0')),
              LabeledValue(
                'Gagal',
                '${dbNum(summary['failed']).round() + invalid}',
              ),
              LabeledValue('Duplikat', dbText(summary['duplicate'], '0')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  void _showDetail(StudentRecord student) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(student.fullName),
        content: SizedBox(
          width: MediaQuery.sizeOf(dialogContext).width < 780
              ? MediaQuery.sizeOf(dialogContext).width - 76
              : 700,
          child: SingleChildScrollView(
            child: Wrap(
              spacing: 12,
              children: [
                LabeledValue('NIS', student.nis),
                LabeledValue('NISN', student.nisn.ifEmpty('-')),
                LabeledValue('Jenis Kelamin', student.genderLabel),
                LabeledValue(
                  'Tempat/Tanggal Lahir',
                  '${student.bornPlace.ifEmpty('-')}, ${student.bornDate.ifEmpty('-')}',
                ),
                LabeledValue('Hobi', student.hobby.ifEmpty('-')),
                LabeledValue('Telepon', student.phone.ifEmpty('-')),
                LabeledValue('Alamat', student.address.ifEmpty('-')),
                LabeledValue('Nama Ibu', student.motherName.ifEmpty('-')),
                LabeledValue('Nama Ayah', student.fatherName.ifEmpty('-')),
                LabeledValue(
                  'Telepon Orang Tua',
                  student.parentPhone.ifEmpty('-'),
                ),
                LabeledValue('Kelas', student.className),
                LabeledValue('Status', student.statusLabel),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _students
        .where(
          (student) => '${student.nis} ${student.fullName}'
              .toLowerCase()
              .contains(_query.toLowerCase()),
        )
        .toList();
    const pageSize = 15;
    if (_page * pageSize >= filtered.length && _page > 0) _page = 0;
    final visible = filtered.skip(_page * pageSize).take(pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Data Siswa',
          subtitle:
              'Data dan akun login siswa dibaca serta disimpan ke Supabase.',
          actions: [
            if (_canMutate)
              BulkDeleteButton(
                count: _selected.length,
                onPressed: _bulkDeleting ? null : _deleteSelected,
              ),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
            if (_canMutate) ...[
              OutlinedButton.icon(
                onPressed: _copyImportTemplate,
                icon: const Icon(Icons.copy_all_outlined),
                label: const Text('Template'),
              ),
              OutlinedButton.icon(
                onPressed: _importStudents,
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Import'),
              ),
              FilledButton.icon(
                onPressed: () => _openStudentForm(),
                icon: const Icon(Icons.person_add_alt_rounded),
                label: const Text('Tambah Siswa'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hint: AppFitText('Cari NIS/nama siswa'),
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (value) => setState(() {
                  _query = value;
                  _page = 0;
                }),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(36),
                  child: CircularProgressIndicator(),
                )
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (visible.isEmpty)
                const EmptyState(message: 'Belum ada siswa di database.')
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      DataColumn(
                        label: Checkbox(
                          tristate: true,
                          value:
                              visible.every(
                                (student) => _selected.contains(student.id),
                              )
                              ? true
                              : visible.any(
                                  (student) => _selected.contains(student.id),
                                )
                              ? null
                              : false,
                          onChanged: _canMutate
                              ? (checked) => setState(() {
                                  final ids = visible.map(
                                    (student) => student.id,
                                  );
                                  if (checked == true) {
                                    _selected.addAll(ids);
                                  } else {
                                    _selected.removeAll(ids);
                                  }
                                })
                              : null,
                        ),
                      ),
                      const DataColumn(label: Text('NIS')),
                      const DataColumn(label: Text('Nama')),
                      const DataColumn(label: Text('Kelas')),
                      const DataColumn(label: Text('Nama Ibu')),
                      const DataColumn(label: Text('Status')),
                      const DataColumn(label: Text('Aksi')),
                    ],
                    rows: visible
                        .map(
                          (student) => DataRow(
                            selected: _selected.contains(student.id),
                            cells: [
                              DataCell(
                                Checkbox(
                                  value: _selected.contains(student.id),
                                  onChanged: _canMutate
                                      ? (checked) => setState(() {
                                          checked == true
                                              ? _selected.add(student.id)
                                              : _selected.remove(student.id);
                                        })
                                      : null,
                                ),
                              ),
                              DataCell(Text(student.nis)),
                              DataCell(Text(student.fullName)),
                              DataCell(Text(student.className)),
                              DataCell(Text(student.motherName.ifEmpty('-'))),
                              DataCell(StatusBadge(student.statusLabel)),
                              DataCell(
                                PopupMenuButton<String>(
                                  onSelected: (action) {
                                    switch (action) {
                                      case 'detail':
                                        _showDetail(student);
                                      case 'reset':
                                        _resetPassword(student);
                                      case 'edit':
                                        _openStudentForm(student);
                                      case 'delete':
                                        _delete(student);
                                    }
                                  },
                                  itemBuilder: (_) => [
                                    const PopupMenuItem(
                                      value: 'detail',
                                      child: Text('Detail'),
                                    ),
                                    const PopupMenuItem(
                                      value: 'reset',
                                      child: Text('Reset Password'),
                                    ),
                                    if (_canMutate)
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit'),
                                      ),
                                    if (_canMutate)
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Hapus'),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      _selected.isEmpty
                          ? '${filtered.length} data dari database'
                          : '${_selected.length} dipilih • ${filtered.length} data',
                    ),
                  ),
                  IconButton(
                    onPressed: _page > 0 ? () => setState(() => _page--) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('${_page + 1}'),
                  IconButton(
                    onPressed: (_page + 1) * pageSize < filtered.length
                        ? () => setState(() => _page++)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class DatabaseStudentPaymentPage extends StatefulWidget {
  const DatabaseStudentPaymentPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseStudentPaymentPage> createState() =>
      _DatabaseStudentPaymentPageState();
}

class _DatabaseStudentPaymentPageState
    extends State<DatabaseStudentPaymentPage> {
  List<StudentRecord> _students = const [];
  StudentRecord? _selected;
  StudentBillingData? _billing;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  Future<void> _loadStudents() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final students = await widget.repository.fetchStudents();
      if (!mounted) return;
      setState(() {
        _students = students;
        _selected = students.firstOrNull;
      });
      if (_selected != null) await _loadBilling();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadBilling() async {
    final student = _selected;
    if (student == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final billing = await widget.repository.fetchStudentBilling(student.id);
      if (mounted) setState(() => _billing = billing);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Pembayaran Siswa',
          subtitle: 'Tagihan diambil langsung dari tabel bulan dan bebas.',
          actions: [
            OutlinedButton.icon(
              onPressed: _loadStudents,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: 'Pilih Siswa',
          child: DropdownButtonFormField<StudentRecord>(
            initialValue: _selected,
            isExpanded: true,
            items: _students
                .map(
                  (student) => DropdownMenuItem(
                    value: student,
                    child: AppFitText('${student.nis} - ${student.fullName}'),
                  ),
                )
                .toList(),
            onChanged: (student) {
              setState(() => _selected = student);
              _loadBilling();
            },
          ),
        ),
        const SizedBox(height: 18),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (_error != null)
          ErrorState(message: _error!, onRetry: _loadStudents)
        else if (_billing == null)
          const EmptyState(message: 'Belum ada siswa di database.')
        else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              MetricCard(
                label: 'Sisa Rutin Bulanan',
                value: _rupiah(_billing!.remainingMonthly),
                icon: Icons.calendar_month_outlined,
              ),
              MetricCard(
                label: 'Sisa Sekali Bayar',
                value: _rupiah(_billing!.remainingFree),
                icon: Icons.payments_outlined,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SectionCard(
            title: 'Wajib • Rutin Bulanan',
            child: _billing!.monthly.isEmpty
                ? const EmptyState(message: 'Belum ada tagihan bulanan.')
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
                      rows: _billing!.monthly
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
            child: _billing!.free.isEmpty
                ? const EmptyState(message: 'Belum ada tagihan bebas.')
                : Column(
                    children: _billing!.free
                        .map(
                          (bill) => ResponsiveListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(bill.name),
                            subtitle: Text(
                              'Total ${_rupiah(bill.amount)} • Dibayar ${_rupiah(bill.paid)}',
                            ),
                            trailing: StatusBadge(bill.statusLabel),
                          ),
                        )
                        .toList(),
                  ),
          ),
        ],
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

extension on String {
  String ifEmpty(String fallback) => isEmpty ? fallback : this;
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
