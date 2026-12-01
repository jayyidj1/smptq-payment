class SchoolSettings {
  const SchoolSettings({
    required this.name,
    required this.address,
    required this.phone,
    required this.district,
    required this.city,
    required this.logo,
    required this.level,
  });

  factory SchoolSettings.fromJson(Map<String, dynamic> json) {
    return SchoolSettings(
      name: json['name']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      phone: json['phone']?.toString() ?? '',
      district: json['district']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      logo: json['logo']?.toString() ?? '',
      level: json['level']?.toString() ?? 'primary',
    );
  }

  final String name;
  final String address;
  final String phone;
  final String district;
  final String city;
  final String logo;
  final String level;

  String get levelLabel => switch (level.toLowerCase()) {
    'senior' => 'SMK/SMA/SMU/MA',
    'junior' => 'SMP/MTS',
    _ => 'SMP/MTS',
  };
}

class SchoolPeriod {
  const SchoolPeriod({
    required this.id,
    required this.start,
    required this.end,
    required this.isActive,
  });

  factory SchoolPeriod.fromJson(Map<String, dynamic> json) => SchoolPeriod(
    id: int.parse(json['period_id'].toString()),
    start: int.parse(json['period_start'].toString()),
    end: int.parse(json['period_end'].toString()),
    isActive: json['period_status'].toString() == '1',
  );

  final int id;
  final int start;
  final int end;
  final bool isActive;

  String get label => '$start/$end';
}

class SchoolClass {
  const SchoolClass({required this.id, required this.name});

  factory SchoolClass.fromJson(Map<String, dynamic> json) => SchoolClass(
    id: int.parse(json['class_id'].toString()),
    name: json['class_name']?.toString() ?? '',
  );

  final int id;
  final String name;
}

class SchoolMonth {
  const SchoolMonth({required this.id, required this.name});

  factory SchoolMonth.fromJson(Map<String, dynamic> json) => SchoolMonth(
    id: int.parse(json['month_id'].toString()),
    name: json['month_name']?.toString() ?? '',
  );

  final int id;
  final String name;
}

class FinancialPosition {
  const FinancialPosition({
    required this.id,
    required this.name,
    required this.description,
  });

  factory FinancialPosition.fromJson(Map<String, dynamic> json) =>
      FinancialPosition(
        id: int.parse(json['pos_id'].toString()),
        name: json['pos_name']?.toString() ?? '',
        description: json['pos_description']?.toString() ?? '',
      );

  final int id;
  final String name;
  final String description;
}

class PaymentTypeData {
  const PaymentTypeData({
    required this.id,
    required this.type,
    required this.positionName,
    required this.periodStart,
    required this.periodEnd,
  });

  factory PaymentTypeData.fromJson(Map<String, dynamic> json) =>
      PaymentTypeData(
        id: int.parse(json['payment_id'].toString()),
        type: json['payment_type']?.toString() ?? '',
        positionName: json['pos_name']?.toString() ?? '',
        periodStart: int.parse(json['period_start'].toString()),
        periodEnd: int.parse(json['period_end'].toString()),
      );

  final int id;
  final String type;
  final String positionName;
  final int periodStart;
  final int periodEnd;

  String get typeLabel => type == 'BEBAS' ? 'Sekali Bayar' : 'Rutin Bulanan';
  String get periodLabel => '$periodStart/$periodEnd';
}

class PublishedInformation {
  const PublishedInformation({
    required this.id,
    required this.title,
    required this.description,
    required this.image,
  });

  factory PublishedInformation.fromJson(Map<String, dynamic> json) =>
      PublishedInformation(
        id: int.parse(json['information_id'].toString()),
        title: json['information_title']?.toString() ?? '',
        description: json['information_desc']?.toString() ?? '',
        image: json['information_img']?.toString() ?? '',
      );

  final int id;
  final String title;
  final String description;
  final String image;

  String get plainDescription {
    final cleaned = description
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll(RegExp(r'\bpesantren\b', caseSensitive: false), '')
        .replaceAllMapped(RegExp(r'\s+([.,!?;:])'), (match) => match[1]!)
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
    return cleaned;
  }
}

class SppsBootstrapData {
  const SppsBootstrapData({
    required this.school,
    required this.periods,
    required this.classes,
    required this.months,
    required this.positions,
    required this.payments,
    required this.information,
  });

  factory SppsBootstrapData.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> maps(String key) =>
        (json[key] as List<dynamic>? ?? const [])
            .map((item) => Map<String, dynamic>.from(item as Map))
            .toList();

    return SppsBootstrapData(
      school: SchoolSettings.fromJson(
        Map<String, dynamic>.from(json['school'] as Map? ?? const {}),
      ),
      periods: maps('periods').map(SchoolPeriod.fromJson).toList(),
      classes: maps('classes').map(SchoolClass.fromJson).toList(),
      months: maps('months').map(SchoolMonth.fromJson).toList(),
      positions: maps('positions').map(FinancialPosition.fromJson).toList(),
      payments: maps('payments').map(PaymentTypeData.fromJson).toList(),
      information: maps(
        'information',
      ).map(PublishedInformation.fromJson).toList(),
    );
  }

  final SchoolSettings school;
  final List<SchoolPeriod> periods;
  final List<SchoolClass> classes;
  final List<SchoolMonth> months;
  final List<FinancialPosition> positions;
  final List<PaymentTypeData> payments;
  final List<PublishedInformation> information;

  SchoolPeriod? get activePeriod {
    for (final period in periods) {
      if (period.isActive) return period;
    }
    return periods.isEmpty ? null : periods.first;
  }
}

int _jsonInt(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
double _jsonDouble(dynamic value) =>
    double.tryParse(value?.toString() ?? '') ?? 0;
bool _jsonBool(dynamic value) =>
    value == true ||
    value?.toString().toLowerCase() == 'true' ||
    value?.toString() == '1';

class AdminSession {
  const AdminSession({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  factory AdminSession.fromJson(Map<String, dynamic> json) => AdminSession(
    id: _jsonInt(json['user_id']),
    name: json['user_full_name']?.toString() ?? '',
    email: json['user_email']?.toString() ?? '',
    role: json['role_name']?.toString() ?? 'USER',
  );

  final int id;
  final String name;
  final String email;
  final String role;
}

class StudentRecord {
  const StudentRecord({
    required this.id,
    required this.nis,
    required this.nisn,
    required this.fullName,
    required this.gender,
    required this.bornPlace,
    required this.bornDate,
    required this.image,
    required this.phone,
    required this.hobby,
    required this.address,
    required this.motherName,
    required this.fatherName,
    required this.parentPhone,
    required this.classId,
    required this.className,
    required this.majorsId,
    required this.majorsName,
    required this.isActive,
  });

  factory StudentRecord.fromJson(Map<String, dynamic> json) => StudentRecord(
    id: _jsonInt(json['student_id']),
    nis: json['student_nis']?.toString() ?? '',
    nisn: json['student_nisn']?.toString() ?? '',
    fullName: json['student_full_name']?.toString() ?? '',
    gender: json['student_gender']?.toString() ?? '',
    bornPlace: json['student_born_place']?.toString() ?? '',
    bornDate: json['student_born_date']?.toString() ?? '',
    image: json['student_img']?.toString() ?? '',
    phone: json['student_phone']?.toString() ?? '',
    hobby: json['student_hobby']?.toString() ?? '',
    address: json['student_address']?.toString() ?? '',
    motherName: json['student_name_of_mother']?.toString() ?? '',
    fatherName: json['student_name_of_father']?.toString() ?? '',
    parentPhone: json['student_parent_phone']?.toString() ?? '',
    classId: _jsonInt(json['class_class_id']),
    className: json['class_name']?.toString() ?? '-',
    majorsId: _jsonInt(json['majors_majors_id']),
    majorsName: json['majors_name']?.toString() ?? '',
    isActive: json['student_status']?.toString() == '1',
  );

  final int id;
  final String nis;
  final String nisn;
  final String fullName;
  final String gender;
  final String bornPlace;
  final String bornDate;
  final String image;
  final String phone;
  final String hobby;
  final String address;
  final String motherName;
  final String fatherName;
  final String parentPhone;
  final int classId;
  final String className;
  final int majorsId;
  final String majorsName;
  final bool isActive;

  String get genderLabel => gender == 'P' ? 'Perempuan' : 'Laki-laki';
  String get statusLabel => isActive ? 'Aktif' : 'Nonaktif';

  Map<String, dynamic> toApiJson({String? password}) => {
    'nis': nis,
    'nisn': nisn,
    'full_name': fullName,
    'gender': gender,
    'born_place': bornPlace,
    'born_date': bornDate,
    'phone': phone,
    'hobby': hobby,
    'address': address,
    'mother_name': motherName,
    'father_name': fatherName,
    'parent_phone': parentPhone,
    'class_id': classId,
    'majors_id': majorsId == 0 ? null : majorsId,
    'status': isActive ? 1 : 0,
    'password': ?password,
  };
}

class StudentSession {
  const StudentSession({required this.student});

  final StudentRecord student;
}

class MonthlyBillRecord {
  const MonthlyBillRecord({
    required this.id,
    required this.name,
    required this.month,
    required this.period,
    required this.amount,
    required this.isPaid,
    required this.isUpcoming,
    required this.isRequired,
    required this.paymentNumber,
    required this.paymentDate,
  });

  factory MonthlyBillRecord.fromJson(Map<String, dynamic> json) =>
      MonthlyBillRecord(
        id: _jsonInt(json['bulan_id']),
        name: json['pos_name']?.toString() ?? 'Pembayaran Rutin Bulanan',
        month: json['month_name']?.toString() ?? '-',
        period: '${json['period_start'] ?? '-'}/${json['period_end'] ?? '-'}',
        amount: _jsonDouble(json['bulan_bill']),
        isPaid: json['bulan_status']?.toString() == '1',
        isUpcoming: _jsonBool(json['is_upcoming']),
        isRequired: json.containsKey('is_required')
            ? _jsonBool(json['is_required'])
            : true,
        paymentNumber: json['bulan_number_pay']?.toString() ?? '',
        paymentDate: json['bulan_date_pay']?.toString() ?? '',
      );

  final int id;
  final String name;
  final String month;
  final String period;
  final double amount;
  final bool isPaid;
  final bool isUpcoming;
  final bool isRequired;
  final String paymentNumber;
  final String paymentDate;

  String get frequencyLabel => 'Rutin Bulanan';
  String get statusLabel {
    if (isPaid) return 'Lunas';
    if (isUpcoming) return 'Akan datang';
    return 'Belum Lunas';
  }
}

class FreeBillRecord {
  const FreeBillRecord({
    required this.id,
    required this.name,
    required this.period,
    required this.amount,
    required this.paid,
    required this.isRequired,
  });

  factory FreeBillRecord.fromJson(Map<String, dynamic> json) => FreeBillRecord(
    id: _jsonInt(json['bebas_id']),
    name: json['pos_name']?.toString() ?? 'Pembayaran Sekali Bayar',
    period: '${json['period_start'] ?? '-'}/${json['period_end'] ?? '-'}',
    amount: _jsonDouble(json['bebas_bill']),
    paid: _jsonDouble(json['bebas_total_pay']),
    isRequired: json.containsKey('is_required')
        ? _jsonBool(json['is_required'])
        : true,
  );

  final int id;
  final String name;
  final String period;
  final double amount;
  final double paid;
  final bool isRequired;
  double get remaining => (amount - paid).clamp(0, double.infinity);
  bool get isPaid => remaining <= 0;
  String get frequencyLabel => 'Sekali Bayar';
  String get statusLabel => isPaid ? 'Lunas' : 'Belum Lunas';
}

class DummyPaymentSession {
  const DummyPaymentSession({
    required this.sessionId,
    required this.billingType,
    required this.billingId,
    required this.bankCode,
    required this.vaNumber,
    required this.amount,
    required this.status,
    required this.expiresAt,
  });

  factory DummyPaymentSession.fromJson(Map<String, dynamic> json) {
    return DummyPaymentSession(
      sessionId: json['session_id']?.toString() ?? '',
      billingType: json['billing_type']?.toString() ?? '',
      billingId: _jsonInt(json['billing_id']),
      bankCode: json['bank_code']?.toString() ?? '',
      vaNumber: json['va_number']?.toString() ?? '',
      amount: _jsonDouble(json['amount']),
      status: json['status']?.toString() ?? 'PENDING',
      expiresAt:
          DateTime.tryParse(json['expires_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  final String sessionId;
  final String billingType;
  final int billingId;
  final String bankCode;
  final String vaNumber;
  final double amount;
  final String status;
  final DateTime expiresAt;
}

class DummyPaymentResult {
  const DummyPaymentResult({
    required this.sessionId,
    required this.status,
    required this.receiptNumber,
    required this.amount,
  });

  factory DummyPaymentResult.fromJson(Map<String, dynamic> json) {
    return DummyPaymentResult(
      sessionId: json['session_id']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      receiptNumber: json['receipt_number']?.toString() ?? '',
      amount: _jsonDouble(json['amount']),
    );
  }

  final String sessionId;
  final String status;
  final String receiptNumber;
  final double amount;
  bool get isPaid => status == 'PAID';
}

class StudentBillingData {
  const StudentBillingData({
    required this.student,
    required this.monthly,
    required this.free,
    required this.information,
    required this.remainingMonthly,
    required this.remainingFree,
  });

  factory StudentBillingData.fromJson(Map<String, dynamic> json) {
    final summary = Map<String, dynamic>.from(
      json['summary'] as Map? ?? const {},
    );
    return StudentBillingData(
      student: StudentRecord.fromJson(
        Map<String, dynamic>.from(json['student'] as Map? ?? const {}),
      ),
      monthly: (json['monthly'] as List<dynamic>? ?? const [])
          .map(
            (item) => MonthlyBillRecord.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      free: (json['free'] as List<dynamic>? ?? const [])
          .map(
            (item) =>
                FreeBillRecord.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      information: (json['information'] as List<dynamic>? ?? const [])
          .map(
            (item) => PublishedInformation.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
      remainingMonthly: _jsonDouble(summary['remaining_monthly']),
      remainingFree: _jsonDouble(summary['remaining_free']),
    );
  }

  final StudentRecord student;
  final List<MonthlyBillRecord> monthly;
  final List<FreeBillRecord> free;
  final List<PublishedInformation> information;
  final double remainingMonthly;
  final double remainingFree;
}
