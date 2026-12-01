import 'dart:convert';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_data.dart';
import '../../core/app_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/ui.dart';
import 'database_master_pages.dart';

List<Map<String, dynamic>> _mapList(dynamic value) =>
    (value as List<dynamic>? ?? const [])
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();

class DatabaseAdminDashboardPage extends StatefulWidget {
  const DatabaseAdminDashboardPage({
    super.key,
    required this.repository,
    required this.role,
    required this.onNavigate,
  });

  final SppsRepository repository;
  final AppRole role;
  final ValueChanged<AdminPageId> onNavigate;

  @override
  State<DatabaseAdminDashboardPage> createState() =>
      _DatabaseAdminDashboardPageState();
}

class _DatabaseAdminDashboardPageState
    extends State<DatabaseAdminDashboardPage> {
  Map<String, dynamic> _data = const {};
  final _selectedHolidays = <int>{};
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
      final results = await Future.wait<Object?>([
        widget.repository.fetchAdminResource('dashboard'),
        widget.repository.fetchAdminStudentCounts(),
      ]);
      final data = Map<String, dynamic>.from(results.first! as Map);
      final studentCounts = results.last as Map<String, dynamic>?;
      if (studentCounts != null) {
        data.addAll(studentCounts);
      }
      if (mounted) {
        setState(() {
          _data = data;
          _selectedHolidays.clear();
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addHoliday() async {
    final result = await showFeatureForm(
      context,
      title: 'Tambah Agenda/Libur',
      fields: [
        InputSpec('Tanggal', kind: InputKind.date, initialValue: todayIso()),
        const InputSpec('Informasi'),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'save_holiday',
        payload: {'date': result['Tanggal'], 'info': result['Informasi']},
      );
      if (!mounted) return;
      showAppMessage(context, 'Agenda tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _deleteHoliday(Map<String, dynamic> item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Hapus agenda?',
      message: dbText(item['info']),
      confirmLabel: 'Hapus',
    );
    if (!confirmed || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'delete_holiday',
        payload: {'id': item['id']},
      );
      if (!mounted) return;
      showAppMessage(context, 'Agenda dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  int _holidayId(Map<String, dynamic> item) => int.parse(item['id'].toString());

  Future<void> _deleteSelectedHolidays() async {
    if (_selectedHolidays.isEmpty || !widget.role.isSuperuser) return;
    final count = _selectedHolidays.length;
    if (!await confirmAction(
          context,
          title: 'Hapus $count agenda/libur?',
          message: 'Semua agenda yang dipilih akan dihapus dari database.',
          confirmLabel: 'Hapus $count Data',
        ) ||
        !mounted) {
      return;
    }
    try {
      final deleted = await widget.repository.bulkDeleteAdmin(
        'holidays',
        _selectedHolidays.toList(),
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted agenda/libur dihapus.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) return ErrorState(message: _error!, onRetry: _load);
    final income = dbNum(_data['income_today']);
    final expense = dbNum(_data['expense_today']);
    final information = _mapList(_data['information']);
    final holidays = _mapList(_data['holidays']);
    final transactions = _mapList(_data['recent_transactions']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Dashboard Admin',
          subtitle: 'Ringkasan dihitung langsung dari transaksi Supabase.',
          actions: [
            if (widget.role.isSuperuser)
              BulkDeleteButton(
                count: _selectedHolidays.length,
                onPressed: _deleteSelectedHolidays,
              ),
            OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Refresh'),
            ),
            if (widget.role.isSuperuser)
              OutlinedButton.icon(
                onPressed: () => widget.onNavigate(AdminPageId.holidayImport),
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Import Hari Libur'),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            MetricCard(
              label: 'Penerimaan Hari Ini',
              value: dbRupiah(income),
              icon: Icons.south_west,
            ),
            MetricCard(
              label: 'Pengeluaran Hari Ini',
              value: dbRupiah(expense),
              icon: Icons.north_east,
            ),
            MetricCard(
              label: 'Penerimaan Bersih',
              value: dbRupiah(income - expense),
              icon: Icons.account_balance,
            ),
            MetricCard(
              label: 'Jumlah Siswa',
              value: dbNum(_data['total_students']).round().toString(),
              icon: Icons.groups_rounded,
            ),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(
          builder: (context, constraints) {
            final stacked = constraints.maxWidth < 850;
            final infoCard = SectionCard(
              title: 'Informasi Published',
              child: information.isEmpty
                  ? const EmptyState(message: 'Belum ada informasi published.')
                  : Column(
                      children: information
                          .map(
                            (item) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const CircleAvatar(
                                child: Icon(Icons.campaign_outlined),
                              ),
                              title: Text(dbText(item['information_title'])),
                              subtitle: Text(
                                dbText(item['information_desc'], ''),
                              ),
                            ),
                          )
                          .toList(),
                    ),
            );
            final holidayCard = SectionCard(
              title: 'Kalender Agenda/Libur',
              trailing: widget.role.isSuperuser
                  ? IconButton(
                      onPressed: _addHoliday,
                      icon: const Icon(Icons.add),
                      tooltip: 'Tambah agenda',
                    )
                  : null,
              child: holidays.isEmpty
                  ? const EmptyState(message: 'Belum ada agenda/libur.')
                  : Column(
                      children: [
                        if (widget.role.isSuperuser)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            value: holidays.every(
                              (item) =>
                                  _selectedHolidays.contains(_holidayId(item)),
                            ),
                            title: const Text('Pilih semua agenda'),
                            onChanged: (checked) => setState(() {
                              final ids = holidays.map(_holidayId);
                              if (checked == true) {
                                _selectedHolidays.addAll(ids);
                              } else {
                                _selectedHolidays.removeAll(ids);
                              }
                            }),
                          ),
                        ...holidays.map(
                          (item) => ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: widget.role.isSuperuser
                                ? Checkbox(
                                    value: _selectedHolidays.contains(
                                      _holidayId(item),
                                    ),
                                    onChanged: (checked) => setState(() {
                                      checked == true
                                          ? _selectedHolidays.add(
                                              _holidayId(item),
                                            )
                                          : _selectedHolidays.remove(
                                              _holidayId(item),
                                            );
                                    }),
                                  )
                                : const Icon(Icons.event_outlined),
                            title: Text(dbText(item['info'])),
                            subtitle: Text(dbText(item['date'])),
                            trailing: widget.role.isSuperuser
                                ? IconButton(
                                    onPressed: () => _deleteHoliday(item),
                                    icon: const Icon(Icons.delete_outline),
                                  )
                                : null,
                          ),
                        ),
                      ],
                    ),
            );
            if (stacked) {
              return Column(
                children: [infoCard, const SizedBox(height: 18), holidayCard],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: infoCard),
                const SizedBox(width: 18),
                Expanded(child: holidayCard),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: 'Transaksi Terakhir',
          child: transactions.isEmpty
              ? const EmptyState(message: 'Belum ada transaksi keuangan.')
              : Column(
                  children: transactions.map((item) {
                    final type = dbText(
                      item['transaction_type'],
                      'student_payment',
                    );
                    final isExpense = type == 'expense';
                    final isIncome = type == 'income';
                    final typeLabel = isExpense
                        ? 'Pengeluaran'
                        : isIncome
                        ? 'Pemasukan'
                        : 'Pembayaran Siswa';
                    final icon = isExpense
                        ? Icons.north_east_rounded
                        : isIncome
                        ? Icons.south_west_rounded
                        : Icons.receipt_long_outlined;
                    final color = isExpense
                        ? Theme.of(context).colorScheme.error
                        : Theme.of(context).colorScheme.primary;

                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.12),
                        child: Icon(icon, color: color),
                      ),
                      title: Text(dbText(item['description'])),
                      subtitle: Text(
                        '$typeLabel • ${dbText(item['student_full_name'], 'Admin')} • ${dbText(item['payment_date'])}',
                      ),
                      trailing: Text(
                        '${isExpense ? '- ' : '+ '}${dbRupiah(item['amount'])}',
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: color,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}

class DatabaseGraduationPage extends StatefulWidget {
  const DatabaseGraduationPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseGraduationPage> createState() => _DatabaseGraduationPageState();
}

class _DatabaseGraduationPageState extends State<DatabaseGraduationPage> {
  int? _classId;
  List<Map<String, dynamic>> _active = const [];
  List<Map<String, dynamic>> _graduated = const [];
  final _selectedActive = <int>{};
  final _selectedGraduated = <int>{};
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _classId = AppData.classOptions.keys.firstOrNull;
    _load();
  }

  Future<void> _load() async {
    if (_classId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.repository.fetchAdminResource(
          'students',
          filters: {'class_id': _classId, 'active': true},
        ),
        widget.repository.fetchAdminResource(
          'students',
          filters: {'class_id': _classId, 'active': false},
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _active = _mapList(results[0]['items']);
        _graduated = _mapList(results[1]['items']);
        _selectedActive.clear();
        _selectedGraduated.clear();
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _process(String action, Set<int> selected) async {
    if (selected.isEmpty) return;
    try {
      await widget.repository.mutateAdmin(
        action,
        payload: {'student_ids': selected.toList()},
      );
      if (!mounted) return;
      showAppMessage(context, 'Status siswa diperbarui di database.');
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
        title: 'Kelulusan',
        subtitle: 'Status aktif siswa diperbarui langsung pada tabel student.',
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
        child: DropdownButtonFormField<int>(
          initialValue: _classId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kelas Sumber'),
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
      const SizedBox(height: 18),
      if (_loading)
        const Center(child: CircularProgressIndicator())
      else if (_error != null)
        ErrorState(message: _error!, onRetry: _load)
      else
        LayoutBuilder(
          builder: (context, constraints) {
            final active = _StudentSelectionCard(
              title: 'Siswa Aktif',
              items: _active,
              selected: _selectedActive,
              actionLabel: 'Luluskan Terpilih',
              actionIcon: Icons.workspace_premium_outlined,
              onChanged: () => setState(() {}),
              onProcess: () => _process('graduate_students', _selectedActive),
            );
            final graduated = _StudentSelectionCard(
              title: 'Siswa Lulus/Nonaktif',
              items: _graduated,
              selected: _selectedGraduated,
              actionLabel: 'Aktifkan Kembali',
              actionIcon: Icons.restore,
              onChanged: () => setState(() {}),
              onProcess: () => _process('restore_students', _selectedGraduated),
            );
            if (constraints.maxWidth < 800) {
              return Column(
                children: [active, const SizedBox(height: 18), graduated],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: active),
                const SizedBox(width: 18),
                Expanded(child: graduated),
              ],
            );
          },
        ),
    ],
  );
}

class _StudentSelectionCard extends StatelessWidget {
  const _StudentSelectionCard({
    required this.title,
    required this.items,
    required this.selected,
    required this.actionLabel,
    required this.actionIcon,
    required this.onChanged,
    required this.onProcess,
  });

  final String title;
  final List<Map<String, dynamic>> items;
  final Set<int> selected;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback onChanged;
  final VoidCallback onProcess;

  @override
  Widget build(BuildContext context) => SectionCard(
    title: title,
    child: Column(
      children: [
        if (items.isEmpty)
          const EmptyState(message: 'Tidak ada siswa pada status ini.')
        else
          ...items.map((item) {
            final id = int.parse(item['student_id'].toString());
            return CheckboxListTile(
              value: selected.contains(id),
              contentPadding: EdgeInsets.zero,
              title: Text(dbText(item['student_full_name'])),
              subtitle: Text(dbText(item['student_nis'])),
              onChanged: (value) {
                value == true ? selected.add(id) : selected.remove(id);
                onChanged();
              },
            );
          }),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: selected.isEmpty ? null : onProcess,
            icon: Icon(actionIcon),
            label: Text(actionLabel),
          ),
        ),
      ],
    ),
  );
}

class DatabaseClassPromotionPage extends StatefulWidget {
  const DatabaseClassPromotionPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseClassPromotionPage> createState() =>
      _DatabaseClassPromotionPageState();
}

class _DatabaseClassPromotionPageState
    extends State<DatabaseClassPromotionPage> {
  int? _sourceId;
  int? _targetId;
  List<Map<String, dynamic>> _students = const [];
  final _selected = <int>{};
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    final ids = AppData.classOptions.keys.toList();
    _sourceId = ids.firstOrNull;
    _targetId = ids.length > 1 ? ids[1] : ids.firstOrNull;
    _load();
  }

  Future<void> _load() async {
    if (_sourceId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.fetchAdminResource(
        'students',
        filters: {'class_id': _sourceId, 'active': true},
      );
      if (mounted) {
        setState(() {
          _students = _mapList(data['items']);
          _selected.clear();
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _promote() async {
    if (_targetId == null || _targetId == _sourceId) {
      showAppMessage(context, 'Kelas tujuan harus berbeda.');
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        'promote_students',
        payload: {
          'student_ids': _selected.toList(),
          'target_class_id': _targetId,
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Kelas siswa diperbarui di database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PageHeader(
        title: 'Kenaikan Kelas',
        subtitle: 'Pindahkan kelas beberapa siswa sekaligus di database.',
      ),
      const SizedBox(height: 18),
      SectionCard(
        child: Column(
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _classDropdown('Kelas Asal', _sourceId, (value) {
                  setState(() => _sourceId = value);
                  _load();
                }),
                _classDropdown(
                  'Kelas Tujuan',
                  _targetId,
                  (value) => setState(() => _targetId = value),
                ),
              ],
            ),
            const Divider(height: 28),
            if (_loading)
              const CircularProgressIndicator()
            else if (_error != null)
              ErrorState(message: _error!, onRetry: _load)
            else if (_students.isEmpty)
              const EmptyState(message: 'Tidak ada siswa aktif di kelas ini.')
            else
              ..._students.map((item) {
                final id = int.parse(item['student_id'].toString());
                return CheckboxListTile(
                  value: _selected.contains(id),
                  contentPadding: EdgeInsets.zero,
                  title: Text(dbText(item['student_full_name'])),
                  subtitle: Text(dbText(item['student_nis'])),
                  onChanged: (value) => setState(
                    () => value == true
                        ? _selected.add(id)
                        : _selected.remove(id),
                  ),
                );
              }),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.icon(
                onPressed: _selected.isEmpty ? null : _promote,
                icon: const Icon(Icons.trending_up),
                label: const Text('Naikkan Kelas'),
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _classDropdown(
    String label,
    int? value,
    ValueChanged<int?> onChanged,
  ) => ResponsiveFieldBox(
    child: DropdownButtonFormField<int>(
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: AppData.classOptions.entries
          .map(
            (entry) => DropdownMenuItem(
              value: entry.key,
              child: AppFitText(entry.value),
            ),
          )
          .toList(),
      onChanged: onChanged,
    ),
  );
}

class DatabaseInformationPage extends StatefulWidget {
  const DatabaseInformationPage({
    super.key,
    required this.repository,
    required this.role,
  });

  final SppsRepository repository;
  final AppRole role;

  @override
  State<DatabaseInformationPage> createState() =>
      _DatabaseInformationPageState();
}

class _DatabaseInformationPageState extends State<DatabaseInformationPage> {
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
      final data = await widget.repository.fetchAdminResource('information');
      if (mounted) {
        setState(() {
          _items = _mapList(data['items']);
          _selected.clear();
          _page = 0;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save([Map<String, dynamic>? item]) async {
    final result = await showFeatureForm(
      context,
      title: '${item == null ? 'Tambah' : 'Edit'} Informasi',
      fields: [
        InputSpec(
          'Judul',
          initialValue: item?['information_title']?.toString(),
        ),
        InputSpec(
          'Deskripsi',
          kind: InputKind.multiline,
          initialValue: item?['information_desc']?.toString(),
        ),
        InputSpec(
          'Path Gambar',
          required: false,
          initialValue: item?['information_img']?.toString(),
        ),
        InputSpec(
          'Status',
          kind: InputKind.select,
          options: const ['Published', 'Draft'],
          initialValue: dbBool(item?['information_publish'])
              ? 'Published'
              : 'Draft',
        ),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'save_information',
        payload: {
          if (item != null) 'information_id': item['information_id'],
          'title': result['Judul'],
          'description': result['Deskripsi'],
          'image': result['Path Gambar'],
          'published': result['Status'] == 'Published',
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Informasi tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _delete(Map<String, dynamic> item) async {
    if (!await confirmAction(
          context,
          title: 'Hapus informasi?',
          message: dbText(item['information_title']),
          confirmLabel: 'Hapus',
        ) ||
        !mounted) {
      return;
    }
    try {
      await widget.repository.mutateAdmin(
        'delete_information',
        payload: {'information_id': item['information_id']},
      );
      if (!mounted) return;
      showAppMessage(context, 'Informasi dihapus dari database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  int _idOf(Map<String, dynamic> item) =>
      int.parse(item['information_id'].toString());

  Future<void> _deleteSelected() async {
    if (_selected.isEmpty || _bulkDeleting || !widget.role.isSuperuser) return;
    final count = _selected.length;
    if (!await confirmAction(
          context,
          title: 'Hapus $count informasi?',
          message: 'Draft dan informasi published yang terpilih akan dihapus.',
          confirmLabel: 'Hapus $count Data',
        ) ||
        !mounted) {
      return;
    }
    setState(() => _bulkDeleting = true);
    try {
      final deleted = await widget.repository.bulkDeleteAdmin(
        'information',
        _selected.toList(),
      );
      if (!mounted) return;
      showAppMessage(context, '$deleted informasi dihapus.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _bulkDeleting = false);
    }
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
    const pageSize = 10;
    if (_page * pageSize >= filtered.length && _page > 0) _page = 0;
    final visible = filtered.skip(_page * pageSize).take(pageSize).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Informasi',
          subtitle: 'Draft dan published disimpan pada tabel information.',
          actions: [
            if (widget.role.isSuperuser)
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
              label: const Text('Tambah Informasi'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hint: AppFitText('Cari judul/deskripsi'),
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
                const EmptyState(message: 'Informasi tidak ditemukan.')
              else ...[
                if (widget.role.isSuperuser)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    tristate: true,
                    value:
                        visible.every((item) => _selected.contains(_idOf(item)))
                        ? true
                        : visible.any((item) => _selected.contains(_idOf(item)))
                        ? null
                        : false,
                    title: const Text('Pilih semua di halaman ini'),
                    onChanged: (checked) => setState(() {
                      final ids = visible.map(_idOf);
                      if (checked == true) {
                        _selected.addAll(ids);
                      } else {
                        _selected.removeAll(ids);
                      }
                    }),
                  ),
                ...visible.map(
                  (item) => ResponsiveListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: widget.role.isSuperuser
                        ? Checkbox(
                            value: _selected.contains(_idOf(item)),
                            onChanged: (checked) => setState(() {
                              checked == true
                                  ? _selected.add(_idOf(item))
                                  : _selected.remove(_idOf(item));
                            }),
                          )
                        : const CircleAvatar(
                            child: Icon(Icons.campaign_outlined),
                          ),
                    title: Text(dbText(item['information_title'])),
                    subtitle: Text(dbText(item['information_desc'], '')),
                    trailing: Wrap(
                      children: [
                        StatusBadge(
                          dbBool(item['information_publish'])
                              ? 'Published'
                              : 'Draft',
                        ),
                        IconButton(
                          tooltip: 'Edit',
                          onPressed: () => _save(item),
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        if (widget.role.isSuperuser)
                          IconButton(
                            tooltip: 'Hapus',
                            onPressed: () => _delete(item),
                            icon: const Icon(Icons.delete_outline),
                          ),
                      ],
                    ),
                  ),
                ),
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
                      onPressed: _page > 0
                          ? () => setState(() => _page--)
                          : null,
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
            ],
          ),
        ),
      ],
    );
  }
}

class DatabaseFinancialReportPage extends StatefulWidget {
  const DatabaseFinancialReportPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseFinancialReportPage> createState() =>
      _DatabaseFinancialReportPageState();
}

class _DatabaseFinancialReportPageState
    extends State<DatabaseFinancialReportPage> {
  final _start = TextEditingController(text: '1900-01-01');
  final _end = TextEditingController(text: todayIso());
  List<Map<String, dynamic>> _items = const [];
  String? _error;
  bool _loading = false;
  bool _loaded = false;
  int _selectedYear = 0;

  num get _totalIncome =>
      _items.fold<num>(0, (total, item) => total + dbNum(item['income']));

  num get _totalExpense =>
      _items.fold<num>(0, (total, item) => total + dbNum(item['expense']));

  num get _totalOutstanding =>
      _items.fold<num>(0, (total, item) => total + dbNum(item['outstanding']));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_start.text.isEmpty || _end.text.isEmpty) {
      showAppMessage(context, 'Tanggal mulai dan selesai wajib diisi.');
      return;
    }
    final startDate = DateTime.tryParse(_start.text);
    final endDate = DateTime.tryParse(_end.text);
    if (startDate == null || endDate == null) {
      showAppMessage(context, 'Format tanggal tidak valid.');
      return;
    }
    if (startDate.isAfter(endDate)) {
      showAppMessage(
        context,
        'Tanggal mulai tidak boleh melewati tanggal selesai.',
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.fetchAdminFinancialHistory(
        startDate: _start.text,
        endDate: _end.text,
      );
      if (mounted) {
        setState(() {
          _items = _mapList(data['items']);
          _loaded = true;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickDate(TextEditingController controller, String label) async {
    final now = DateTime.now();
    final firstDate = DateTime(1900);
    final lastDate = DateTime(now.year, now.month, now.day);
    final parsed = DateTime.tryParse(controller.text);
    var initialDate = parsed ?? lastDate;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
      initialDatePickerMode: DatePickerMode.year,
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      helpText: 'Pilih $label',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (selected == null || !mounted) return;
    setState(() {
      _selectedYear = -1;
      controller.text =
          '${selected.year.toString().padLeft(4, '0')}-'
          '${selected.month.toString().padLeft(2, '0')}-'
          '${selected.day.toString().padLeft(2, '0')}';
    });
  }

  Future<void> _showAllHistory() async {
    setState(() {
      _selectedYear = 0;
      _start.text = '1900-01-01';
      _end.text = todayIso();
    });
    await _load();
  }

  Future<void> _filterByYear(int? year) async {
    if (year == null || year < 0) return;
    final now = DateTime.now();
    setState(() {
      _selectedYear = year;
      if (year == 0) {
        _start.text = '1900-01-01';
        _end.text = todayIso();
      } else {
        _start.text = '$year-01-01';
        _end.text = year == now.year ? todayIso() : '$year-12-31';
      }
    });
    await _load();
  }

  Future<void> _downloadCsv() async {
    final rows = <List<String>>[
      [
        'Kode',
        'Jenis',
        'Status',
        'Siswa',
        'Kelas',
        'Tanggal',
        'Tagihan',
        'Pemasukan',
        'Belum Dibayar',
        'Pengeluaran',
        'Keterangan',
      ],
      ..._items.map(
        (item) => [
          dbText(item['code'], ''),
          dbText(item['entry_type'], ''),
          dbText(item['payment_status'], ''),
          dbText(item['student_name'], ''),
          dbText(item['class_name'], ''),
          dbText(item['entry_date'], ''),
          dbNum(item['bill_amount']).toString(),
          dbNum(item['income']).toString(),
          dbNum(item['outstanding']).toString(),
          dbNum(item['expense']).toString(),
          dbText(item['description'], ''),
        ],
      ),
    ];
    String escape(String value) => '"${value.replaceAll('"', '""')}"';
    final csv = rows.map((row) => row.map(escape).join(',')).join('\n');
    final fileName = 'laporan_keuangan_${_start.text}_${_end.text}';
    final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);

    try {
      final savedPath = await FileSaver.instance.saveAs(
        name: fileName,
        bytes: bytes,
        fileExtension: 'csv',
        mimeType: MimeType.csv,
      );
      if (!mounted) return;
      if (savedPath == null) {
        showAppMessage(context, 'Penyimpanan CSV dibatalkan.');
        return;
      }
      showAppMessage(context, 'File $fileName.csv berhasil disimpan.');
    } catch (error) {
      if (mounted) {
        showAppMessage(context, 'File CSV gagal disimpan: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Laporan Keuangan',
        subtitle:
            'Seluruh histori pembayaran siswa, pemasukan, dan pengeluaran.',
        actions: [
          FilledButton.icon(
            onPressed: _items.isEmpty ? null : _downloadCsv,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Download CSV'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      SectionCard(
        title: 'Filter Tanggal',
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ResponsiveFieldBox(
              maxWidth: 220,
              child: DropdownButtonFormField<int>(
                key: ValueKey(_selectedYear),
                initialValue: _selectedYear,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Filter Tahun'),
                items: [
                  const DropdownMenuItem(
                    value: -1,
                    child: Text('Rentang Tanggal'),
                  ),
                  const DropdownMenuItem(value: 0, child: Text('Semua Tahun')),
                  for (var year = DateTime.now().year; year >= 2000; year--)
                    DropdownMenuItem(value: year, child: Text('$year')),
                ],
                onChanged: _loading ? null : _filterByYear,
              ),
            ),
            ResponsiveFieldBox(
              maxWidth: 240,
              child: AppTextField(
                label: 'Tanggal Mulai',
                controller: _start,
                readOnly: true,
                onTap: () => _pickDate(_start, 'Tanggal Mulai'),
                suffixIcon: IconButton(
                  tooltip: 'Pilih tanggal mulai',
                  onPressed: () => _pickDate(_start, 'Tanggal Mulai'),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ),
            ),
            ResponsiveFieldBox(
              maxWidth: 240,
              child: AppTextField(
                label: 'Tanggal Selesai',
                controller: _end,
                readOnly: true,
                onTap: () => _pickDate(_end, 'Tanggal Selesai'),
                suffixIcon: IconButton(
                  tooltip: 'Pilih tanggal selesai',
                  onPressed: () => _pickDate(_end, 'Tanggal Selesai'),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ),
            ),
            FilledButton(
              onPressed: _loading ? null : _load,
              child: const Text('Tampilkan'),
            ),
            OutlinedButton.icon(
              onPressed: _loading ? null : _showAllHistory,
              icon: const Icon(Icons.history_rounded),
              label: const Text('Semua Histori'),
            ),
          ],
        ),
      ),
      if (_loading) ...[
        const SizedBox(height: 18),
        const Center(child: CircularProgressIndicator()),
      ] else if (_error != null) ...[
        const SizedBox(height: 18),
        ErrorState(message: _error!, onRetry: _load),
      ] else if (_loaded) ...[
        const SizedBox(height: 18),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            MetricCard(
              label: 'Total Pemasukan',
              value: dbRupiah(_totalIncome),
              icon: Icons.south_west_rounded,
            ),
            MetricCard(
              label: 'Total Pengeluaran',
              value: dbRupiah(_totalExpense),
              icon: Icons.north_east_rounded,
            ),
            MetricCard(
              label: 'Total Belum Lunas',
              value: dbRupiah(_totalOutstanding),
              icon: Icons.pending_actions_outlined,
            ),
            MetricCard(
              label: 'Saldo Periode',
              value: dbRupiah(_totalIncome - _totalExpense),
              icon: Icons.account_balance_wallet_outlined,
            ),
            MetricCard(
              label: 'Jumlah Entri',
              value: _items.length.toString(),
              icon: Icons.receipt_long_outlined,
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          title: 'Histori Transaksi (${_items.length})',
          child: _items.isEmpty
              ? const EmptyState(
                  message: 'Tidak ada transaksi pada periode ini.',
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Kode')),
                      DataColumn(label: Text('Jenis')),
                      DataColumn(label: Text('Status')),
                      DataColumn(label: Text('Siswa/Admin')),
                      DataColumn(label: Text('Kelas')),
                      DataColumn(label: Text('Tanggal')),
                      DataColumn(label: Text('Tagihan')),
                      DataColumn(label: Text('Pemasukan')),
                      DataColumn(label: Text('Belum Dibayar')),
                      DataColumn(label: Text('Pengeluaran')),
                      DataColumn(label: Text('Keterangan')),
                    ],
                    rows: _items
                        .map(
                          (item) => DataRow(
                            cells: [
                              DataCell(Text(dbText(item['code']))),
                              DataCell(StatusBadge(dbText(item['entry_type']))),
                              DataCell(
                                StatusBadge(dbText(item['payment_status'])),
                              ),
                              DataCell(Text(dbText(item['student_name']))),
                              DataCell(Text(dbText(item['class_name']))),
                              DataCell(Text(dbText(item['entry_date']))),
                              DataCell(Text(dbRupiah(item['bill_amount']))),
                              DataCell(Text(dbRupiah(item['income']))),
                              DataCell(Text(dbRupiah(item['outstanding']))),
                              DataCell(Text(dbRupiah(item['expense']))),
                              DataCell(Text(dbText(item['description']))),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ),
        ),
      ],
    ],
  );
}

class DatabaseRecapPage extends StatefulWidget {
  const DatabaseRecapPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseRecapPage> createState() => _DatabaseRecapPageState();
}

class _DatabaseRecapPageState extends State<DatabaseRecapPage> {
  int? _periodId;
  int? _classId;
  List<Map<String, dynamic>> _items = const [];
  String? _error;
  bool _loading = false;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _classId = AppData.classOptions.keys.firstOrNull;
    _periodId =
        AppData.activePeriodId ?? AppData.periodOptions.keys.firstOrNull;
  }

  Future<void> _load() async {
    if (_periodId == null || _classId == null) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.fetchAdminResource(
        'recap',
        filters: {'period_id': _periodId, 'class_id': _classId},
      );
      if (mounted) {
        setState(() {
          _items = _mapList(data['items']);
          _loaded = true;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _copyCsv() async {
    final header = ['NIS', 'Nama', ...AppData.months, 'Bebas'];
    final rows = <List<String>>[header];
    for (final item in _items) {
      final monthly = _mapList(item['monthly']);
      final byMonth = <int, num>{};
      for (final month in monthly) {
        final id = int.tryParse(month['month_id'].toString()) ?? 0;
        byMonth.update(
          id,
          (value) => value + dbNum(month['remaining']),
          ifAbsent: () => dbNum(month['remaining']),
        );
      }
      rows.add([
        dbText(item['student_nis'], ''),
        dbText(item['student_full_name'], ''),
        for (var month = 1; month <= 12; month++)
          (byMonth[month] ?? 0) <= 0 ? 'Lunas' : dbRupiah(byMonth[month]),
        dbNum(item['free_remaining']) <= 0
            ? 'Lunas'
            : dbRupiah(item['free_remaining']),
      ]);
    }
    String escape(String value) => '"${value.replaceAll('"', '""')}"';
    await Clipboard.setData(
      ClipboardData(
        text: rows.map((row) => row.map(escape).join(',')).join('\n'),
      ),
    );
    if (mounted) showAppMessage(context, 'Data rekap CSV disalin.');
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Rekapitulasi',
        subtitle: 'Matriks tunggakan dihitung langsung oleh Supabase.',
        actions: [
          FilledButton.icon(
            onPressed: _items.isEmpty ? null : _copyCsv,
            icon: const Icon(Icons.file_download_outlined),
            label: const Text('Salin CSV'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      SectionCard(
        title: 'Filter Rekapitulasi',
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ResponsiveFieldBox(
              maxWidth: 240,
              child: DropdownButtonFormField<int>(
                initialValue: _periodId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Tahun Ajaran'),
                items: AppData.periodOptions.entries
                    .map(
                      (entry) => DropdownMenuItem(
                        value: entry.key,
                        child: AppFitText(entry.value),
                      ),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _periodId = value),
              ),
            ),
            ResponsiveFieldBox(
              maxWidth: 240,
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
                onChanged: (value) => setState(() => _classId = value),
              ),
            ),
            FilledButton(
              onPressed: _loading ? null : _load,
              child: const Text('Tampilkan'),
            ),
          ],
        ),
      ),
      if (_loading) ...[
        const SizedBox(height: 18),
        const Center(child: CircularProgressIndicator()),
      ] else if (_error != null) ...[
        const SizedBox(height: 18),
        ErrorState(message: _error!, onRetry: _load),
      ] else if (_loaded) ...[
        const SizedBox(height: 18),
        SectionCard(
          title: 'Tabel Rekapitulasi',
          child: _items.isEmpty
              ? const EmptyState(message: 'Tidak ada siswa pada filter ini.')
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: [
                      const DataColumn(label: Text('NIS')),
                      const DataColumn(label: Text('Nama')),
                      ...AppData.months.map(
                        (month) => DataColumn(label: Text(month)),
                      ),
                      const DataColumn(label: Text('Bebas')),
                    ],
                    rows: _items.map((item) {
                      final monthly = _mapList(item['monthly']);
                      final byMonth = <int, num>{};
                      for (final month in monthly) {
                        final id =
                            int.tryParse(month['month_id'].toString()) ?? 0;
                        byMonth.update(
                          id,
                          (value) => value + dbNum(month['remaining']),
                          ifAbsent: () => dbNum(month['remaining']),
                        );
                      }
                      return DataRow(
                        cells: [
                          DataCell(Text(dbText(item['student_nis']))),
                          DataCell(Text(dbText(item['student_full_name']))),
                          for (var month = 1; month <= 12; month++)
                            DataCell(
                              Text(
                                (byMonth[month] ?? 0) <= 0
                                    ? 'Lunas'
                                    : dbRupiah(byMonth[month]),
                              ),
                            ),
                          DataCell(
                            Text(
                              dbNum(item['free_remaining']) <= 0
                                  ? 'Lunas'
                                  : dbRupiah(item['free_remaining']),
                            ),
                          ),
                        ],
                      );
                    }).toList(),
                  ),
                ),
        ),
      ],
    ],
  );
}

class DatabaseActivityLogsPage extends StatefulWidget {
  const DatabaseActivityLogsPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseActivityLogsPage> createState() =>
      _DatabaseActivityLogsPageState();
}

class _DatabaseActivityLogsPageState extends State<DatabaseActivityLogsPage> {
  List<Map<String, dynamic>> _items = const [];
  String _query = '';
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
      final data = await widget.repository.fetchAdminResource('logs');
      if (mounted) setState(() => _items = _mapList(data['items']));
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items.where(
      (item) =>
          item.values.join(' ').toLowerCase().contains(_query.toLowerCase()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Log Aktivitas',
          subtitle: 'Audit operasi penting dibaca dari tabel logs.',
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
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hint: AppFitText('Cari modul/action/author'),
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const CircularProgressIndicator()
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (items.isEmpty)
                const EmptyState(message: 'Belum ada log aktivitas.')
              else
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Tanggal')),
                      DataColumn(label: Text('Modul')),
                      DataColumn(label: Text('Action')),
                      DataColumn(label: Text('Info')),
                      DataColumn(label: Text('Author')),
                    ],
                    rows: items
                        .map(
                          (item) => DataRow(
                            cells: [
                              DataCell(Text(dbText(item['log_date']))),
                              DataCell(Text(dbText(item['log_module']))),
                              DataCell(Text(dbText(item['log_action']))),
                              DataCell(Text(dbText(item['log_info']))),
                              DataCell(Text(dbText(item['author']))),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DatabaseHolidayImportPage extends StatefulWidget {
  const DatabaseHolidayImportPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseHolidayImportPage> createState() =>
      _DatabaseHolidayImportPageState();
}

class _DatabaseHolidayImportPageState extends State<DatabaseHolidayImportPage> {
  final _data = TextEditingController();
  Map<String, int>? _summary;
  bool _loading = false;

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  Future<void> _copyTemplate() async {
    await Clipboard.setData(
      const ClipboardData(text: '2026\t2026-08-17\tHari Kemerdekaan'),
    );
    if (mounted) showAppMessage(context, 'Template disalin ke clipboard.');
  }

  Future<void> _import() async {
    final existing = await widget.repository.fetchAdminResource('holidays');
    if (!mounted) return;
    final existingDates = _mapList(
      existing['items'],
    ).map((item) => item['date']?.toString()).toSet();
    final items = <Map<String, dynamic>>[];
    var failed = 0;
    var duplicate = 0;
    for (final line in _data.text.split(RegExp(r'\r?\n'))) {
      if (line.trim().isEmpty) continue;
      final parts = line.split('\t').map((part) => part.trim()).toList();
      if (parts.length != 3 || DateTime.tryParse(parts[1]) == null) {
        failed++;
        continue;
      }
      if (existingDates.contains(parts[1]) ||
          items.any((item) => item['date'] == parts[1])) {
        duplicate++;
        continue;
      }
      items.add({'date': parts[1], 'info': parts[2]});
    }
    if (items.isEmpty && failed == 0 && duplicate == 0) {
      showAppMessage(context, 'Masukkan data tab-separated terlebih dahulu.');
      return;
    }
    setState(() => _loading = true);
    try {
      if (items.isNotEmpty) {
        await widget.repository.mutateAdmin(
          'import_holidays',
          payload: {'items': items},
        );
      }
      if (mounted) {
        setState(
          () => _summary = {
            'Sukses': items.length,
            'Gagal': failed,
            'Duplikat': duplicate,
          },
        );
      }
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PageHeader(
        title: 'Import Hari Libur',
        subtitle: 'Baris valid dimasukkan langsung ke tabel holiday.',
        actions: [
          OutlinedButton.icon(
            onPressed: _copyTemplate,
            icon: const Icon(Icons.copy),
            label: const Text('Salin Template'),
          ),
        ],
      ),
      const SizedBox(height: 18),
      SectionCard(
        title: 'Data Tab-separated',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextField(
              label: 'Tahun, tanggal, informasi',
              controller: _data,
              maxLines: 8,
              hint: '2026\t2026-08-17\tHari Kemerdekaan',
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _loading ? null : _import,
              icon: const Icon(Icons.upload_file),
              label: Text(_loading ? 'Memproses...' : 'Proses Import'),
            ),
          ],
        ),
      ),
      if (_summary != null) ...[
        const SizedBox(height: 18),
        SectionCard(
          title: 'Ringkasan Import Database',
          child: Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _summary!.entries
                .map(
                  (entry) => MetricCard(
                    label: entry.key,
                    value: entry.value.toString(),
                    icon: entry.key == 'Sukses'
                        ? Icons.check_circle_outline
                        : entry.key == 'Duplikat'
                        ? Icons.copy_outlined
                        : Icons.error_outline,
                  ),
                )
                .toList(),
          ),
        ),
      ],
    ],
  );
}

class DatabaseUsersPage extends StatefulWidget {
  const DatabaseUsersPage({
    super.key,
    required this.repository,
    required this.onOpenLogs,
  });

  final SppsRepository repository;
  final VoidCallback onOpenLogs;

  @override
  State<DatabaseUsersPage> createState() => _DatabaseUsersPageState();
}

class _DatabaseUsersPageState extends State<DatabaseUsersPage> {
  List<Map<String, dynamic>> _items = const [];
  String _query = '';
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
      final data = await widget.repository.fetchAdminResource('users');
      if (mounted) setState(() => _items = _mapList(data['items']));
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    final result = await showFeatureForm(
      context,
      title: 'Tambah Pengguna',
      fields: const [
        InputSpec('Email', kind: InputKind.email),
        InputSpec('Nama Lengkap'),
        InputSpec('Password', kind: InputKind.password),
        InputSpec('Konfirmasi Password', kind: InputKind.password),
        InputSpec('Deskripsi', kind: InputKind.multiline, required: false),
        InputSpec(
          'Role',
          kind: InputKind.select,
          options: ['SUPERUSER', 'USER'],
        ),
        InputSpec('Path Foto', required: false),
      ],
    );
    if (result == null || !mounted) return;
    if (result['Password'] != result['Konfirmasi Password']) {
      showAppMessage(context, 'Konfirmasi password tidak cocok.');
      return;
    }
    try {
      await widget.repository.invokeAdminOperation(
        'create_user',
        payload: {
          'email': result['Email'],
          'full_name': result['Nama Lengkap'],
          'password': result['Password'],
          'description': result['Deskripsi'],
          'role': result['Role'],
          'image': result['Path Foto'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Akun Auth dan profil admin berhasil dibuat.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _edit(Map<String, dynamic> item) async {
    final result = await showFeatureForm(
      context,
      title: 'Edit Pengguna',
      fields: [
        InputSpec(
          'Nama Lengkap',
          initialValue: item['user_full_name']?.toString(),
        ),
        InputSpec(
          'Deskripsi',
          kind: InputKind.multiline,
          required: false,
          initialValue: item['user_description']?.toString(),
        ),
        InputSpec(
          'Role',
          kind: InputKind.select,
          options: const ['SUPERUSER', 'USER'],
          initialValue: item['role_name']?.toString(),
        ),
        InputSpec(
          'Path Foto',
          required: false,
          initialValue: item['user_image']?.toString(),
        ),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.invokeAdminOperation(
        'update_user',
        payload: {
          'user_id': item['user_id'],
          'full_name': result['Nama Lengkap'],
          'description': result['Deskripsi'],
          'role': result['Role'],
          'image': result['Path Foto'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Profil pengguna diperbarui di database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _resetPassword(Map<String, dynamic> item) async {
    final result = await showFeatureForm(
      context,
      title: 'Reset Password User',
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
      await widget.repository.invokeAdminOperation(
        'reset_user_password',
        payload: {
          'user_id': item['user_id'],
          'password': result['Password Baru'],
        },
      );
      if (mounted) showAppMessage(context, 'Password Auth berhasil direset.');
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _toggle(Map<String, dynamic> item) async {
    final active = dbBool(item['is_active']);
    if (!await confirmAction(
          context,
          title: active ? 'Nonaktifkan user?' : 'Aktifkan user?',
          message: dbText(item['user_email']),
        ) ||
        !mounted) {
      return;
    }
    try {
      await widget.repository.invokeAdminOperation(
        'toggle_user',
        payload: {'user_id': item['user_id'], 'active': !active},
      );
      if (!mounted) return;
      showAppMessage(context, 'Status user dan Supabase Auth diperbarui.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _items.where(
      (item) =>
          item.values.join(' ').toLowerCase().contains(_query.toLowerCase()),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          title: 'Manajemen Pengguna',
          subtitle:
              'Akun admin tersinkron dengan Supabase Auth dan public.users.',
          actions: [
            OutlinedButton.icon(
              onPressed: widget.onOpenLogs,
              icon: const Icon(Icons.history),
              label: const Text('Log Aktivitas'),
            ),
            FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.person_add_alt),
              label: const Text('Tambah User'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: Column(
            children: [
              TextField(
                decoration: const InputDecoration(
                  hint: AppFitText('Cari email/nama'),
                  prefixIcon: Icon(Icons.search),
                ),
                onChanged: (value) => setState(() => _query = value),
              ),
              const SizedBox(height: 14),
              if (_loading)
                const CircularProgressIndicator()
              else if (_error != null)
                ErrorState(message: _error!, onRetry: _load)
              else if (visible.isEmpty)
                const EmptyState(message: 'Belum ada pengguna database.')
              else
                ...visible.map(
                  (item) => ResponsiveListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      child: Icon(Icons.person_outline),
                    ),
                    title: Text(dbText(item['user_full_name'])),
                    subtitle: Text(dbText(item['user_email'])),
                    trailing: Wrap(
                      children: [
                        StatusBadge(dbText(item['role_name'])),
                        StatusBadge(
                          dbBool(item['is_active']) ? 'Aktif' : 'Nonaktif',
                        ),
                        PopupMenuButton<String>(
                          onSelected: (action) {
                            switch (action) {
                              case 'edit':
                                _edit(item);
                              case 'reset':
                                _resetPassword(item);
                              case 'toggle':
                                _toggle(item);
                            }
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'reset',
                              child: Text('Reset Password'),
                            ),
                            PopupMenuItem(
                              value: 'toggle',
                              child: Text('Aktifkan/Nonaktifkan'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class DatabaseAdminProfilePage extends StatefulWidget {
  const DatabaseAdminProfilePage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseAdminProfilePage> createState() =>
      _DatabaseAdminProfilePageState();
}

class _DatabaseAdminProfilePageState extends State<DatabaseAdminProfilePage> {
  Map<String, dynamic> _profile = const {};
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
      final data = await widget.repository.fetchAdminResource('profile');
      if (mounted) setState(() => _profile = data);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit() async {
    final result = await showFeatureForm(
      context,
      title: 'Edit Profil Admin',
      fields: [
        InputSpec(
          'Nama Lengkap',
          initialValue: _profile['user_full_name']?.toString(),
        ),
        InputSpec(
          'Deskripsi',
          kind: InputKind.multiline,
          required: false,
          initialValue: _profile['user_description']?.toString(),
        ),
        InputSpec(
          'Path Foto',
          required: false,
          initialValue: _profile['user_image']?.toString(),
        ),
      ],
    );
    if (result == null || !mounted) return;
    try {
      await widget.repository.mutateAdmin(
        'update_profile',
        payload: {
          'full_name': result['Nama Lengkap'],
          'description': result['Deskripsi'],
          'image': result['Path Foto'],
        },
      );
      if (!mounted) return;
      showAppMessage(context, 'Profil admin tersimpan ke database.');
      await _load();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  Future<void> _changePassword() async {
    final result = await showFeatureForm(
      context,
      title: 'Ubah Password Admin',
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
        showAppMessage(context, 'Password Supabase Auth diperbarui.');
      }
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const PageHeader(
        title: 'Profil Admin',
        subtitle: 'Profil berasal dari akun admin yang sedang login.',
      ),
      const SizedBox(height: 18),
      SectionCard(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? ErrorState(message: _error!, onRetry: _load)
            : Column(
                children: [
                  const CircleAvatar(
                    radius: 42,
                    child: Icon(Icons.person_outline, size: 42),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dbText(_profile['user_full_name']),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(dbText(_profile['user_email'])),
                  const SizedBox(height: 12),
                  StatusBadge(dbText(_profile['role_name'])),
                  const SizedBox(height: 18),
                  LabeledValue(
                    'Deskripsi',
                    dbText(_profile['user_description']),
                  ),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      FilledButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Profil'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _changePassword,
                        icon: const Icon(Icons.lock_reset),
                        label: const Text('Ubah Password'),
                      ),
                    ],
                  ),
                ],
              ),
      ),
    ],
  );
}

class DatabaseBackupPage extends StatefulWidget {
  const DatabaseBackupPage({super.key, required this.repository});

  final SppsRepository repository;

  @override
  State<DatabaseBackupPage> createState() => _DatabaseBackupPageState();
}

class _DatabaseBackupPageState extends State<DatabaseBackupPage> {
  Map<String, dynamic>? _summary;
  bool _loading = true;
  bool _backingUp = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadSummary();
  }

  Future<void> _loadSummary() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await widget.repository.fetchAdminResource('backup_summary');
      if (mounted) setState(() => _summary = data);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _backup() async {
    setState(() => _backingUp = true);
    try {
      final snapshot = await widget.repository.createDatabaseBackup();
      final formatted = const JsonEncoder.withIndent('  ').convert(snapshot);
      await Clipboard.setData(ClipboardData(text: formatted));
      if (!mounted) return;
      showAppMessage(
        context,
        'Snapshot database nyata dibuat dan disalin sebagai JSON.',
      );
      await _loadSummary();
    } on ApiException catch (error) {
      if (mounted) showAppMessage(context, error.message);
    } finally {
      if (mounted) setState(() => _backingUp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tables = Map<String, dynamic>.from(
      _summary?['tables'] as Map? ?? const {},
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PageHeader(
          title: 'Maintenance / Backup',
          subtitle:
              'Snapshot diambil dari tabel Supabase dengan akses SUPERUSER.',
        ),
        const SizedBox(height: 18),
        SectionCard(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? ErrorState(message: _error!, onRetry: _loadSummary)
              : Column(
                  children: [
                    const Icon(Icons.storage_outlined, size: 64),
                    const SizedBox(height: 12),
                    Text(
                      '${tables.length} tabel siap dicadangkan',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: tables.entries
                          .map(
                            (entry) => Chip(
                              label: Text('${entry.key}: ${entry.value}'),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 18),
                    FilledButton.icon(
                      onPressed: _backingUp ? null : _backup,
                      icon: const Icon(Icons.backup_outlined),
                      label: Text(
                        _backingUp
                            ? 'Membuat Snapshot...'
                            : 'Buat Snapshot Database',
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

extension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
