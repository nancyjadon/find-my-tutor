import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart';
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tutor/profile_store.dart';

const _teacher = TeacherRecord(
  name: 'Alex Morgan',
  area: 'Lashkar, Gwalior',
  subjects: 'Guitar',
  classes: 'Adult learners',
  languages: 'Hindi',
  teachingPreferences: ['Online classes', 'Online demo'],
  monthlyFee: 5500,
  currency: 'INR',
  experienceYears: 12,
  bio: '',
  qualification: 'B.Com',
  achievements: '',
  latitude: 26.218287,
  longitude: 78.182831,
);

void main() {
  late List<Request> requests;
  late int users;
  late Response Function(Request request) database;

  String part(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');

  SupabaseProfileStore storeWithFakeServer() {
    final client = SupabaseClient(
      'https://example.supabase.co',
      'sb_publishable_test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        requests.add(request);
        if (request.url.path == '/auth/v1/signup') {
          users++;
          final expiry = DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600;
          final token =
              '${part({'alg': 'HS256'})}.${part({'exp': expiry})}.c2ln';
          return Response(
            jsonEncode({
              'access_token': token,
              'token_type': 'bearer',
              'expires_in': 3600,
              'refresh_token': 'refresh-$users',
              'user': {
                'id': 'user-$users',
                'aud': 'authenticated',
                'app_metadata': <String, Object?>{},
                'user_metadata': <String, Object?>{},
                'created_at': '2026-12-31T00:00:00Z',
                'is_anonymous': true,
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
            request: request,
          );
        }
        if (request.url.path == '/auth/v1/logout') {
          return Response('', 204, request: request);
        }
        return database(request);
      }),
    );
    addTearDown(client.dispose);
    return SupabaseProfileStore(() async => client);
  }

  setUp(() {
    requests = [];
    users = 0;
    database = (request) => Response('', 204, request: request);
  });

  Iterable<Request> to(String path) =>
      requests.where((request) => request.url.path == path);

  test('a teacher is saved with contacts apart and a rounded location',
      () async {
    final id = await storeWithFakeServer().saveTeacher(
      _teacher,
      const PrivateContact(
        phone: '+91 9876543210',
        country: 'IN',
        email: 'alex@example.com',
        address: '12 Test Street, 474001',
      ),
    );

    expect(id, 'user-1');
    final request = to('/rest/v1/rpc/save_teacher').single;
    expect(request.headers['Authorization'], startsWith('Bearer ey'));
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    final profile = body['profile'] as Map<String, dynamic>;
    expect(profile['latitude'], 26.22);
    expect(profile['longitude'], 78.18);
    expect(profile['monthly_fee'], 5500);
    expect(profile['teaching_preferences'], ['Online classes', 'Online demo']);
    expect(jsonEncode(profile), isNot(contains('9876543210')));
    expect(jsonEncode(profile), isNot(contains('alex@example.com')));
    expect(body['contact'], {
      'email': 'alex@example.com',
      'phone': '+91 9876543210',
      'country': 'IN',
      'address': '12 Test Street, 474001',
    });
    expect(profile['area'], 'Lashkar, Gwalior');
    expect(jsonEncode(profile), isNot(contains('Test Street')));
  });

  test('a student is saved, and another person gets a new user', () async {
    final store = storeWithFakeServer();
    Future<void> save() => store.saveStudent(
          name: 'Nina',
          contact: const PrivateContact(phone: '+91 9876543210', country: 'IN'),
          latitude: 26.218287,
          longitude: 78.182831,
        );
    await save();
    await save();
    expect(users, 1);
    await store.forgetUser();
    await save();
    expect(users, 2);

    final rows = [
      for (final request in to('/rest/v1/students')) jsonDecode(request.body),
    ];
    expect(rows.map((row) => (row as Map)['id']), [
      'user-1',
      'user-1',
      'user-2',
    ]);
    expect(rows.first, {
      'id': 'user-1',
      'name': 'Nina',
      'phone': '+91 9876543210',
      'country': 'IN',
      'latitude': 26.22,
      'longitude': 78.18,
    });
  });

  test('a user deleted in Supabase is replaced once', () async {
    database = (request) => users == 1
        ? Response(
            jsonEncode({'code': '23503', 'message': 'missing user'}),
            409,
            headers: {'content-type': 'application/json'},
            request: request,
          )
        : Response('', 204, request: request);
    final id = await storeWithFakeServer().saveTeacher(
      _teacher,
      const PrivateContact(phone: '+91 9876543210', country: 'IN'),
    );
    expect(id, 'user-2');
  });

  test('only approved teachers are asked for', () async {
    database = (request) => Response(
          jsonEncode([
            {
              ..._teacher.toRow(),
              'id': 'teacher-1',
              // Whole numbers arrive without a decimal point.
              'latitude': 26,
              'status': 'approved',
            },
          ]),
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
    final teachers = await storeWithFakeServer().loadTeachers();
    expect(teachers.single.id, 'teacher-1');
    expect(teachers.single.latitude, 26.0);
    expect(teachers.single.teachingPreferences, contains('Online demo'));
    final request = to('/rest/v1/teachers').single;
    expect(request.url.queryParameters['status'], 'eq.approved');
  });

  test('a number is asked for one teacher, and can be locked', () async {
    var phone = 'null';
    database = (request) => Response(
          request.method == 'GET' ? '[{"teacher_id":"teacher-1"}]' : phone,
          200,
          headers: {'content-type': 'application/json'},
          request: request,
        );
    final store = storeWithFakeServer();
    expect(await store.requestDemo('teacher-1'), isNull);
    phone = '{"phone":"+91 9000000001","address":"12 Test Street"}';
    final contact = await store.requestDemo('teacher-1');
    expect(contact?.phone, '+91 9000000001');
    expect(contact?.address, '12 Test Street');
    final request = to('/rest/v1/rpc/request_demo_contact').last;
    expect(jsonDecode(request.body), {'teacher': 'teacher-1'});

    expect(await store.loadPaidDemos(), {'teacher-1'});
    final query = to('/rest/v1/demo_payments').single.url.queryParameters;
    expect(query['status'], 'eq.paid');
  });

  test('secret keys are refused', () {
    String jwt(String role) => 'x.${part({'role': role})}.y';
    expect(SupabaseProfileStore.isSecretKey('sb_secret_abc'), isTrue);
    expect(SupabaseProfileStore.isSecretKey(jwt('service_role')), isTrue);
    expect(SupabaseProfileStore.isSecretKey(jwt('anon')), isFalse);
    expect(SupabaseProfileStore.isSecretKey('sb_publishable_abc'), isFalse);

    expect(SupabaseProfileStore.fromSettings('', ''), isNull);
    expect(
      () => SupabaseProfileStore.fromSettings('https://a.co', 'sb_secret_a'),
      throwsStateError,
    );
    expect(
      () => SupabaseProfileStore.fromSettings('https://a.co', ''),
      throwsStateError,
    );
  });
}
