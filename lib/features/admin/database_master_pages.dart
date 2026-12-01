import 'package:flutter/material.dart';

import '../../core/app_data.dart';
import '../../core/app_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/ui.dart';

String dbText(dynamic value, [String fallback = '-']) {
  final text = value?.toString() ?? '';
  return text.trim().isEmpty ? fallback : text;
}

bool dbBool(dynamic value) =>
    value == true || value == 1 || value?.toString().toLowerCase() == 'true';

num dbNum(dynamic value) => num.tryParse(value?.toString() ?? '') ?? 0;

String dbRupiah(dynamic value) {
  final digits = dbNum(value).round().toString();
  final buffer = StringBuffer('Rp');
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write('.');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

String todayIso() {
  final now = DateTime.now();
  return '${now.year.toString().padLeft(4, '0')}-'
      '${now.month.toString().padLeft(2, '0')}-'
      '${now.day.toString().padLeft(2, '0')}';
}

class DatabaseColumnSpec {
  const DatabaseColumnSpec(this.label, this.key, {this.format});

  final String label;
  final String key;
  final String Function(dynamic value)? format;
}

class DatabaseFieldSpec {
  const DatabaseFieldSpec(
    this.label,
    this.key, {
    this.kind = InputKind.text,
    this.options = const [],
    this.required = true,
    this.defaultValue,
    this.toPayload,
  });

  final String label;
  final String key;
  final InputKind kind;
  final List<String> options;
  final bool required;
  final String? defaultValue;
  final dynamic Function(String value)? toPayload;
}

class DatabaseCrudSpec {
  const DatabaseCrudSpec({
    required this.title,
    required this.subtitle,
    required this.resource,
    required this.idKey,
    required this.saveAction,
    required this.deleteAction,
    required this.columns,
    required this.fields,
    this.searchHint = 'Cari data',
    this.batchAction,
    this.batchFields = const [],
    this.batchParser,
    this.activateAction,
    this.activeKey,
  });

  final String title;
  final String subtitle;
  final String resource;
  final String idKey;
  final String saveAction;
  final String deleteAction;
  final List<DatabaseColumnSpec> columns;
  final List<DatabaseFieldSpec> fields;
  final String searchHint;
  final String? batchAction;
  final List<InputSpec> batchFields;
  final List<Map<String, dynamic>> Function(Map<String, String> result)?
  batchParser;
  final String? activateAction;
  final String? activeKey;
}

final periodDatabaseSpec = DatabaseCrudSpec(
  title: 'Tahun Pelajaran',
  subtitle:
      'Data periode dibaca dan disimpan langsung ke tabel period Supabase.',
  resource: 'periods',
  idKey: 'period_id',
  saveAction: 'save_period',
  deleteAction: 'delete_period',
  searchHint: 'Cari tahun/periode',
  columns: [
    const DatabaseColumnSpec('Tahun Mulai', 'period_start'),
    const DatabaseColumnSpec('Tahun Selesai', 'period_end'),
    DatabaseColumnSpec(
      'Status',
      'period_status',
      format: (value) => dbBool(value) ? 'Aktif' : 'Nonaktif',
    ),
  ],
  fields: [
    const DatabaseFieldSpec(
      'Tahun Mulai',
      'period_start',
      kind: InputKind.number,
    ),
    const DatabaseFieldSpec(
      'Tahun Selesai',
      'period_end',
      kind: InputKind.number,
    ),
    DatabaseFieldSpec(
      'Status',
      'period_status',
      kind: InputKind.select,
      options: const ['Aktif', 'Nonaktif'],
      defaultValue: 'Nonaktif',
      toPayload: (value) => value == 'Aktif',
    ),
  ],
  activateAction: 'activate_period',
  activeKey: 'period_status',
);

final classDatabaseSpec = DatabaseCrudSpec(
  title: 'Kelas',
  subtitle: 'Kelola kelas pada tabel class Supabase.',
  resource: 'classes',
  idKey: 'class_id',
  saveAction: 'save_class',
  deleteAction: 'delete_class',
  searchHint: 'Cari nama kelas',
  columns: [const DatabaseColumnSpec('Nama Kelas', 'class_name')],
  fields: [const DatabaseFieldSpec('Nama Kelas', 'class_name')],
  batchAction: 'batch_classes',
  batchFields: const [
    InputSpec(
      'Daftar Nama Kelas',
      kind: InputKind.multiline,
      helperText: 'Satu kelas per baris',
    ),
  ],
  batchParser: (result) => result['Daftar Nama Kelas']!
      .split(RegExp(r'\r?\n'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .map((line) => {'class_name': line})
      .toList(),
);

final majorDatabaseSpec = DatabaseCrudSpec(
  title: 'Program Keahlian',
  subtitle: 'Kelola program keahlian pada tabel majors Supabase.',
  resource: 'majors',
  idKey: 'majors_id',
  saveAction: 'save_major',
  deleteAction: 'delete_major',
  searchHint: 'Cari nama program',
  columns: const [
    DatabaseColumnSpec('Nama Program', 'majors_name'),
    DatabaseColumnSpec('Singkatan', 'majors_short_name'),
  ],
  fields: const [
    DatabaseFieldSpec('Nama Program', 'majors_name'),
    DatabaseFieldSpec('Singkatan', 'majors_short_name'),
  ],
  batchAction: 'batch_majors',
  batchFields: const [
    InputSpec(
      'Daftar Program',
      kind: InputKind.multiline,
      helperText: 'Format: nama | singkatan',
    ),
  ],
  batchParser: (result) => result['Daftar Program']!
      .split(RegExp(r'\r?\n'))
      .map((line) => line.split('|').map((part) => part.trim()).toList())
      .where((parts) => parts.isNotEmpty && parts.first.isNotEmpty)
      .map(
        (parts) => {
          'majors_name': parts.first,
          'majors_short_name': parts.length > 1 ? parts[1] : '',
        },
      )
      .toList(),
);

final positionDatabaseSpec = DatabaseCrudSpec(
  title: 'POS Keuangan',
  subtitle: 'Kelola kelompok penerimaan pada tabel pos Supabase.',
  resource: 'positions',
  idKey: 'pos_id',
  saveAction: 'save_position',
  deleteAction: 'delete_position',
  searchHint: 'Cari nama POS',
  columns: const [
    DatabaseColumnSpec('Nama POS', 'pos_name'),
    DatabaseColumnSpec('Deskripsi', 'pos_description'),
  ],
  fields: const [
    DatabaseFieldSpec('Nama POS', 'pos_name'),
    DatabaseFieldSpec(
      'Deskripsi',
      'pos_description',
      kind: InputKind.multiline,
    ),
  ],
  batchAction: 'batch_positions',
  batchFields: const [
    InputSpec(
      'Daftar POS',
      kind: InputKind.multiline,
      helperText: 'Format: nama | deskripsi',
    ),
  ],
  batchParser: (result) => result['Daftar POS']!
      .split(RegExp(r'\r?\n'))
      .map((line) => line.split('|').map((part) => part.trim()).toList())
      .where((parts) => parts.isNotEmpty && parts.first.isNotEmpty)
      .map(
        (parts) => {
          'pos_name': parts.first,
          'pos_description': parts.length > 1 ? parts[1] : '',
        },
      )
      .toList(),
);

DatabaseCrudSpec journalDatabaseSpec({required bool expense}) {
  final prefix = expense ? 'kredit' : 'debit';
  final title = expense ? 'Pengeluaran' : 'Pemasukan';
  return DatabaseCrudSpec(
    title: title,
    subtitle: 'Data $title tersimpan permanen dan tercatat atas admin aktif.',
    resource: expense ? 'expenses' : 'income',
    idKey: '${prefix}_id',
    saveAction: expense ? 'save_expense' : 'save_income',
    deleteAction: expense ? 'delete_expense' : 'delete_income',
    searchHint: 'Cari deskripsi $title',
    columns: [
      DatabaseColumnSpec('Tanggal', '${prefix}_date'),
      DatabaseColumnSpec('Deskripsi', '${prefix}_desc'),
      DatabaseColumnSpec('Nominal', '${prefix}_value', format: dbRupiah),
      const DatabaseColumnSpec('Admin', 'author'),
    ],
    fields: [
      DatabaseFieldSpec(
        'Tanggal',
        'date',
        kind: InputKind.date,
        defaultValue: todayIso(),
      ),
      const DatabaseFieldSpec('Deskripsi', 'description'),
      const DatabaseFieldSpec('Nominal', 'amount', kind: InputKind.number),
    ],
    batchAction: expense ? 'batch_expenses' : 'batch_income',
    batchFields: [
      InputSpec('Tanggal', kind: InputKind.date, initialValue: todayIso()),
      const InputSpec(
        'Daftar Data',
        kind: InputKind.multiline,
        helperText: 'Format per baris: deskripsi | nominal',
      ),
    ],
    batchParser: (result) => result['Daftar Data']!
        .split(RegExp(r'\r?\n'))
        .map((line) => line.split('|').map((part) => part.trim()).toList())
        .where((parts) => parts.length >= 2 && parts.first.isNotEmpty)
        .map(
          (parts) => {
            'description': parts.first,
            'amount': num.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')),
          },
        )
        .where((item) => item['amount'] != null)
        .toList(),
  );
}

class DatabaseCrudPage extends StatefulWidget {
  const DatabaseCrudPage({
    super.key,
    required this.repository,
    required this.spec,
  });

  final SppsRepository repository;
  final DatabaseCrudSpec spec;

  @override
  State<DatabaseCrudPage> createState() => _DatabaseCrudPageState();
}

class _DatabaseCrudPageState extends State<DatabaseCrudPage> {
  List<Map<String, dynamic>> _items = const [];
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
      final data = await widget.repository.fetchAdminResource(
        widget.spec.resource,
      );
      final raw = data['items'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      final mapped = raw
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      setState(() {
        _items = mapped;
        _selected.clear();
        _page = 0;
      });
      switch (widget.spec.resource) {
        case 'classes':
          AppData.classOptions = {
            for (final item in mapped)
              int.parse(item['class_id'].toString()): dbText(
                item['class_name'],
                '',
              ),
          };
          AppData.classes = AppData.classOptions.values.toList();
        case 'periods':
          AppData.periodOptions = {
            for (final item in mapped)
              int.parse(item['period_id'].toString()):
                  '${item['period_start']}/${item['period_end']}',
          };
          AppData.periods = mapped
              .map(
                (item) => [
                  item['period_start'].toString(),
                  item['period_end'].toString(),
                  dbBool(item['period_status']) ? 'Aktif' : 'Nonaktif',
                ],
              )
              .toList();
          final active = mapped.where((item) => dbBool(item['period_status']));
          AppData.activePeriod = active.isEmpty
              ? ''
              : '${active.first['period_start']}/${active.first['period_end']}';
          AppData.activePeriodId = active.isEmpty
              ? null
              : int.parse(active.first['period_id'].toString());
        case 'positions':
          AppData.positions = mapped
              .map(
                (item) => [
                  dbText(item['pos_name'], ''),
                  dbText(item['pos_description'], ''),
                ],
              )
              .toList();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Data database gagal dimuat: $error');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> get _filtered => _items.where((item) {
    if (_query.isEmpty) return true;
    return item.values.join(' ').toLowerCase().contains(_query.toLowerCase());
  }).toList();

  String _initialValue(DatabaseFieldSpec field, Map<String, dynamic>? item) {
    if (item == null) return field.defaultValue ?? '';
    if (field.key == 'period_status') {
      return dbBool(item[field.key]) ? 'Aktif' : 'Nonaktif';
    }
    if (field.key == 'date') {
      final source = widget.spec.resource == 'expenses'
          ? item['kredit_date']
          : item['debit_date'];
      return source?.toString() ?? field.defaultValue ?? '';
    }
    if (field.key == 'description') {
      return (widget.spec.resource == 'expenses'
                  ? item['kredit_desc']
                  : item['debit_desc'])
              ?.toString() ??
          '';
    }
    if (field.key == 'amount') {
      return (widget.spec.resource == 'expenses'
                  ? item['kredit_value']
                  : item['debit_value'])
              ?.toString() ??
          '';
    }
    return item[field.key]?.toString() ?? field.defaultValue ?? '';
  }

  Future<void> _save([Map<String, dynamic>? item]) async {
    final fields = widget.spec.fields
        .map(
          (field) => InputSpec(
            field.label,
            kind: field.kind,
            options: field.options,
            required: field.required,
            initialValue: _initialValue(field, item),
          ),
        )
        .toList();
    final result = await showFeatureForm(
      context,
      title: '${item == null ? 'Tambah' : 'Edit'} ${widget.spec.title}',
      fields: fields,
    );
    if (result == null || !mounted) return;
    final payload = <String, dynamic>{
      if (item != null) widget.spec.idKey: item[widget.spec.idKey],
    };
    for (final field in widget.spec.fields) {
      final value = result[field.label] ?? '';
      payload[field.key] = field.toPayload?.call(value) ?? value;
    }
    try {
      await widget.repository.mutateAdmin(
        widget.spec.saveAction,
        payload: payload,
      );
      if (!mounted) return;
      showAppMessage(context, 'Data tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _batch() async {
    final result = await showFeatureForm(
      context,
      title: 'Tambah ${widget.spec.title} Batch',
      fields: widget.spec.batchFields,
    );
    if (result == null || !mounted) return;
    final items = widget.spec.batchParser?.call(result) ?? const [];
    if (items.isEmpty) {
      showAppMessage(context, 'Tidak ada baris valid untuk disimpan.');
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        widget.spec.batchAction!,
        payload: {
          'items': items,
          if (result.containsKey('Tanggal')) 'date': result['Tanggal'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, '${items.length} baris diproses database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus ${widget.spec.title}?',
      message: 'Data akan dihapus permanen jika belum dipakai modul lain.',
      confirmLabel: 'Hapus',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        widget.spec.deleteAction,
        payload: {widget.spec.idKey: item[widget.spec.idKey]},
      );
      if (!mounted) return;
      showAppMessage(context, 'Data dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  int _idOf(Map<String, dynamic> item) =>
      int.parse(item[widget.spec.idKey].toString());

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty || _bulkDeleting) return;
    final count = _selected.length;
    final confirmed = await confirmAction(
      context,
      title: 'Hapus $count ${widget.spec.title}?',
      message:
          'Semua data terpilih akan dihapus sekaligus jika belum dipakai modul lain.',
      confirmLabel: 'Hapus $count Data',
    );
    if (!confirmed || !mounted) return;
    setState(() => _bulkDeleting = true);
    try {
      final deleted = await widget.repository.bulkDeleteAdmin(
        widget.spec.resource,
        _selected.toList(),
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted data dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _bulkDeleting = false);
    }
  }

  Future<void> _activate(Map<String, dynamic> item) async {
    try {
      await widget.repository.mutateAdmin(
        widget.spec.activateAction!,
        payload: {widget.spec.idKey: item[widget.spec.idKey]},
      );
      if (!mounted) return;
      showAppMessage(context, 'Periode aktif diperbarui di database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    const pageSize = 10;
    if (_page * pageSize >= filtered.length && _page > 0) _page = 0;
    final pageItems = filtered.skip(_page * pageSize).take(pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: widget.spec.title,
          subtitle: widget.spec.subtitle,
          actions: [
            BulkDeleteButton(
              count: _selected.length,
              onPressed: _bulkDeleting ? null : _deleteSelected,
            ),
            OutlinedButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
            if (widget.spec.batchAction != null)
              OutlinedButton.icon(
                onPressed: _batch,
                icon: const Icon(Icons.playlist_add),
                label: const Text('Tambah Batch'),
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
                decoration: InputDecoration(
                  hint: AppFitText(widget.spec.searchHint),
                  prefixIcon: const Icon(Icons.search),
                ),
                onChanged: (value) => setState(() {
                  _query = value;
                  _page = 0;
                }),
              ),
              const SizedBox(height: 16),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: CircularProgressIndicator(),
                )
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (pageItems.isEmpty)
                const EmptyState(message: 'Belum ada data di database.')
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      DataColumn(
                        label: Checkbox(
                          tristate: true,
                          value:
                              pageItems.every(
                                (item) => _selected.contains(_idOf(item)),
                              )
                              ? true
                              : pageItems.any(
                                  (item) => _selected.contains(_idOf(item)),
                                )
                              ? null
                              : false,
                          onChanged: (checked) => setState(() {
                            final pageIds = pageItems.map(_idOf);
                            if (checked == true) {
                              _selected.addAll(pageIds);
                            } else {
                              _selected.removeAll(pageIds);
                            }
                          }),
                        ),
                      ),
                      const DataColumn(label: Text('No.')),
                      ...widget.spec.columns.map(
                        (column) => DataColumn(label: Text(column.label)),
                      ),
                      const DataColumn(label: Text('Aksi')),
                    ],
                    rows: pageItems.asMap().entries.map((entry) {
                      final item = entry.value;
                      final id = _idOf(item);
                      return DataRow(
                        selected: _selected.contains(id),
                        cells: [
                          DataCell(
                            Checkbox(
                              value: _selected.contains(id),
                              onChanged: (checked) => setState(() {
                                checked == true
                                    ? _selected.add(id)
                                    : _selected.remove(id);
                              }),
                            ),
                          ),
                          DataCell(
                            Text('${(_page * pageSize) + entry.key + 1}'),
                          ),
                          ...widget.spec.columns.map((column) {
                            final value =
                                column.format?.call(item[column.key]) ??
                                dbText(item[column.key]);
                            return DataCell(
                              value == 'Aktif' || value == 'Nonaktif'
                                  ? StatusBadge(value)
                                  : Text(value),
                            );
                          }),
                          DataCell(
                            Wrap(
                              children: [
                                if (widget.spec.activateAction != null &&
                                    !dbBool(item[widget.spec.activeKey]))
                                  IconButton(
                                    tooltip: 'Aktifkan',
                                    onPressed: () => _activate(item),
                                    icon: const Icon(Icons.toggle_on_outlined),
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
                      );
                    }).toList(),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    _selected.isEmpty
                        ? '${filtered.length} data'
                        : '${_selected.length} dipilih • ${filtered.length} data',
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

class DatabaseMonthsPage extends StatefulWidget {
  const DatabaseMonthsPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseMonthsPage> createState() => _DatabaseMonthsPageState();
}

class _DatabaseMonthsPageState extends State<DatabaseMonthsPage> {
  List<Map<String, dynamic>> _items = const [];
  String? _error;
  bool _loading = true;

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
      final data = await widget.repository.fetchAdminResource('months');
      final raw = data['items'] as List<dynamic>? ?? const [];
      if (mounted) {
        final mapped = raw
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();
        setState(() => _items = mapped);
        AppData.months = mapped
            .map((item) => dbText(item['month_name'], ''))
            .toList();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final result = await showFeatureForm(
      context,
      title: 'Edit Nama Bulan',
      fields: [
        InputSpec('Nama Bulan', initialValue: item['month_name']?.toString()),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'update_month',
        payload: {
          'month_id': item['month_id'],
          'month_name': result['Nama Bulan'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Nama bulan tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Bulan',
        subtitle: 'Urutan 12 bulan dibaca langsung dari tabel month.',
        actions: [
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      SectionCard(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : _items.isEmpty
            ? const EmptyState(message: 'Master bulan belum tersedia.')
            : Column(
                children: _items
                    .map(
                      (item) => ListTile(
                        leading: CircleAvatar(
                          child: Text(item['month_id'].toString()),
                        ),
                        title: Text(dbText(item['month_name'])),
                        trailing: IconButton(
                          onPressed: () => _edit(item),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                      ),
                    )
                    .toList(),
              ),
      ),
    ],
  );
}

class DatabaseSchoolSettingsPage extends StatefulWidget {
  const DatabaseSchoolSettingsPage({
    super.key,
    required this.repository,
    required this.role,
  });

  final SppsRepository repository;
  final AppRole role;

  @override
  State<DatabaseSchoolSettingsPage> createState() =>
      _DatabaseSchoolSettingsPageState();
}

class _DatabaseSchoolSettingsPageState
    extends State<DatabaseSchoolSettingsPage> {
  Map<String, dynamic> _settings = const {};
  String? _error;
  bool _loading = true;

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
      final data = await widget.repository.fetchAdminResource('settings');
      if (mounted) {
        final settings = Map<String, dynamic>.from(
          data['settings'] as Map? ?? const {},
        );
        setState(() => _settings = settings);
        AppData.schoolName = dbText(
          settings['setting_school'],
          AppData.schoolName,
        );
        AppData.schoolLevel = switch (settings['setting_level']) {
          'senior' => 'SMK/SMA/SMU/MA',
          'primary' => 'SD/MI',
          _ => 'SMP/MTS',
        };
        AppData.schoolAddress = dbText(settings['setting_address'], '');
        AppData.schoolDistrict = dbText(settings['setting_district'], '');
        AppData.schoolCity = dbText(settings['setting_city'], '');
        AppData.schoolPhone = dbText(settings['setting_phone'], '');
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final result = await showFeatureForm(
      context,
      title: 'Edit Pengaturan Sekolah',
      fields: [
        InputSpec(
          'Level Sekolah',
          kind: InputKind.select,
          options: const ['SD/MI', 'SMP/MTS', 'SMK/SMA/SMU/MA'],
          initialValue: switch (_settings['setting_level']) {
            'senior' => 'SMK/SMA/SMU/MA',
            'primary' => 'SD/MI',
            _ => 'SMP/MTS',
          },
        ),
        InputSpec(
          'Nama Sekolah',
          initialValue: dbText(_settings['setting_school'], ''),
        ),
        InputSpec(
          'Alamat',
          kind: InputKind.multiline,
          initialValue: dbText(_settings['setting_address'], ''),
        ),
        InputSpec(
          'Kecamatan',
          initialValue: dbText(_settings['setting_district'], ''),
        ),
        InputSpec(
          'Kota/Kabupaten',
          initialValue: dbText(_settings['setting_city'], ''),
        ),
        InputSpec(
          'Nomor Telepon',
          initialValue: dbText(_settings['setting_phone'], ''),
        ),
        InputSpec(
          'Path Logo',
          required: false,
          initialValue: dbText(_settings['setting_logo'], ''),
        ),
        InputSpec(
          'SMS Username',
          required: false,
          initialValue: dbText(_settings['setting_user_sms'], ''),
        ),
        InputSpec(
          'SMS Password',
          kind: InputKind.password,
          required: false,
          initialValue: dbText(_settings['setting_pass_sms'], ''),
        ),
        InputSpec(
          'SMS Aktif',
          kind: InputKind.select,
          options: const ['Ya', 'Tidak'],
          initialValue: _settings['setting_sms'] == 'Y' ? 'Ya' : 'Tidak',
        ),
      ],
    );
    if (result == null || !mounted) return;
    final level = switch (result['Level Sekolah']) {
      'SMK/SMA/SMU/MA' => 'senior',
      'SD/MI' => 'primary',
      _ => 'junior',
    };
    try {
      await widget.repository.mutateAdmin(
        'update_settings',
        payload: {
          'setting_level': level,
          'setting_school': result['Nama Sekolah'],
          'setting_address': result['Alamat'],
          'setting_district': result['Kecamatan'],
          'setting_city': result['Kota/Kabupaten'],
          'setting_phone': result['Nomor Telepon'],
          'setting_logo': result['Path Logo'],
          'setting_user_sms': result['SMS Username'],
          'setting_pass_sms': result['SMS Password'],
          'setting_sms': result['SMS Aktif'] == 'Ya' ? 'Y' : 'N',
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Pengaturan tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Pengaturan Sekolah',
        subtitle: 'Branding dan konfigurasi SMS berasal dari tabel setting.',
        actions: [
          OutlinedButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Refresh'),
          ),
          if (widget.role.isSuperuser)
            FilledButton.icon(
              onPressed: _loading ? null : _edit,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Edit Pengaturan'),
            ),
        ],
      ),
      const SizedBox(height: 18),
      SectionCard(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  LabeledValue(
                    'Nama Sekolah',
                    dbText(_settings['setting_school']),
                  ),
                  LabeledValue('Level', switch (_settings['setting_level']) {
                    'senior' => 'SMK/SMA/SMU/MA',
                    'primary' => 'SD/MI',
                    _ => 'SMP/MTS',
                  }),
                  LabeledValue('Alamat', dbText(_settings['setting_address'])),
                  LabeledValue(
                    'Kecamatan',
                    dbText(_settings['setting_district']),
                  ),
                  LabeledValue(
                    'Kota/Kabupaten',
                    dbText(_settings['setting_city']),
                  ),
                  LabeledValue('Telepon', dbText(_settings['setting_phone'])),
                  LabeledValue(
                    'SMS Gateway',
                    _settings['setting_sms'] == 'Y' ? 'Aktif' : 'Nonaktif',
                  ),
                  LabeledValue(
                    'SMS Username',
                    dbText(_settings['setting_user_sms']),
                  ),
                ],
              ),
      ),
    ],
  );
}
