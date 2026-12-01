import 'package:flutter/material.dart';

import '../../core/app_data.dart';
import '../../core/app_models.dart';
import '../../data/spps_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/ui.dart';
import 'database_master_pages.dart';

List<Map<String, dynamic>> _maps(dynamic value) =>
    (value as List<dynamic>? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

class DatabasePaymentTypesPage extends StatefulWidget {
  const DatabasePaymentTypesPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabasePaymentTypesPage> createState() =>
      _DatabasePaymentTypesPageState();
}

class _DatabasePaymentTypesPageState extends State<DatabasePaymentTypesPage> {
  List<Map<String, dynamic>> _items = const [];
  List<Map<String, dynamic>> _periods = const [];
  List<Map<String, dynamic>> _positions = const [];
  final _selected = <int>{};
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _bulkDeleting = false;
  int _page = 0;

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
      final result = await Future.wait([
        widget.repository.fetchAdminResource('payments'),
        widget.repository.fetchAdminResource('periods'),
        widget.repository.fetchAdminResource('positions'),
      ]);
      if (!mounted) return;
      setState(() {
        _items = _maps(result[0]['items']);
        _periods = _maps(result[1]['items']);
        _positions = _maps(result[2]['items']);
        _selected.clear();
        _page = 0;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, int> get _periodOptions => {
    for (final item in _periods)
      '${item['period_start']}/${item['period_end']}': int.parse(
        item['period_id'].toString(),
      ),
  };

  Map<String, int> get _positionOptions => {
    for (final item in _positions)
      dbText(item['pos_name']): int.parse(item['pos_id'].toString()),
  };

  Future<void> _save([Map<String, dynamic>? item]) async {
    if (_periods.isEmpty || _positions.isEmpty) {
      showAppMessage(context, 'Tambahkan periode dan POS terlebih dahulu.');
      return;
    }
    final periodLabel = item == null
        ? _periodOptions.keys.first
        : '${item['period_start']}/${item['period_end']}';
    final result = await showFeatureForm(
      context,
      title: '${item == null ? 'Tambah' : 'Edit'} Jenis Pembayaran',
      fields: [
        InputSpec(
          'POS',
          kind: InputKind.select,
          options: _positionOptions.keys.toList(),
          initialValue:
              item?['pos_name']?.toString() ?? _positionOptions.keys.first,
        ),
        InputSpec(
          'Tahun Ajaran',
          kind: InputKind.select,
          options: _periodOptions.keys.toList(),
          initialValue: periodLabel,
        ),
        InputSpec(
          'Frekuensi Pembayaran',
          kind: InputKind.select,
          options: const ['Rutin Bulanan', 'Sekali Bayar'],
          initialValue: item?['payment_type'] == 'BEBAS'
              ? 'Sekali Bayar'
              : 'Rutin Bulanan',
        ),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'save_payment',
        payload: {
          if (item != null) 'payment_id': item['payment_id'],
          'pos_id': _positionOptions[result['POS']],
          'period_id': _periodOptions[result['Tahun Ajaran']],
          'payment_type': result['Frekuensi Pembayaran'] == 'Sekali Bayar'
              ? 'BEBAS'
              : 'BULAN',
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Jenis pembayaran tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (!await confirmAction(
          context,
          title: 'Hapus jenis pembayaran?',
          message: dbText(item['payment_name']),
          confirmLabel: 'Hapus',
        ) ||
        !mounted) {
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        'delete_payment',
        payload: {'payment_id': item['payment_id']},
      );
      if (!mounted) return;
      showAppMessage(context, 'Jenis pembayaran dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  int _idOf(Map<String, dynamic> item) =>
      int.parse(item['payment_id'].toString());

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty || _bulkDeleting) return;
    final count = _selected.length;
    if (!await confirmAction(
          context,
          title: 'Hapus $count jenis pembayaran?',
          message:
              'Data terpilih akan dihapus sekaligus jika belum memiliki assignment tarif.',
          confirmLabel: 'Hapus $count Data',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _bulkDeleting = true);
    try {
      final deleted = await widget.repository.bulkDeleteAdmin(
        'payments',
        _selected.toList(),
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted jenis pembayaran dihapus.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _bulkDeleting = false);
    }
  }

  Future<void> _openTariff(Map<String, dynamic> item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DatabaseTariffSetupPage(
          repository: widget.repository,
          payment: item,
        ),
      ),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _items
        .where(
          (item) => item.values
              .join(' ')
              .toLowerCase()
              .contains(_query.toLowerCase()),
        )
        .toList();
    const pageSize = 12;
    if (_page * pageSize >= filtered.length && _page > 0) _page = 0;
    final visible = filtered.skip(_page * pageSize).take(pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Jenis Pembayaran',
          subtitle:
              'Buat pembayaran wajib seperti SPP atau baju, tentukan Rutin Bulanan/Sekali Bayar, lalu atur tarif siswa.',
          actions: [
            BulkDeleteButton(
              count: _selected.length,
              onPressed: _bulkDeleting ? null : _deleteSelected,
            ),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.add),
              label: const Text('Tambah'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hint: AppFitText('Cari POS/nama pembayaran'),
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() {
                  _query = value;
                  _page = 0;
                }),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const CircularProgressIndicator()
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (visible.isEmpty)
                const EmptyState(message: 'Belum ada jenis pembayaran.')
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
                                (item) => _selected.contains(_idOf(item)),
                              )
                              ? true
                              : visible.any(
                                  (item) => _selected.contains(_idOf(item)),
                                )
                              ? null
                              : false,
                          onChanged: (checked) => setState(() {
                            final ids = visible.map(_idOf);
                            if (checked == true) {
                              _selected.addAll(ids);
                            } else {
                              _selected.removeAll(ids);
                            }
                          }),
                        ),
                      ),
                      const DataColumn(label: Text('POS')),
                      const DataColumn(label: Text('Nama Pembayaran')),
                      const DataColumn(label: Text('Tahun Ajaran')),
                      const DataColumn(label: Text('Tipe')),
                      const DataColumn(label: Text('Aksi')),
                    ],
                    rows: visible
                        .map(
                          (item) => DataRow(
                            selected: _selected.contains(_idOf(item)),
                            cells: [
                              DataCell(
                                Checkbox(
                                  value: _selected.contains(_idOf(item)),
                                  onChanged: (checked) => setState(() {
                                    checked == true
                                        ? _selected.add(_idOf(item))
                                        : _selected.remove(_idOf(item));
                                  }),
                                ),
                              ),
                              DataCell(Text(dbText(item['pos_name']))),
                              DataCell(Text(dbText(item['payment_name']))),
                              DataCell(
                                Text(
                                  '${item['period_start']}/${item['period_end']}',
                                ),
                              ),
                              DataCell(
                                StatusBadge(
                                  item['payment_type'] == 'BEBAS'
                                      ? 'Sekali Bayar'
                                      : 'Rutin Bulanan',
                                ),
                              ),
                              DataCell(
                                Wrap(
                                  children: [
                                    FilledButton.tonalIcon(
                                      onPressed: () => _openTariff(item),
                                      icon: const Icon(Icons.tune),
                                      label: const Text('Atur Tarif'),
                                    ),
                                    IconButton(
                                      tooltip: 'Edit',
                                      onPressed: () => _save(item),
                                      icon: const Icon(Icons.edit_outlined),
                                    ),
                                    IconButton(
                                      tooltip: 'Hapus',
                                      onPressed: () => _delete(item),
                                      icon: const Icon(Icons.delete_outline),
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
                          ? '${filtered.length} data'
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

class DatabaseTariffSetupPage extends StatefulWidget {
  const DatabaseTariffSetupPage({
    super.key,
    required this.repository,
    required this.payment,
  });

  final SppsRepository repository;
  final Map<String, dynamic> payment;

  @override
  State<DatabaseTariffSetupPage> createState() =>
      _DatabaseTariffSetupPageState();
}

class _DatabaseTariffSetupPageState extends State<DatabaseTariffSetupPage> {
  List<Map<String, dynamic>> _assignments = const [];
  List<Map<String, dynamic>> _students = const [];
  final _selectedAssignments = <int>{};
  int? _classId;
  int? _studentId;
  String _mode = 'Berdasarkan Kelas';
  final _sameAmount = TextEditingController();
  final _freeAmount = TextEditingController();
  late final List<TextEditingController> _monthly = List.generate(
    12,
    (_) => TextEditingController(),
  );
  String? _error;
  bool _loading = true;
  bool _bulkDeleting = false;
  int _page = 0;

  bool get _isMonthly => widget.payment['payment_type'] == 'BULAN';
  int get _paymentId => int.parse(widget.payment['payment_id'].toString());

  @override
  void initState() {
    super.initState();
    _classId = AppData.classOptions.keys.firstOrNull;
    _load();
  }

  @override
  void dispose() {
    _sameAmount.dispose();
    _freeAmount.dispose();
    for (final controller in _monthly) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repository.fetchAdminResource('payments'),
        widget.repository.fetchAdminResource(
          'tariffs',
          filters: {'payment_id': _paymentId},
        ),
        widget.repository.fetchAdminResource(
          'students',
          filters: {if (_classId != null) 'class_id': _classId, 'active': true},
        ),
      ]);
      if (!mounted) return;
      final currentPayments = _maps(results[0]['items']);
      final paymentExists = currentPayments.any(
        (payment) =>
            int.tryParse(payment['payment_id']?.toString() ?? '') == _paymentId,
      );
      if (!paymentExists) {
        throw const ApiException(
          'Jenis pembayaran ini sudah tidak ada di Supabase. Kembali ke daftar, refresh, lalu buat jenis pembayaran baru.',
          404,
        );
      }
      setState(() {
        _assignments = _maps(results[1]['items']);
        _students = _maps(results[2]['items']);
        _selectedAssignments.clear();
        _page = 0;
        if (!_students.any(
          (student) =>
              student['student_id'].toString() == _studentId.toString(),
        )) {
          _studentId = _students.isEmpty
              ? null
              : int.parse(_students.first['student_id'].toString());
        }
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _copyAmount() {
    for (final controller in _monthly) {
      controller.text = _sameAmount.text;
    }
    setState(() {});
  }

  Future<void> _assign() async {
    final studentIds = _mode == 'Siswa Individual'
        ? <int>[?_studentId]
        : _students
              .map((student) => int.parse(student['student_id'].toString()))
              .toList();
    if (studentIds.isEmpty) {
      showAppMessage(context, 'Tidak ada siswa untuk diassign.');
      return;
    }
    final amounts = _monthly
        .map((controller) => num.tryParse(controller.text.trim()))
        .toList();
    if (_isMonthly && amounts.any((amount) => amount == null)) {
      showAppMessage(context, 'Nominal 12 bulan wajib diisi.');
      return;
    }
    final free = num.tryParse(_freeAmount.text.trim());
    if (!_isMonthly && (free == null || free <= 0)) {
      showAppMessage(context, 'Nominal total wajib lebih dari nol.');
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        'assign_tariff',
        payload: {
          'payment_id': _paymentId,
          'student_ids': studentIds,
          if (_isMonthly) 'amounts': amounts,
          if (!_isMonthly) 'amount': free,
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Tarif tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final fields = _isMonthly
        ? _maps(item['amounts'])
              .map(
                (amount) => InputSpec(
                  dbText(amount['month_name']),
                  kind: InputKind.number,
                  initialValue: amount['amount']?.toString(),
                ),
              )
              .toList()
        : [
            InputSpec(
              'Nominal Total',
              kind: InputKind.number,
              initialValue: item['total']?.toString(),
            ),
          ];
    final result = await showFeatureForm(
      context,
      title: 'Edit Tarif ${dbText(item['student_full_name'])}',
      fields: fields,
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'update_tariff',
        payload: {
          'payment_id': _paymentId,
          'student_id': item['student_id'],
          if (_isMonthly)
            'amounts': fields.map((field) => result[field.label]).toList(),
          if (!_isMonthly) 'amount': result['Nominal Total'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Tarif diperbarui di database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (!await confirmAction(
          context,
          title: 'Hapus assignment tarif?',
          message: dbText(item['student_full_name']),
          confirmLabel: 'Hapus',
        ) ||
        !mounted) {
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        'delete_tariff',
        payload: {'payment_id': _paymentId, 'student_id': item['student_id']},
      );
      if (!mounted) return;
      showAppMessage(context, 'Assignment dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  int _studentIdOf(Map<String, dynamic> item) =>
      int.parse(item['student_id'].toString());

  Future<void> _deleteSelectedAssignments() async {
    if (_selectedAssignments.isEmpty || _bulkDeleting) return;
    final count = _selectedAssignments.length;
    if (!await confirmAction(
          context,
          title: 'Hapus $count assignment tarif?',
          message:
              'Assignment yang sudah memiliki transaksi tidak dapat dihapus.',
          confirmLabel: 'Hapus $count Data',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _bulkDeleting = true);
    try {
      final items = _selectedAssignments
          .map(
            (studentId) => {'student_id': studentId, 'payment_id': _paymentId},
          )
          .toList();
      final deleted = await widget.repository.bulkDeleteAdmin(
        'tariffs',
        const [],
        items: items,
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted assignment tarif dihapus.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _bulkDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    const pageSize = 15;
    if (_page * pageSize >= _assignments.length && _page > 0) _page = 0;
    final visibleAssignments = _assignments
        .skip(_page * pageSize)
        .take(pageSize)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Atur Tarif ${_isMonthly ? 'Rutin Bulanan' : 'Sekali Bayar'}',
        ),
      ),
      body: AppPageBackground(
        maxWidth: 1200,
        onRefresh: _load,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PageHeader(
              title: dbText(widget.payment['payment_name']),
              subtitle:
                  'Pembayaran wajib ${_isMonthly ? 'rutin setiap bulan' : 'satu kali'}; frekuensi ditentukan sebelum assignment.',
              actions: [
                BulkDeleteButton(
                  count: _selectedAssignments.length,
                  onPressed: _bulkDeleting ? null : _deleteSelectedAssignments,
                ),
                OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Refresh'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (_error != null)
              ErrorState(message: _error!, onRetry: _load)
            else ...[
              SectionCard(
                title: 'Filter & Mode Assignment',
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    ResponsiveFieldBox(
                      maxWidth: 260,
                      child: DropdownButtonFormField<int>(
                        initialValue: _classId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Kelas'),
                        items: AppData.classOptions.entries
                            .map(
                              (entry) => DropdownMenuItem(
                                value: entry.key,
                                child: AppFitText(entry.value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) {
                          setState(() => _classId = value);
                          _load();
                        },
                      ),
                    ),
                    ResponsiveFieldBox(
                      maxWidth: 260,
                      child: DropdownButtonFormField<String>(
                        initialValue: _mode,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Mode Assignment',
                        ),
                        items: const ['Berdasarkan Kelas', 'Siswa Individual']
                            .map(
                              (value) => DropdownMenuItem(
                                value: value,
                                child: AppFitText(value),
                              ),
                            )
                            .toList(),
                        onChanged: (value) => setState(() => _mode = value!),
                      ),
                    ),
                    if (_mode == 'Siswa Individual')
                      ResponsiveFieldBox(
                        maxWidth: 320,
                        child: DropdownButtonFormField<int>(
                          initialValue: _studentId,
                          isExpanded: true,
                          decoration: const InputDecoration(labelText: 'Siswa'),
                          items: _students
                              .map(
                                (student) => DropdownMenuItem(
                                  value: int.parse(
                                    student['student_id'].toString(),
                                  ),
                                  child: AppFitText(
                                    '${student['student_nis']} - ${student['student_full_name']}',
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (value) =>
                              setState(() => _studentId = value),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: _isMonthly
                    ? 'Nominal Wajib 12 Bulan'
                    : 'Nominal Wajib Sekali Bayar',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_isMonthly) ...[
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ResponsiveFieldBox(
                            maxWidth: 220,
                            child: AppTextField(
                              label: 'Nominal Sama',
                              controller: _sameAmount,
                              keyboardType: TextInputType.number,
                            ),
                          ),
                          OutlinedButton(
                            onPressed: _copyAmount,
                            child: const Text('Isi ke Semua Bulan'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: List.generate(
                          12,
                          (index) => ResponsiveFieldBox(
                            maxWidth: 180,
                            child: AppTextField(
                              label: index < AppData.months.length
                                  ? AppData.months[index]
                                  : 'Bulan ${index + 1}',
                              controller: _monthly[index],
                              keyboardType: TextInputType.number,
                            ),
                          ),
                        ),
                      ),
                    ] else
                      ResponsiveFieldBox(
                        maxWidth: 300,
                        child: AppTextField(
                          label: 'Nominal Total',
                          controller: _freeAmount,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _assign,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Simpan Assignment'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SectionCard(
                title: 'Siswa yang Sudah Memiliki Tarif',
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : _assignments.isEmpty
                    ? const EmptyState(message: 'Belum ada assignment tarif.')
                    : Column(
                        children: [
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: DataTable(
                              columns: [
                                DataColumn(
                                  label: Checkbox(
                                    tristate: true,
                                    value:
                                        visibleAssignments.every(
                                          (item) => _selectedAssignments
                                              .contains(_studentIdOf(item)),
                                        )
                                        ? true
                                        : visibleAssignments.any(
                                            (item) => _selectedAssignments
                                                .contains(_studentIdOf(item)),
                                          )
                                        ? null
                                        : false,
                                    onChanged: (checked) => setState(() {
                                      final ids = visibleAssignments.map(
                                        _studentIdOf,
                                      );
                                      if (checked == true) {
                                        _selectedAssignments.addAll(ids);
                                      } else {
                                        _selectedAssignments.removeAll(ids);
                                      }
                                    }),
                                  ),
                                ),
                                const DataColumn(label: Text('NIS')),
                                const DataColumn(label: Text('Nama')),
                                const DataColumn(label: Text('Kelas')),
                                const DataColumn(label: Text('Total')),
                                const DataColumn(label: Text('Aksi')),
                              ],
                              rows: visibleAssignments.map((item) {
                                final studentId = _studentIdOf(item);
                                return DataRow(
                                  selected: _selectedAssignments.contains(
                                    studentId,
                                  ),
                                  cells: [
                                    DataCell(
                                      Checkbox(
                                        value: _selectedAssignments.contains(
                                          studentId,
                                        ),
                                        onChanged: (checked) => setState(() {
                                          checked == true
                                              ? _selectedAssignments.add(
                                                  studentId,
                                                )
                                              : _selectedAssignments.remove(
                                                  studentId,
                                                );
                                        }),
                                      ),
                                    ),
                                    DataCell(Text(dbText(item['student_nis']))),
                                    DataCell(
                                      Text(dbText(item['student_full_name'])),
                                    ),
                                    DataCell(Text(dbText(item['class_name']))),
                                    DataCell(Text(dbRupiah(item['total']))),
                                    DataCell(
                                      Wrap(
                                        children: [
                                          IconButton(
                                            onPressed: () => _edit(item),
                                            icon: const Icon(
                                              Icons.edit_outlined,
                                            ),
                                          ),
                                          IconButton(
                                            onPressed: () => _delete(item),
                                            icon: const Icon(
                                              Icons.delete_outline,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                );
                              }).toList(),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                _selectedAssignments.isEmpty
                                    ? '${_assignments.length} data'
                                    : '${_selectedAssignments.length} dipilih • ${_assignments.length} data',
                              ),
                              IconButton(
                                onPressed: _page > 0
                                    ? () => setState(() => _page--)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Text('${_page + 1}'),
                              IconButton(
                                onPressed:
                                    (_page + 1) * pageSize < _assignments.length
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
          ],
        ),
      ),
    );
  }
}

class DatabaseAdminStudentPaymentPage extends StatefulWidget {
  const DatabaseAdminStudentPaymentPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseAdminStudentPaymentPage> createState() =>
      _DatabaseAdminStudentPaymentPageState();
}

class _DatabaseAdminStudentPaymentPageState
    extends State<DatabaseAdminStudentPaymentPage> {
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
        _selected ??= students.firstOrNull;
      });
      await _loadBilling();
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

  Future<void> _toggleMonthly(MonthlyBillRecord bill) async {
    final confirmed = await confirmAction(
      context,
      title: bill.isPaid ? 'Batalkan pembayaran?' : 'Bayar tagihan?',
      message: '${bill.name} ${bill.month} sebesar ${dbRupiah(bill.amount)}.',
      confirmLabel: bill.isPaid ? 'Batalkan' : 'Bayar',
    );
    if (!confirmed || !mounted) return;
    try {
      final result = await widget.repository.mutateAdmin(
        bill.isPaid ? 'cancel_monthly' : 'pay_monthly',
        payload: {'bulan_id': bill.id, 'payment_date': todayIso()},
      );
      if (!mounted) return;
      final receipt = result['receipt_number']?.toString() ?? '';
      showAppMessage(
        context,
        bill.isPaid
            ? 'Pembayaran dibatalkan di database.'
            : 'Pembayaran tersimpan. Kwitansi: $receipt',
      );
      await _loadBilling();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _payFree(FreeBillRecord bill) async {
    final result = await showFeatureForm(
      context,
      title: 'Cicilan ${bill.name}',
      fields: [
        InputSpec('Tanggal', kind: InputKind.date, initialValue: todayIso()),
        const InputSpec('Nominal', kind: InputKind.number),
        const InputSpec(
          'Keterangan',
          kind: InputKind.multiline,
          required: false,
        ),
      ],
    );
    if (result == null || !mounted) return;
    try {
      final response = await widget.repository.mutateAdmin(
        'pay_free',
        payload: {
          'bebas_id': bill.id,
          'payment_date': result['Tanggal'],
          'amount': result['Nominal'],
          'description': result['Keterangan'],
        },
      );
      if (!mounted) return;
      showAppMessage(
        context,
        'Cicilan tersimpan. Kwitansi: ${response['receipt_number']}',
      );
      await _loadBilling();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _showInstallments(FreeBillRecord bill) async {
    final data = await widget.repository.fetchAdminResource(
      'installments',
      filters: {'bebas_id': bill.id},
    );
    if (!mounted) return;
    final items = _maps(data['items']);
    final selectedIds = ValueNotifier<Set<int>>(<int>{});
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Histori ${bill.name}'),
        content: SizedBox(
          width: 620,
          child: items.isEmpty
              ? const EmptyState(message: 'Belum ada cicilan.')
              : ListView(
                  shrinkWrap: true,
                  children: items
                      .map(
                        (item) => ListTile(
                          leading: ValueListenableBuilder<Set<int>>(
                            valueListenable: selectedIds,
                            builder: (context, selected, _) {
                              final id = int.parse(
                                item['bebas_pay_id'].toString(),
                              );
                              return Checkbox(
                                value: selected.contains(id),
                                onChanged: (checked) {
                                  final next = Set<int>.from(selected);
                                  checked == true
                                      ? next.add(id)
                                      : next.remove(id);
                                  selectedIds.value = next;
                                },
                              );
                            },
                          ),
                          title: Text(dbRupiah(item['bebas_pay_bill'])),
                          subtitle: Text(
                            '${dbText(item['bebas_pay_input_date'])} • ${dbText(item['bebas_pay_desc'], '')}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Hapus cicilan',
                            onPressed: () async {
                              try {
                                await widget.repository.mutateAdmin(
                                  'delete_free_payment',
                                  payload: {
                                    'bebas_pay_id': item['bebas_pay_id'],
                                  },
                                );
                                if (!dialogContext.mounted) return;
                                Navigator.of(dialogContext).pop();
                                await _loadBilling();
                                if (mounted) {
                                  showAppMessage(
                                    context,
                                    'Cicilan dihapus dari database.',
                                  );
                                }
                              } on ApiException catch (error) {
                                if (dialogContext.mounted) {
                                  showAppMessage(dialogContext, error.message);
                                }
                              }
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
        actions: [
          ValueListenableBuilder<Set<int>>(
            valueListenable: selectedIds,
            builder: (context, selected, _) => BulkDeleteButton(
              count: selected.length,
              onPressed: () async {
                final count = selected.length;
                if (!await confirmAction(
                      dialogContext,
                      title: 'Hapus $count cicilan?',
                      message:
                          'Total pembayaran tagihan akan dihitung ulang otomatis.',
                      confirmLabel: 'Hapus $count Data',
                    ) ||
                    !dialogContext.mounted) {
                  return;
                }
                try {
                  final deleted = await widget.repository.bulkDeleteAdmin(
                    'free_payments',
                    selected.toList(),
                  );
                  if (!dialogContext.mounted) return;
                  Navigator.of(dialogContext).pop();
                  await _loadBilling();
                  if (!mounted) return;
                  showAppMessage(
                    this.context,
                    '$deleted cicilan dihapus dan total diperbarui.',
                  );
                } on ApiException catch (error) {
                  if (dialogContext.mounted) {
                    showAppMessage(dialogContext, error.message);
                  }
                }
              },
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
    selectedIds.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Pembayaran Siswa',
        subtitle:
            'Bayar, batal, dan cicilan langsung mengubah tabel transaksi.',
        actions: [
          OutlinedButton.icon(
            onPressed: _loadStudents,
            icon: const Icon(Icons.refresh),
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
              value: dbRupiah(_billing!.remainingMonthly),
              icon: Icons.calendar_month_outlined,
            ),
            MetricCard(
              label: 'Sisa Sekali Bayar',
              value: dbRupiah(_billing!.remainingFree),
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
                    dataRowMinHeight: 64,
                    dataRowMaxHeight: 88,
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
                      DataColumn(label: Text('Aksi')),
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
                                  child: Text(dbRupiah(bill.amount)),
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
                                  child: FilledButton.tonal(
                                    onPressed: () => _toggleMonthly(bill),
                                    child: Text(
                                      bill.isPaid ? 'Batalkan' : 'Bayar',
                                    ),
                                  ),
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
                            'Total ${dbRupiah(bill.amount)} • Dibayar ${dbRupiah(bill.paid)} • Sisa ${dbRupiah(bill.remaining)}',
                          ),
                          trailing: Wrap(
                            children: [
                              IconButton(
                                tooltip: 'Histori cicilan',
                                onPressed: () => _showInstallments(bill),
                                icon: const Icon(Icons.history),
                              ),
                              FilledButton.tonal(
                                onPressed: bill.isPaid
                                    ? null
                                    : () => _payFree(bill),
                                child: const Text('Bayar'),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
        ),
      ],
    ],
  );
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
