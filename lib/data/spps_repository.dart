import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/supabase_config.dart';
import 'spps_models.dart';

class SppsRepository {
  SppsRepository({SupabaseClient? supabase, http.Client? client})
    : _supabase = client == null
          ? (supabase ?? Supabase.instance.client)
          : null,
      _legacyClient = client;

  final SupabaseClient? _supabase;

  // Hanya untuk mempertahankan MockClient pada unit/widget test lama.
  // Runtime aplikasi selalu menggunakan Supabase.
  final http.Client? _legacyClient;
  String? _legacyToken;

  SupabaseClient get _client => _supabase!;

  Future<SppsBootstrapData> fetchBootstrap() async {
    if (_legacyClient != null) {
      final response = await _legacyClient
          .get(Uri.parse('http://localhost/smptq/mobile_api/bootstrap'))
          .timeout(const Duration(seconds: 8));
      final data = _decodeLegacy(response);
      return SppsBootstrapData.fromJson(Map<String, dynamic>.from(data as Map));
    }

    final data = await _online(_client.rpc('get_bootstrap'));
    return SppsBootstrapData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<AdminSession> loginAdmin(String email, String password) async {
    if (_legacyClient != null) {
      final data = await _legacyPost('admin_login', {
        'email': email,
        'password': password,
      });
      _legacyToken = data['token']?.toString();
      return AdminSession.fromJson(
        Map<String, dynamic>.from(data['user'] as Map),
      );
    }

    try {
      final auth = await _online(
        _client.auth.signInWithPassword(
          email: email.trim(),
          password: password,
        ),
      );
      final authUser = auth.user;
      if (authUser == null) {
        throw const ApiException('Login admin gagal.', 401);
      }
      final data = await _online(_client.rpc('get_or_link_current_admin'));
      if (data == null) {
        await _client.auth.signOut();
        throw const ApiException(
          'Akun Auth belum terhubung dengan profil admin.',
          403,
        );
      }
      return AdminSession.fromJson(Map<String, dynamic>.from(data as Map));
    } on AuthException catch (error) {
      throw ApiException(error.message, 401);
    }
  }

  Future<StudentSession> loginStudent(String nis, String password) async {
    if (_legacyClient != null) {
      final data = await _legacyPost('student_login', {
        'nis': nis,
        'password': password,
      });
      _legacyToken = data['token']?.toString();
      return StudentSession(
        student: StudentRecord.fromJson(
          Map<String, dynamic>.from(data['student'] as Map),
        ),
      );
    }

    try {
      final normalizedNis = nis.trim().replaceAll(
        RegExp(r'[^a-zA-Z0-9._-]'),
        '',
      );
      AuthResponse auth;
      try {
        auth = await _online(
          _client.auth.signInWithPassword(
            email: '$normalizedNis@${SupabaseConfig.studentEmailDomain}',
            password: password,
          ),
        );
      } on AuthException catch (primaryError) {
        if (SupabaseConfig.legacyStudentEmailDomain ==
            SupabaseConfig.studentEmailDomain) {
          rethrow;
        }
        try {
          auth = await _online(
            _client.auth.signInWithPassword(
              email:
                  '$normalizedNis@${SupabaseConfig.legacyStudentEmailDomain}',
              password: password,
            ),
          );
        } on AuthException {
          throw primaryError;
        }
      }
      final authUser = auth.user;
      if (authUser == null) {
        throw const ApiException('Login siswa gagal.', 401);
      }
      final data = await _online(
        _client.rpc(
          'get_current_student',
          params: {'p_auth_user_id': authUser.id},
        ),
      );
      if (data == null) {
        await _client.auth.signOut();
        throw const ApiException(
          'Akun Auth belum terhubung dengan data siswa.',
          403,
        );
      }
      return StudentSession(
        student: StudentRecord.fromJson(Map<String, dynamic>.from(data as Map)),
      );
    } on AuthException catch (error) {
      throw ApiException(error.message, 401);
    }
  }

  Future<List<StudentRecord>> fetchStudents() async {
    if (_legacyClient != null) {
      return _studentList(await _legacyGet('students'));
    }
    return _studentList(await _online(_client.rpc('get_students')));
  }

  Future<StudentRecord> fetchStudent(int id) async {
    if (_legacyClient != null) {
      final data = await _legacyGet('student_detail/$id');
      return StudentRecord.fromJson(Map<String, dynamic>.from(data as Map));
    }
    final data = await _online(
      _client.rpc('get_student_detail', params: {'p_student_id': id}),
    );
    if (data == null) {
      throw const ApiException('Siswa tidak ditemukan.', 404);
    }
    return StudentRecord.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<StudentRecord> saveStudent(
    StudentRecord student, {
    String? password,
  }) async {
    if (_legacyClient != null) {
      final path = student.id == 0
          ? 'student_save'
          : 'student_save/${student.id}';
      final data = await _legacyPost(
        path,
        student.toApiJson(password: password),
      );
      return StudentRecord.fromJson(Map<String, dynamic>.from(data));
    }

    final response = await _invokeFunction('admin-student', {
      'action': student.id == 0 ? 'create' : 'update',
      'student_id': student.id == 0 ? null : student.id,
      'student': student.toApiJson(password: password),
    });
    final payload = Map<String, dynamic>.from(response.data as Map);
    if (response.status < 200 || response.status >= 300) {
      throw ApiException(
        payload['message']?.toString() ?? 'Data siswa gagal disimpan.',
        response.status,
      );
    }
    return StudentRecord.fromJson(
      Map<String, dynamic>.from(payload['data'] as Map),
    );
  }

  Future<StudentRecord> updateStudentProfile(
    int id,
    Map<String, dynamic> values,
  ) async {
    if (_legacyClient != null) {
      final data = await _legacyPost('student_profile/$id', values);
      return StudentRecord.fromJson(Map<String, dynamic>.from(data));
    }
    final data = await _online(
      _client.rpc(
        'update_student_profile',
        params: {'p_student_id': id, 'p_values': values},
      ),
    );
    return StudentRecord.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<void> resetStudentPassword(int id, String password) async {
    if (_legacyClient != null) {
      await _legacyPost('student_reset_password/$id', {'password': password});
      return;
    }
    await _invokeAdminStudent({
      'action': 'reset_password',
      'student_id': id,
      'password': password,
    });
  }

  Future<void> deleteStudent(int id) async {
    if (_legacyClient != null) {
      await _legacyPost('student_delete/$id', const {});
      return;
    }
    await _invokeAdminStudent({'action': 'delete', 'student_id': id});
  }

  Future<int> deleteStudents(List<int> ids) async {
    final uniqueIds = ids.where((id) => id > 0).toSet().toList();
    if (uniqueIds.isEmpty) return 0;
    if (_legacyClient != null) {
      for (final id in uniqueIds) {
        await _legacyPost('student_delete/$id', const {});
      }
      return uniqueIds.length;
    }
    final payload = await _invokeAdminStudent({
      'action': 'bulk_delete',
      'student_ids': uniqueIds,
    });
    final data = payload['data'];
    return data is Map
        ? int.tryParse(data['deleted']?.toString() ?? '') ?? 0
        : uniqueIds.length;
  }

  Future<StudentBillingData> fetchStudentBilling(int id) async {
    if (_legacyClient != null) {
      final data = await _legacyGet('student_billing/$id');
      return StudentBillingData.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
    }
    final data = await _online(
      _client.rpc('get_student_billing', params: {'p_student_id': id}),
    );
    return StudentBillingData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<DummyPaymentSession> createDummyStudentPayment({
    required String billingType,
    required int billingId,
    required String bankCode,
  }) async {
    if (_legacyClient != null) {
      return DummyPaymentSession(
        sessionId: 'test-$billingType-$billingId',
        billingType: billingType,
        billingId: billingId,
        bankCode: bankCode,
        vaNumber: '8881000000010001',
        amount: 1,
        status: 'PENDING',
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
      );
    }
    try {
      final data = await _online(
        _client.rpc(
          'student_create_dummy_payment',
          params: {
            'p_billing_type': billingType,
            'p_billing_id': billingId,
            'p_bank_code': bankCode,
          },
        ),
      );
      return DummyPaymentSession.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<DummyPaymentResult> completeDummyStudentPayment(
    String sessionId,
  ) async {
    if (_legacyClient != null) {
      return DummyPaymentResult(
        sessionId: sessionId,
        status: 'PAID',
        receiptNumber: 'SIMULASI-TEST',
        amount: 1,
      );
    }
    try {
      final data = await _online(
        _client.rpc(
          'student_complete_dummy_payment',
          params: {'p_session_id': sessionId},
        ),
      );
      return DummyPaymentResult.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<StudentBillingData> fetchPublicBilling(String nis) async {
    if (_legacyClient != null) {
      final response = await _legacyClient
          .get(
            Uri.parse(
              'http://localhost/smptq/mobile_api/public_billing',
            ).replace(queryParameters: {'nis': nis}),
            headers: const {'Accept': 'application/json'},
          )
          .timeout(const Duration(seconds: 8));
      final data = _decodeLegacy(response);
      return StudentBillingData.fromJson(
        Map<String, dynamic>.from(data as Map),
      );
    }
    final data = await _online(
      _client.rpc('get_public_billing', params: {'p_nis': nis.trim()}),
    );
    if (data == null) {
      throw const ApiException('Siswa tidak ditemukan.', 404);
    }
    return StudentBillingData.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<Map<String, dynamic>> fetchAdminResource(
    String resource, {
    Map<String, dynamic> filters = const {},
  }) async {
    if (_legacyClient != null) return <String, dynamic>{};
    try {
      final data = await _online(
        _client.rpc(
          'admin_get_resource',
          params: {'p_resource': resource, 'p_filters': filters},
        ),
      );
      return Map<String, dynamic>.from(data as Map? ?? const {});
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<Map<String, dynamic>> fetchAdminFinancialHistory({
    required String startDate,
    required String endDate,
  }) async {
    if (_legacyClient != null) {
      return fetchAdminResource(
        'financial_report',
        filters: {'start_date': startDate, 'end_date': endDate},
      );
    }
    try {
      final data = await _online(
        _client.rpc(
          'admin_financial_history',
          params: {'p_start_date': startDate, 'p_end_date': endDate},
        ),
      );
      return Map<String, dynamic>.from(data as Map? ?? const {});
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<int?> fetchAdminActiveStudentCount() async {
    if (_legacyClient != null) return null;
    try {
      final data = await _online(_client.rpc('admin_active_student_count'));
      return int.tryParse(data?.toString() ?? '') ?? 0;
    } on PostgrestException catch (error) {
      final functionUnavailable =
          error.code == 'PGRST202' ||
          error.message.toLowerCase().contains('admin_active_student_count');
      if (functionUnavailable) return null;
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<Map<String, dynamic>?> fetchAdminStudentCounts() async {
    if (_legacyClient != null) return null;
    try {
      final data = await _online(_client.rpc('admin_student_counts'));
      return Map<String, dynamic>.from(data as Map? ?? const {});
    } on PostgrestException catch (error) {
      final functionUnavailable =
          error.code == 'PGRST202' ||
          error.message.toLowerCase().contains('admin_student_counts');
      if (functionUnavailable) return null;
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<Map<String, dynamic>> mutateAdmin(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    if (_legacyClient != null) return <String, dynamic>{'ok': true};
    try {
      final data = await _online(
        _client.rpc(
          'admin_mutate',
          params: {'p_action': action, 'p_payload': payload},
        ),
      );
      return Map<String, dynamic>.from(data as Map? ?? const {});
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<int> bulkDeleteAdmin(
    String resource,
    List<int> ids, {
    List<Map<String, dynamic>> items = const [],
  }) async {
    final uniqueIds = ids.where((id) => id > 0).toSet().toList();
    if (uniqueIds.isEmpty && items.isEmpty) return 0;
    if (_legacyClient != null) return uniqueIds.length + items.length;
    try {
      final data = await _online(
        _client.rpc(
          'admin_bulk_delete',
          params: {
            'p_resource': resource,
            'p_payload': {
              'ids': uniqueIds,
              if (items.isNotEmpty) 'items': items,
            },
          },
        ),
      );
      final result = Map<String, dynamic>.from(data as Map? ?? const {});
      return int.tryParse(result['deleted']?.toString() ?? '') ?? 0;
    } on PostgrestException catch (error) {
      throw ApiException(error.message, int.tryParse(error.code ?? '') ?? 400);
    }
  }

  Future<Map<String, dynamic>> invokeAdminOperation(
    String action, {
    Map<String, dynamic> payload = const {},
  }) async {
    if (_legacyClient != null) return <String, dynamic>{};
    final response = await _invokeFunction('admin-operations', {
      'action': action,
      ...payload,
    });
    final body = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : const <String, dynamic>{};
    if (response.status < 200 || response.status >= 300) {
      throw ApiException(
        body['message']?.toString() ?? 'Operasi database gagal.',
        response.status,
      );
    }
    final data = body['data'];
    return data is Map
        ? Map<String, dynamic>.from(data)
        : <String, dynamic>{'value': data};
  }

  Future<Map<String, dynamic>> importStudents(
    List<Map<String, dynamic>> items,
  ) => invokeAdminOperation('import_students', payload: {'items': items});

  Future<Map<String, dynamic>> createDatabaseBackup() =>
      invokeAdminOperation('backup');

  Future<void> changeCurrentPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    if (_legacyClient != null) return;
    final email = _client.auth.currentUser?.email;
    if (email == null || email.isEmpty) {
      throw const ApiException('Sesi login tidak ditemukan.', 401);
    }
    try {
      await _online(
        _client.auth.signInWithPassword(email: email, password: oldPassword),
      );
      await _online(
        _client.auth.updateUser(UserAttributes(password: newPassword)),
      );
    } on AuthException catch (error) {
      throw ApiException(error.message, 401);
    }
  }

  void clearSession() {
    _legacyToken = null;
    if (_supabase != null) {
      _client.auth.signOut();
    }
  }

  Future<Map<String, dynamic>> _invokeAdminStudent(
    Map<String, dynamic> body,
  ) async {
    final response = await _invokeFunction('admin-student', body);
    final payload = response.data is Map
        ? Map<String, dynamic>.from(response.data as Map)
        : const <String, dynamic>{};
    if (response.status < 200 || response.status >= 300) {
      throw ApiException(
        payload['message']?.toString() ?? 'Permintaan admin gagal.',
        response.status,
      );
    }
    return payload;
  }

  Future<FunctionResponse> _invokeFunction(
    String name,
    Map<String, dynamic> body,
  ) async {
    try {
      return await _online(_client.functions.invoke(name, body: body));
    } on FunctionException catch (error) {
      final details = error.details;
      final message = details is Map
          ? details['message']?.toString()
          : details?.toString();
      throw ApiException(
        message?.trim().isNotEmpty == true
            ? message!
            : error.reasonPhrase ?? 'Operasi database gagal.',
        error.status,
      );
    }
  }

  Future<T> _online<T>(Future<T> request) async {
    try {
      return await request.timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ApiException(
        'Koneksi ke Supabase terlalu lama. Periksa internet lalu coba lagi.',
        408,
      );
    }
  }

  List<StudentRecord> _studentList(dynamic data) {
    return (data as List<dynamic>)
        .map(
          (item) =>
              StudentRecord.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Map<String, String> get _legacyHeaders => {
    'Content-Type': 'application/json',
    if (_legacyToken != null) 'Authorization': 'Bearer $_legacyToken',
  };

  Future<dynamic> _legacyGet(String path) async {
    final response = await _legacyClient!
        .get(
          Uri.parse('http://localhost/smptq/mobile_api/$path'),
          headers: _legacyHeaders,
        )
        .timeout(const Duration(seconds: 8));
    return _decodeLegacy(response);
  }

  Future<Map<String, dynamic>> _legacyPost(
    String path,
    Map<String, dynamic> body,
  ) async {
    final response = await _legacyClient!
        .post(
          Uri.parse('http://localhost/smptq/mobile_api/$path'),
          headers: _legacyHeaders,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 8));
    return Map<String, dynamic>.from(_decodeLegacy(response) as Map);
  }

  dynamic _decodeLegacy(http.Response response) {
    Map<String, dynamic>? decoded;
    try {
      decoded = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    } catch (_) {
      throw ApiException(
        'Respons server tidak valid (HTTP ${response.statusCode}).',
        response.statusCode,
      );
    }
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] != true) {
      throw ApiException(
        decoded['message']?.toString() ??
            'Permintaan gagal (HTTP ${response.statusCode}).',
        response.statusCode,
      );
    }
    return decoded['data'];
  }

  void close() => _legacyClient?.close();
}

class ApiException implements Exception {
  const ApiException(this.message, this.statusCode);

  final String message;
  final int statusCode;

  @override
  String toString() => message;
}
