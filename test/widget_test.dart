import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:smptq_payment/app.dart';
import 'package:smptq_payment/core/app_models.dart';
import 'package:smptq_payment/core/app_theme.dart';
import 'package:smptq_payment/features/admin/admin_shell.dart';
import 'package:smptq_payment/features/admin/admin_pages.dart';
import 'package:smptq_payment/features/student/student_database_pages.dart';
import 'package:smptq_payment/data/spps_repository.dart';
import 'package:smptq_payment/shared/ui.dart';

void usePhoneSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

SppsRepository fakeRepository() {
  return SppsRepository(
    client: MockClient((request) async {
      if (request.url.path.endsWith('/admin_login')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'token': 'fake-token',
              'user': {
                'user_id': 1,
                'user_full_name': 'Operator',
                'user_email': 'operator@smptq.id',
                'role_name': 'USER',
              },
            },
          }),
          200,
        );
      }
      if (request.url.path.contains('/student_billing/')) {
        return http.Response(
          jsonEncode({
            'success': true,
            'data': {
              'student': {
                'student_id': 1,
                'student_nis': '1122334455',
                'student_nisn': '0061234567',
                'student_full_name': 'Siswa Test',
                'student_gender': 'L',
                'student_born_place': 'Pontianak',
                'student_born_date': '2013-05-12',
                'student_status': 1,
                'class_class_id': 1,
                'class_name': 'VII-A',
              },
              'monthly': [
                {
                  'bulan_id': 1,
                  'pos_name': 'Pembayaran SPP Bulanan Sekolah',
                  'month_name': 'Januari',
                  'period_start': 2026,
                  'period_end': 2027,
                  'bulan_bill': 350000,
                  'bulan_status': 0,
                  'is_upcoming': true,
                  'is_required': true,
                },
              ],
              'free': [
                {
                  'bebas_id': 1,
                  'pos_name': 'Pembayaran Kegiatan Akhir Tahun Sekolah',
                  'period_start': 2026,
                  'period_end': 2027,
                  'bebas_bill': 1500000,
                  'bebas_total_pay': 250000,
                  'is_required': true,
                },
              ],
              'information': [
                {
                  'information_id': 1,
                  'information_title':
                      'Informasi jadwal kegiatan sekolah untuk seluruh siswa',
                  'information_desc':
                      'Deskripsi panjang tetap harus tampil utuh pada layar smartphone.',
                  'information_img': '',
                },
              ],
              'summary': {
                'remaining_monthly': 350000,
                'remaining_free': 1250000,
              },
            },
          }),
          200,
        );
      }
      return http.Response(jsonEncode({'success': true, 'data': []}), 200);
    }),
  );
}

void main() {
  testWidgets('portal publik menampilkan tepat tiga pilihan utama', (
    tester,
  ) async {
    await tester.pumpWidget(
      SmptqApp(loadDatabase: false, repository: fakeRepository()),
    );

    expect(find.text('Login Admin'), findsOneWidget);
    expect(find.text('Cek Pembayaran'), findsOneWidget);
    expect(find.text('Login Siswa'), findsOneWidget);
  });

  testWidgets('login operator membuka dashboard role USER', (tester) async {
    await tester.pumpWidget(
      SmptqApp(loadDatabase: false, repository: fakeRepository()),
    );
    await tester.tap(find.byKey(const ValueKey('Login Admin')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'operator@smptq.id',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'admin123');
    await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
    await tester.pumpAndSettle();

    expect(find.text('Dashboard Admin'), findsOneWidget);
    expect(find.text('USER'), findsWidgets);
  });

  testWidgets('password login admin dapat ditampilkan dan disembunyikan', (
    tester,
  ) async {
    await tester.pumpWidget(
      SmptqApp(loadDatabase: false, repository: fakeRepository()),
    );
    await tester.tap(find.byKey(const ValueKey('Login Admin')));
    await tester.pumpAndSettle();

    final passwordField = find.byType(TextFormField).at(1);
    final passwordInput = find.descendant(
      of: passwordField,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(passwordInput).obscureText, isTrue);

    await tester.tap(
      find.byKey(const ValueKey('toggle-admin-password-visibility')),
    );
    await tester.pump();
    expect(tester.widget<EditableText>(passwordInput).obscureText, isFalse);

    await tester.tap(
      find.byKey(const ValueKey('toggle-admin-password-visibility')),
    );
    await tester.pump();
    expect(tester.widget<EditableText>(passwordInput).obscureText, isTrue);
  });

  test('katalog menu membatasi halaman SUPERUSER dari USER', () {
    final superuserOnly = adminDestinations.where((item) => item.superuserOnly);

    expect(superuserOnly, isNotEmpty);
    expect(
      superuserOnly.map((item) => item.id),
      containsAll([
        AdminPageId.periods,
        AdminPageId.classes,
        AdminPageId.majors,
        AdminPageId.pos,
        AdminPageId.paymentTypes,
        AdminPageId.users,
        AdminPageId.backup,
      ]),
    );
    expect(
      adminDestinations
          .where((item) => !item.superuserOnly)
          .map((item) => item.id),
      containsAll([
        AdminPageId.dashboard,
        AdminPageId.students,
        AdminPageId.studentPayments,
        AdminPageId.expenses,
        AdminPageId.income,
        AdminPageId.financialReport,
        AdminPageId.recap,
        AdminPageId.information,
        AdminPageId.schoolSettings,
      ]),
    );
  });

  testWidgets('menu USER tidak menampilkan modul khusus SUPERUSER', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminShell(
          role: AppRole.user,
          repository: fakeRepository(),
          onLogout: () {},
          onOpenPortal: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Pembayaran Siswa'), findsOneWidget);
    expect(find.text('Tahun Pelajaran'), findsNothing);
    expect(find.text('Manajemen Pengguna'), findsNothing);
    expect(find.text('Backup Data'), findsNothing);
  });

  testWidgets('navigasi siswa hanya memiliki tiga tab unik', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: StudentShell(
          repository: fakeRepository(),
          studentId: 1,
          onLogout: () {},
          onOpenPortal: () {},
        ),
      ),
    );

    expect(find.byType(NavigationDestination), findsNWidgets(3));
    expect(find.text('Tagihan'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);
  });

  testWidgets('portal tetap rapi pada smartphone 320 px', (tester) async {
    usePhoneSize(tester, const Size(320, 640));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 640),
          textScaler: TextScaler.linear(1.15),
        ),
        child: SmptqApp(loadDatabase: false, repository: fakeRepository()),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      tester
          .widgetList<Text>(find.byType(Text))
          .where((text) => text.overflow == TextOverflow.ellipsis),
      isEmpty,
    );
    expect(find.text('YPS MIFTAHUL FALAH DISKI'), findsOneWidget);
    expect(find.text('Login Admin'), findsOneWidget);
    expect(find.text('Cek Pembayaran'), findsOneWidget);
    expect(find.text('Login Siswa'), findsOneWidget);
    expect(
      tester.getBottomRight(find.text('Login Siswa')).dy,
      lessThanOrEqualTo(tester.view.physicalSize.height),
    );
  });

  testWidgets('dashboard USER tetap rapi pada smartphone 360 px', (
    tester,
  ) async {
    usePhoneSize(tester, const Size(360, 800));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminShell(
          role: AppRole.user,
          repository: fakeRepository(),
          onLogout: () {},
          onOpenPortal: () {},
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Dashboard Admin'), findsOneWidget);
  });

  testWidgets('dashboard siswa tetap rapi pada smartphone 320 px', (
    tester,
  ) async {
    usePhoneSize(tester, const Size(320, 640));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.15)),
          child: child!,
        ),
        home: StudentShell(
          repository: fakeRepository(),
          studentId: 1,
          onLogout: () {},
          onOpenPortal: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsOneWidget);
    await tester.tap(find.text('Tagihan'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.text('Pembayaran Kegiatan Akhir Tahun Sekolah'),
      findsOneWidget,
    );
    expect(find.text('Akan datang'), findsOneWidget);
    expect(find.text('Belum bisa'), findsOneWidget);
  });

  testWidgets('siswa dapat menyelesaikan alur Virtual Account simulasi', (
    tester,
  ) async {
    usePhoneSize(tester, const Size(420, 900));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StudentShell(
          repository: fakeRepository(),
          studentId: 1,
          onLogout: () {},
          onOpenPortal: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tagihan'));
    await tester.pumpAndSettle();

    expect(find.textContaining('SIMULASI/DUMMY'), findsOneWidget);
    final payButton = find.text('Bayar VA').last;
    await tester.ensureVisible(payButton);
    await tester.tap(payButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('BRI'));
    await tester.pumpAndSettle();

    expect(find.text('VA BRI'), findsOneWidget);
    expect(find.text('8881000000010001'), findsOneWidget);
    expect(find.textContaining('JANGAN TRANSFER SUNGGUHAN'), findsOneWidget);
    await tester.tap(find.text('Done — Tandai Lunas'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Simulasi pembayaran selesai'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dialog formulir panjang responsif pada smartphone 320 px', (
    tester,
  ) async {
    usePhoneSize(tester, const Size(320, 640));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: FilledButton(
                onPressed: () => showFeatureForm(
                  context,
                  title: 'Tambah Data',
                  fields: const [
                    InputSpec('Nama'),
                    InputSpec('NIS', kind: InputKind.number),
                    InputSpec('Tanggal Lahir', kind: InputKind.date),
                    InputSpec('Alamat', kind: InputKind.multiline),
                    InputSpec('Password', kind: InputKind.password),
                  ],
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Tambah Data'), findsOneWidget);
    final dateField = find.widgetWithText(TextFormField, 'Tanggal Lahir');
    expect(dateField, findsOneWidget);
    await tester.tap(dateField);
    await tester.pumpAndSettle();
    expect(find.byType(CalendarDatePicker), findsOneWidget);
  });

  testWidgets('seluruh route admin memakai halaman database tanpa crash', (
    tester,
  ) async {
    usePhoneSize(tester, const Size(320, 700));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final repository = fakeRepository();

    for (final pageId in AdminPageId.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.15)),
            child: child!,
          ),
          home: Scaffold(
            body: AdminPageRouter(
              pageId: pageId,
              role: AppRole.superuser,
              repository: repository,
              onNavigate: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'Route ${pageId.name} tidak boleh error.',
      );
    }
  });

  testWidgets('tarik ke bawah menjalankan refresh walau konten pendek', (
    tester,
  ) async {
    var refreshCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: AppPageBackground(
            onRefresh: () async => refreshCount++,
            child: const SizedBox(height: 120, child: Text('Data Supabase')),
          ),
        ),
      ),
    );

    expect(find.byType(RefreshIndicator), findsOneWidget);
    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, 420));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(refreshCount, 1);
  });
}
