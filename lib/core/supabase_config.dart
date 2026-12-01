class SupabaseConfig {
  const SupabaseConfig._();

  static const url = String.fromEnvironment('SUPABASE_URL');

  static const publishableKey = String.fromEnvironment(
    'SUPABASE_PUBLISHABLE_KEY',
  );

  static bool get isConfigured =>
      url.trim().isNotEmpty && publishableKey.trim().isNotEmpty;

  static const studentEmailDomain = String.fromEnvironment(
    'SUPABASE_STUDENT_EMAIL_DOMAIN',
    defaultValue: 'student.yps-miftahul-falah-diski.id',
  );

  // Compatibility for student accounts created before the school rebrand.
  static const legacyStudentEmailDomain = String.fromEnvironment(
    'SUPABASE_LEGACY_STUDENT_EMAIL_DOMAIN',
    defaultValue: 'student.smp-tq-al-ikhlas.id',
  );
}
