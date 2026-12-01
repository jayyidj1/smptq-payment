import '../data/spps_models.dart';

/// Runtime cache for the non-sensitive bootstrap returned by Supabase.
///
/// The application waits for [applyBootstrap] before opening database-backed
/// pages.  Only branding has a local fallback so the login screen still has a
/// name while connectivity errors are shown.
class AppData {
  const AppData._();

  static String schoolName = 'YPS MIFTAHUL FALAH DISKI';
  static String schoolLevel = 'SMP/MTS';
  static String activePeriod = '';
  static String schoolAddress = '';
  static String schoolPhone = '';
  static String schoolDistrict = '';
  static String schoolCity = '';
  static int? activePeriodId;

  static String get applicationName => 'Portal Pembayaran ($schoolName)';

  static const logoAsset = 'asset/images/icon/logo.png';

  static List<String> classes = <String>[];
  static Map<int, String> classOptions = <int, String>{};
  static Map<int, String> periodOptions = <int, String>{};
  static List<List<String>> periods = <List<String>>[];
  static List<List<String>> positions = <List<String>>[];
  static List<List<String>> paymentTypes = <List<String>>[];
  static List<Map<String, String>> announcements = <Map<String, String>>[];
  static List<String> months = <String>[];

  static void applyBootstrap(SppsBootstrapData data) {
    schoolName = data.school.name.isEmpty ? schoolName : data.school.name;
    schoolLevel = data.school.levelLabel;
    activePeriod = data.activePeriod?.label ?? '';
    activePeriodId = data.activePeriod?.id;
    schoolAddress = data.school.address;
    schoolPhone = data.school.phone;
    schoolDistrict = data.school.district;
    schoolCity = data.school.city;
    classes = data.classes.map((item) => item.name).toList();
    classOptions = {for (final item in data.classes) item.id: item.name};
    periodOptions = {for (final item in data.periods) item.id: item.label};
    months = data.months.map((item) => item.name).toList();
    periods = data.periods
        .map(
          (item) => [
            item.start.toString(),
            item.end.toString(),
            item.isActive ? 'Aktif' : 'Nonaktif',
          ],
        )
        .toList();
    positions = data.positions
        .map((item) => [item.name, item.description])
        .toList();
    paymentTypes = data.payments
        .map(
          (item) => [
            item.positionName,
            '${item.positionName} ${item.periodLabel}',
            item.periodLabel,
            item.typeLabel,
          ],
        )
        .toList();
    announcements = data.information
        .map(
          (item) => {
            'title': item.title,
            'description': item.plainDescription,
            'status': 'Published',
          },
        )
        .toList();
  }
}
