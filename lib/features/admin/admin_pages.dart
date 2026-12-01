import 'package:flutter/material.dart';

import '../../core/app_models.dart';
import '../../data/spps_repository.dart';
import '../../shared/ui.dart';
import 'database_master_pages.dart';
import 'database_operational_pages.dart';
import 'database_payment_pages.dart';
import 'database_student_pages.dart';

class AdminPageRouter extends StatelessWidget {
  const AdminPageRouter({
    super.key,
    required this.pageId,
    required this.role,
    required this.repository,
    required this.onNavigate,
    this.refreshToken = 0,
    this.onRefresh,
  });

  final AdminPageId pageId;
  final AppRole role;
  final SppsRepository repository;
  final ValueChanged<AdminPageId> onNavigate;
  final int refreshToken;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final page = switch (pageId) {
      AdminPageId.dashboard => DatabaseAdminDashboardPage(
        repository: repository,
        role: role,
        onNavigate: onNavigate,
      ),
      AdminPageId.periods => DatabaseCrudPage(
        repository: repository,
        spec: periodDatabaseSpec,
      ),
      AdminPageId.classes => DatabaseCrudPage(
        repository: repository,
        spec: classDatabaseSpec,
      ),
      AdminPageId.majors => DatabaseCrudPage(
        repository: repository,
        spec: majorDatabaseSpec,
      ),
      AdminPageId.students => DatabaseStudentManagementPage(
        role: role,
        repository: repository,
      ),
      AdminPageId.graduation => DatabaseGraduationPage(repository: repository),
      AdminPageId.promotion => DatabaseClassPromotionPage(
        repository: repository,
      ),
      AdminPageId.studentPayments => DatabaseAdminStudentPaymentPage(
        repository: repository,
      ),
      AdminPageId.pos => DatabaseCrudPage(
        repository: repository,
        spec: positionDatabaseSpec,
      ),
      AdminPageId.paymentTypes => DatabasePaymentTypesPage(
        repository: repository,
      ),
      AdminPageId.expenses => DatabaseCrudPage(
        repository: repository,
        spec: journalDatabaseSpec(expense: true),
      ),
      AdminPageId.income => DatabaseCrudPage(
        repository: repository,
        spec: journalDatabaseSpec(expense: false),
      ),
      AdminPageId.financialReport => DatabaseFinancialReportPage(
        repository: repository,
      ),
      AdminPageId.recap => DatabaseRecapPage(repository: repository),
      AdminPageId.information => DatabaseInformationPage(
        repository: repository,
        role: role,
      ),
      AdminPageId.schoolSettings => DatabaseSchoolSettingsPage(
        repository: repository,
        role: role,
      ),
      AdminPageId.months => DatabaseMonthsPage(repository: repository),
      AdminPageId.users => DatabaseUsersPage(
        repository: repository,
        onOpenLogs: () => onNavigate(AdminPageId.logs),
      ),
      AdminPageId.backup => DatabaseBackupPage(repository: repository),
      AdminPageId.logs => DatabaseActivityLogsPage(repository: repository),
      AdminPageId.holidayImport => DatabaseHolidayImportPage(
        repository: repository,
      ),
      AdminPageId.profile => DatabaseAdminProfilePage(repository: repository),
    };
    return KeyedSubtree(
      key: ValueKey('$pageId-$refreshToken'),
      child: AppPageBackground(
        maxWidth: 1400,
        onRefresh: onRefresh,
        child: page,
      ),
    );
  }
}
