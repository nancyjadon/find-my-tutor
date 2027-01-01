import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

/// The part of a teacher's profile that students may see.
class TeacherRecord {
  const TeacherRecord({
    required this.name,
    required this.subjects,
    required this.classes,
    required this.languages,
    required this.teachingPreferences,
    required this.monthlyFee,
    required this.currency,
    required this.experienceYears,
    required this.bio,
    required this.qualification,
    required this.achievements,
    required this.latitude,
    required this.longitude,
    this.area = '',
    this.id,
  });

  factory TeacherRecord.fromRow(Map<String, dynamic> row) => TeacherRecord(
        id: row['id'] as String,
        name: row['name'] as String,
        area: row['area'] as String,
        subjects: row['subjects'] as String,
        classes: row['classes'] as String,
        languages: row['languages'] as String,
        teachingPreferences:
            (row['teaching_preferences'] as List).cast<String>(),
        monthlyFee: row['monthly_fee'] as int,
        currency: row['currency'] as String,
        experienceYears: row['experience_years'] as int,
        bio: row['bio'] as String,
        qualification: row['qualification'] as String,
        achievements: row['achievements'] as String,
        latitude: (row['latitude'] as num).toDouble(),
        longitude: (row['longitude'] as num).toDouble(),
      );

  /// Known only once the profile is saved.
  final String? id;
  final String name;

  /// The part of town and city. Empty for teachers from before it was asked.
  final String area;
  final String subjects;
  final String classes;
  final String languages;
  final List<String> teachingPreferences;
  final int monthlyFee;
  final String currency;
  final int experienceYears;
  final String bio;
  final String qualification;
  final String achievements;
  final double latitude;
  final double longitude;

  Map<String, Object?> toRow() => {
        'name': name,
        'area': area,
        'subjects': subjects,
        'classes': classes,
        'languages': languages,
        'teaching_preferences': teachingPreferences,
        'monthly_fee': monthlyFee,
        'currency': currency,
        'experience_years': experienceYears,
        'bio': bio,
        'qualification': qualification,
        'achievements': achievements,
        'latitude': approximate(latitude),
        'longitude': approximate(longitude),
      };
}

/// How to reach someone. Other users never see it, except a teacher's phone and
/// address, which a student sees once the demo fee is paid.
class PrivateContact {
  const PrivateContact({
    required this.phone,
    required this.country,
    this.email,
    this.address,
  });

  final String phone;
  final String country;

  /// Only teachers give an email address.
  final String? email;

  /// Only teachers give a home address.
  final String? address;
}

/// What a student gets about a teacher once the demo fee is paid.
class TeacherContact {
  const TeacherContact({required this.phone, required this.address});

  final String phone;

  /// Empty for teachers from before it was asked.
  final String address;
}

/// Rounds a coordinate to about 1 km, so an exact place never leaves the phone.
double approximate(double coordinate) =>
    (coordinate * 100).roundToDouble() / 100;

/// Keeps the profiles that people register.
abstract interface class ProfileStore {
  /// Saves the teacher who uses this device and returns the profile's id.
  Future<String> saveTeacher(TeacherRecord teacher, PrivateContact contact);

  Future<void> saveStudent({
    required String name,
    required PrivateContact contact,
    required double latitude,
    required double longitude,
  });

  /// The approved teachers.
  Future<List<TeacherRecord>> loadTeachers();

  /// Asks for a demo with a teacher, after the student paid the demo fee.
  ///
  /// Returns the teacher's mobile number and address once the payment is
  /// confirmed in the database, and null until then. Asking again is safe.
  Future<TeacherContact?> requestDemo(String teacherId);

  /// The ids of the teachers whose demo fee this student has paid.
  Future<Set<String>> loadPaidDemos();

  /// Lets another person register on this device without replacing the last one.
  Future<void> forgetUser();
}

/// Saves profiles in the tables that `supabase/schema.sql` creates.
///
/// Each device signs in without a password, so that the database can keep
/// everyone's private details apart. It does not prove who the person is.
class SupabaseProfileStore implements ProfileStore {
  SupabaseProfileStore(this._connect);

  /// Returns null when the project's address and key are not filled in.
  static SupabaseProfileStore? fromSettings(String url, String key) {
    if (url.isEmpty && key.isEmpty) return null;
    if (url.isEmpty || key.isEmpty) {
      throw StateError('Fill in both values in supabase_config.json.');
    }
    if (isSecretKey(key)) {
      throw StateError(
        'supabase_config.json has a secret key. Use the publishable key, and '
        'replace the secret key in Supabase.',
      );
    }
    return SupabaseProfileStore(() async {
      final supabase = await Supabase.initialize(
        url: url,
        publishableKey: key,
        authOptions: const FlutterAuthClientOptions(detectSessionInUri: false),
      );
      return supabase.client;
    });
  }

  /// Whether [key] would give everyone who has the app full access.
  static bool isSecretKey(String key) {
    if (key.startsWith('sb_secret_')) return true;
    final parts = key.split('.');
    if (parts.length != 3) return false;
    try {
      final payload = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return payload is Map && payload['role'] == 'service_role';
    } on FormatException {
      return false;
    }
  }

  static const _timeout = Duration(seconds: 25);

  /// Postgres: the signed-in user no longer exists.
  static const _missingUser = '23503';

  final Future<SupabaseClient> Function() _connect;
  SupabaseClient? _client;

  Future<SupabaseClient> _connected() async => _client ??= await _connect();

  Future<T> _asUser<T>(
    Future<T> Function(SupabaseClient client, String userId) action,
  ) {
    Future<T> run() async {
      final client = await _connected();
      if (client.auth.currentSession == null) {
        await client.auth.signInAnonymously();
      }
      return action(client, client.auth.currentUser!.id);
    }

    return () async {
      try {
        return await run();
      } on PostgrestException catch (error) {
        if (error.code != _missingUser) rethrow;
        // The user was deleted in Supabase, so start with a new one.
        await forgetUser();
        return run();
      }
    }()
        .timeout(_timeout);
  }

  @override
  Future<String> saveTeacher(TeacherRecord teacher, PrivateContact contact) {
    return _asUser((client, userId) async {
      await client.rpc<void>(
        'save_teacher',
        params: {
          'profile': teacher.toRow(),
          'contact': {
            'email': contact.email,
            'phone': contact.phone,
            'country': contact.country,
            'address': contact.address,
          },
        },
      );
      return userId;
    });
  }

  @override
  Future<void> saveStudent({
    required String name,
    required PrivateContact contact,
    required double latitude,
    required double longitude,
  }) {
    return _asUser((client, userId) async {
      await client.from('students').upsert({
        'id': userId,
        'name': name,
        'phone': contact.phone,
        'country': contact.country,
        'latitude': approximate(latitude),
        'longitude': approximate(longitude),
      });
    });
  }

  @override
  Future<List<TeacherRecord>> loadTeachers() {
    return _asUser((client, _) async {
      final rows = await client
          .from('teachers')
          .select()
          .eq('status', 'approved')
          .order('created_at', ascending: false)
          .limit(500);
      return rows.map(TeacherRecord.fromRow).toList();
    });
  }

  @override
  Future<TeacherContact?> requestDemo(String teacherId) {
    return _asUser((client, _) async {
      final contact = await client.rpc<Map<String, dynamic>?>(
        'request_demo_contact',
        params: {'teacher': teacherId},
      );
      if (contact == null) return null;
      return TeacherContact(
        phone: contact['phone'] as String,
        address: contact['address'] as String,
      );
    });
  }

  @override
  Future<Set<String>> loadPaidDemos() {
    return _asUser((client, _) async {
      final rows = await client
          .from('demo_payments')
          .select('teacher_id')
          .eq('status', 'paid');
      return {for (final row in rows) row['teacher_id'] as String};
    });
  }

  @override
  Future<void> forgetUser() async {
    // Nothing was saved from this visit if there is no connection yet, but an
    // earlier visit can have left its user on the device.
    final client = await _connected();
    if (client.auth.currentSession == null) return;
    await client.auth.signOut(scope: SignOutScope.local);
  }
}
