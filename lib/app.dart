import 'package:flutter/material.dart';

import 'core/app_models.dart';
import 'core/app_theme.dart';
import 'core/app_data.dart';
import 'data/spps_repository.dart';
import 'features/admin/admin_shell.dart';
import 'features/public/public_pages.dart';
import 'features/student/student_database_pages.dart';
import 'shared/school_logo.dart';
import 'shared/ui.dart';

class SmptqApp extends StatefulWidget {
  const SmptqApp({super.key, this.loadDatabase = true, this.repository});

  final bool loadDatabase;
  final SppsRepository? repository;

  @override
  State<SmptqApp> createState() => _SmptqAppState();
}

class _SmptqAppState extends State<SmptqApp> {
  AppRole? _role;
  late final SppsRepository _repository;
  int? _studentId;
  late bool _loadingDatabase = widget.loadDatabase;
  String? _databaseWarning;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? SppsRepository();
    if (widget.loadDatabase) _loadDatabase();
  }

  Future<void> _loadDatabase({bool showLoading = false}) async {
    if (showLoading && mounted) {
      setState(() {
        _loadingDatabase = true;
        _databaseWarning = null;
      });
    }
    try {
      final data = await _repository.fetchBootstrap();
      AppData.applyBootstrap(data);
      _databaseWarning = null;
    } on ApiException catch (error) {
      _databaseWarning =
          '${error.message} Aplikasi memerlukan internet karena seluruh data memakai Supabase online.';
    } catch (_) {
      _databaseWarning =
          'Tidak dapat terhubung ke Supabase. Periksa koneksi internet lalu coba lagi.';
    } finally {
      if (mounted) setState(() => _loadingDatabase = false);
    }
  }

  @override
  void dispose() {
    _repository.close();
    super.dispose();
  }

  void _loginAdmin(AppRole role) => setState(() {
    _role = role;
    _studentId = null;
  });

  void _loginStudent(int studentId) => setState(() {
    _role = AppRole.student;
    _studentId = studentId;
  });

  void _logout() => setState(() {
    _repository.clearSession();
    _role = null;
    _studentId = null;
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: AppData.applicationName,
      theme: AppTheme.light,
      home: _loadingDatabase
          ? const _DatabaseLoadingPage()
          : Stack(
              children: [
                switch (_role) {
                  AppRole.superuser || AppRole.user => AdminShell(
                    role: _role!,
                    repository: _repository,
                    onLogout: _logout,
                    onOpenPortal: () => setState(() => _role = null),
                  ),
                  AppRole.student => StudentShell(
                    repository: _repository,
                    studentId: _studentId!,
                    onLogout: _logout,
                    onOpenPortal: () => setState(() => _role = null),
                  ),
                  null => PublicPortalPage(
                    repository: _repository,
                    onAdminLogin: _loginAdmin,
                    onStudentLogin: _loginStudent,
                  ),
                },
                if (_databaseWarning != null)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: SafeArea(
                      child: Material(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(10),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final message = Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.info_outline),
                                  const SizedBox(width: 8),
                                  Expanded(child: Text(_databaseWarning!)),
                                ],
                              );
                              final actions = Wrap(
                                alignment: WrapAlignment.end,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        _loadDatabase(showLoading: true),
                                    child: const Text('Coba lagi'),
                                  ),
                                  IconButton(
                                    tooltip: 'Tutup',
                                    onPressed: () =>
                                        setState(() => _databaseWarning = null),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              );
                              if (constraints.maxWidth < 520) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    message,
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: actions,
                                    ),
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: message),
                                  actions,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _DatabaseLoadingPage extends StatelessWidget {
  const _DatabaseLoadingPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AppPageBackground(
        maxWidth: 380,
        scrollable: false,
        child: Center(
          child: SectionCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SchoolLogo(size: 78),
                const SizedBox(height: 18),
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  'Memuat data sekolah...',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Menghubungkan ke database Supabase online',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
