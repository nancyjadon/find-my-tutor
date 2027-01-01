import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import 'chat.dart';
import 'city_areas.dart';
import 'classroom.dart';
import 'contact_details.dart';
import 'countries.dart';
import 'draft_store.dart';
import 'intro_video.dart';
import 'languages.dart';
import 'phone_verifier.dart';
import 'profile_store.dart';
import 'subjects.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final draftStore = DeviceDraftStore();
  Map<String, Object?>? draft;
  try {
    draft = kIsWeb
        ? await draftStore.load()
        : await loadDraftOnPhone(
            draftStore,
            ServicesBinding.instance.restorationManager.rootBucket,
          );
  } on Exception {
    // Storage can be blocked, for example in private browsing. The app still
    // works without a saved form.
  }
  runApp(
    TutorApp(
      draftStore: draftStore,
      initialDraft: draft,
      // Filled in by --dart-define-from-file=supabase_config.json.
      profileStore: SupabaseProfileStore.fromSettings(
        const String.fromEnvironment('SUPABASE_URL'),
        const String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
      ),
    ),
  );
}

const _ink = Color(0xFF262C2B);
const _muted = Color(0xFF5C645F);
const _errorColor = Color(0xFFB0462F);
const _paper = Color(0xFFF8F7F4);
const _card = Color(0xFFFFFEFA);
const _green = Color(0xFF315D4C);
const _line = Color(0xFFE9E7E0);
const _orange = Color(0xFFE58C5B);
const _loginBlue = Color(0xFF1F5FBF);
const _defaultNearbyRadiusKm = 20;

/// In rupees.
const _demoFee = 99;
const _nearbyRadiusOptionsKm = [5, 10, 20, 50, 100, _anyDistance];

/// Stands for no distance limit, for teachers in other cities and countries.
const _anyDistance = 0;

/// Beyond this, home lessons are unlikely, so online classes matter more.
const _farAwayKm = 50;
const _monthlyFeeFilterOptions = [5000, 7500, 10000, 15000, 20000];

enum _FlowStep {
  account,
  role,

  /// Opened from the front page, before the role is known.
  login,
  profile,
  verification,
  registrationPayment,
  complete,
  moreDetails,
  dashboard,
  teacherDetails,
  demoPayment,
  paymentComplete,
}

/// Private firms may not insist on Aadhaar, so there is always another choice.
const _indianIdTypes = [
  _aadhaar,
  'Voter ID',
  'Driving licence',
  'Passport',
];
const _aadhaar = 'Aadhaar card';
const _otherIdTypes = ['National ID card', 'Driving licence', 'Passport'];

enum _UserRole { student, teacher }

enum _TeacherOrder { nearest, mostExperienced }

/// The collapsible parts of the "Your teaching" page, from top to bottom.
enum _TeachingSection {
  subjects(
    'What you teach',
    'Open a type and tap your subjects, or type your own.',
    Icons.menu_book_outlined,
  ),
  languages(
    'Teaching languages',
    'The languages you can teach in.',
    Icons.translate,
  ),
  classes(
    'Classes you can teach',
    'Choose every class that fits.',
    Icons.groups_outlined,
  ),
  places(
    'Where and how you teach',
    'Choose at least one of each.',
    Icons.place_outlined,
  ),
  fee(
    'Fee and experience',
    'Students compare teachers by these.',
    Icons.payments_outlined,
  ),
  area(
    'Your city and area',
    'Helps students near you find you.',
    Icons.home_outlined,
  );

  const _TeachingSection(this.title, this.hint, this.icon);

  final String title;
  final String hint;
  final IconData icon;
}

/// What every student can see about a teacher. A teacher's phone number, email,
/// and documents are private, so they must never be added here. The number is
/// asked for on its own, after the demo fee is paid.
class _TeacherProfile {
  const _TeacherProfile({
    required this.name,
    required this.subjects,
    required this.classes,
    required this.language,
    required this.teachingPreferences,
    required this.monthlyFee,
    required this.experienceYears,
    required this.bio,
    required this.qualification,
    required this.achievements,
    required this.latitude,
    required this.longitude,
    this.currency = 'INR',
    this.introVideo,
    this.profilePhotoBytes,
    this.profilePhotoAsset,
    this.isSample = true,
    this.rating,
    this.reviewCount = 0,
    this.sampleFeedback,
    this.area = '',
    this.id,
  });

  /// A teacher from the database. Photos and videos are not saved there yet.
  factory _TeacherProfile.fromRecord(TeacherRecord record) => _TeacherProfile(
        id: record.id,
        area: record.area,
        name: record.name,
        subjects: record.subjects,
        classes: record.classes,
        language: record.languages,
        teachingPreferences: record.teachingPreferences,
        monthlyFee: record.monthlyFee,
        experienceYears: record.experienceYears,
        currency: record.currency,
        bio: record.bio,
        qualification: record.qualification,
        achievements: record.achievements,
        latitude: record.latitude,
        longitude: record.longitude,
        isSample: false,
      );

  /// The part of town and city, without the house or street.
  final String area;

  /// Set only when the profile is saved in the database.
  final String? id;
  final String name;
  final String subjects;
  final String classes;
  final String language;
  final List<String> teachingPreferences;
  final int monthlyFee;
  final int experienceYears;
  final String currency;
  final String bio;
  final String qualification;
  final String achievements;
  final double latitude;
  final double longitude;
  final IntroVideo? introVideo;
  final Uint8List? profilePhotoBytes;
  final String? profilePhotoAsset;
  final bool isSample;
  final double? rating;
  final int reviewCount;
  final String? sampleFeedback;

  bool get teachesOnline => teachingPreferences.contains('Online classes');

  /// The ways this teacher gives a demo lesson.
  List<String> get demoModes =>
      _demoOptions.where(teachingPreferences.contains).toList();

  /// The preferences without the demo, which is shown on its own.
  List<String> get teachingStyle => [
        for (final preference in teachingPreferences)
          if (!_demoOptions.contains(preference)) preference,
      ];

  bool get usesClassroom => teachesOnline || demoModes.contains(_onlineDemo);

  String get initials => name
      .split(RegExp(r'\s+'))
      .take(2)
      .map((part) => part.isEmpty ? '' : part[0])
      .join()
      .toUpperCase();
}

const _teachingClassGroups = [
  (
    'School, college and adults',
    [
      'Kindergarten',
      'Classes 1–5',
      'Classes 6–8',
      'Classes 9–10',
      'Classes 11–12',
      'College',
      'Adult learners',
    ],
  ),
  (
    'Music, art, sports and more',
    [
      'Music classes',
      'Dance classes',
      'Drama classes',
      'Art and craft classes',
      'Coding classes',
      'Physical education',
      'Sports and fitness classes',
      'Yoga classes',
      'Language classes',
      'Exam coaching',
      'Hobby and skill classes',
    ],
  ),
];

final _teachingClassOptions = [
  for (final (_, options) in _teachingClassGroups) ...options,
];

/// Every teacher chooses at least one of these.
const _teachingPlaceOptions = [
  'Home tuition',
  'Online classes',
  'Coaching institute',
  'Own tuition',
];

/// Every teacher also chooses at least one of these.
const _demoOptions = [_onlineDemo, _offlineDemo];
const _onlineDemo = 'Online demo';
const _offlineDemo = 'Offline demo';

const _teachingPreferenceGroups = [
  ('Where you teach', _teachingPlaceOptions),
  ('How you give the demo lesson', _demoOptions),
  (
    'Class size',
    ['One-to-one lessons', 'Small group classes', 'Big classrooms']
  ),
  (
    'When you teach',
    ['Early morning classes', 'Evening classes', 'Weekend classes'],
  ),
  (
    'Extra help you offer',
    [
      'Homework help',
      'Doubt-solving sessions',
      'Exam crash courses',
      'Workshops and camps',
      'Beginner-friendly lessons',
      'Special needs support',
    ],
  ),
];

/// The first groups are needed to register. The others can be added later.
const _requiredPreferenceGroups = 2;

final _teachingPreferenceOptions = [
  for (final (_, options) in _teachingPreferenceGroups) ...options,
];

const _dummyTeacherProfiles = [
  _TeacherProfile(
    name: 'Asha Mehta',
    area: 'Connaught Place, New Delhi',
    subjects: 'Mathematics, Physics',
    classes: 'Classes 6–8, Classes 9–10',
    language: 'English, Hindi',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Home tuition',
      'Online classes'
    ],
    monthlyFee: 8000,
    experienceYears: 8,
    bio: 'Patient lessons that make tricky ideas feel simple.',
    qualification: 'M.Sc. Mathematics · B.Ed.',
    achievements: '8 years teaching · 120+ students mentored',
    latitude: 28.6139,
    longitude: 77.2090,
    profilePhotoAsset: 'sample_data/demo_teacher_photo.png',
    rating: 4.9,
    reviewCount: 12,
    sampleFeedback:
        'Patient and encouraging; tricky topics finally made sense.',
  ),
  _TeacherProfile(
    name: 'Daniel Carter',
    area: 'New Delhi',
    subjects: 'English, Creative Writing',
    classes: 'Classes 1–5, Classes 6–8',
    language: 'English',
    teachingPreferences: ['Online demo', 'Online classes'],
    monthlyFee: 6000,
    experienceYears: 6,
    bio: 'Build confidence through friendly conversation and practice.',
    qualification: 'M.A. English · CELTA certified',
    achievements: '6 years teaching · School debate coach',
    latitude: 28.6229,
    longitude: 77.2010,
    profilePhotoAsset: 'sample_data/demo_teacher_photo.png',
    rating: 4.8,
    reviewCount: 9,
    sampleFeedback:
        'Supportive lessons made reading and writing more enjoyable.',
  ),
  _TeacherProfile(
    name: 'Priya Shah',
    area: 'North Delhi',
    subjects: 'Biology, Chemistry',
    classes: 'Classes 9–10, Classes 11–12',
    language: 'English, Gujarati',
    teachingPreferences: [
      'Offline demo',
      'Home tuition',
      'Coaching institute',
      'Exam crash courses'
    ],
    monthlyFee: 9000,
    experienceYears: 10,
    bio: 'Learn science with clear examples and real-world connections.',
    qualification: 'M.Sc. Biology · B.Ed.',
    achievements: '10 years teaching · Science fair mentor',
    latitude: 28.8800,
    longitude: 77.2090,
    profilePhotoAsset: 'sample_data/demo_teacher_photo.png',
    rating: 5.0,
    reviewCount: 16,
    sampleFeedback:
        'Clear explanations made science topics easier to understand.',
  ),
  _TeacherProfile(
    name: 'Kabir Rao',
    area: 'New Delhi',
    subjects: 'Guitar, Singing',
    classes: 'Classes 6–8, Adult learners, Music classes',
    language: 'English, Hindi',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Home tuition',
      'Online classes'
    ],
    monthlyFee: 5000,
    experienceYears: 5,
    bio: 'Play songs you love while learning the basics.',
    qualification: 'Diploma in Music',
    achievements: 'Teaches beginners and returning players',
    latitude: 28.6315,
    longitude: 77.2167,
  ),
  _TeacherProfile(
    name: 'Meera Joshi',
    area: 'New Delhi',
    subjects: 'Drawing, Painting',
    classes: 'Classes 1–5, Classes 6–8, Adult learners, Art and craft classes',
    language: 'Hindi, English',
    teachingPreferences: [
      'Offline demo',
      'Own tuition',
      'Small group classes',
      'Weekend classes'
    ],
    monthlyFee: 4000,
    experienceYears: 7,
    bio: 'Relaxed art classes for children and adults.',
    qualification: 'Bachelor of Fine Arts',
    achievements: 'Runs weekend art workshops',
    latitude: 28.5921,
    longitude: 77.2290,
  ),
  _TeacherProfile(
    name: 'Sam Thomas',
    area: 'Karol Bagh, New Delhi',
    subjects: 'Python, Coding for Kids, Web Development',
    classes: 'Classes 6–8, Classes 9–10, College, Coding classes',
    language: 'English',
    teachingPreferences: [
      'Online demo',
      'Online classes',
      'One-to-one lessons',
      'Evening classes'
    ],
    monthlyFee: 7000,
    experienceYears: 4,
    bio: 'Learn to code by building small games and websites.',
    qualification: 'B.Tech. Computer Science',
    achievements: 'Mentors a school coding club',
    latitude: 28.6448,
    longitude: 77.1900,
  ),
  _TeacherProfile(
    name: 'Arjun Singh',
    area: 'New Delhi',
    subjects: 'Physical Education, Fitness, Cricket',
    classes:
        'Classes 6–8, Classes 9–10, Classes 11–12, Physical education, Sports and fitness classes',
    language: 'Hindi, English',
    teachingPreferences: [
      'Offline demo',
      'Coaching institute',
      'Home tuition',
      'Early morning classes'
    ],
    monthlyFee: 4500,
    experienceYears: 9,
    bio: 'Build fitness, teamwork, and good technique.',
    qualification: 'B.P.Ed.',
    achievements: 'Coaches school sports teams',
    latitude: 28.5800,
    longitude: 77.1800,
  ),
  _TeacherProfile(
    name: 'Claire Dubois',
    area: 'South Delhi',
    subjects: 'French, Spoken English',
    classes: 'Classes 9–10, College, Adult learners, Language classes',
    language: 'English, French',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Online classes',
      'Own tuition'
    ],
    monthlyFee: 6500,
    experienceYears: 6,
    bio: 'Speak from the first lesson, at your own pace.',
    qualification: 'M.A. French',
    achievements: 'Prepares learners for language exams',
    latitude: 28.5672,
    longitude: 77.2100,
  ),
  _TeacherProfile(
    name: 'Ananya Iyer',
    area: 'Mumbai',
    subjects: 'Bharatanatyam, Kathak',
    classes: 'Classes 1–5, Classes 6–8, Adult learners, Dance classes',
    language: 'English, Hindi, Tamil',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Online classes',
      'Own tuition'
    ],
    monthlyFee: 7500,
    experienceYears: 15,
    bio: 'Classical dance from the first steps to the stage.',
    qualification: 'M.A. Dance',
    achievements: 'Prepares students for stage performances',
    latitude: 19.0760,
    longitude: 72.8777,
  ),
  _TeacherProfile(
    name: 'Rohan Verma',
    area: 'Phool Bagh, Gwalior',
    subjects: 'Accountancy, Economics, Business Studies',
    classes: 'Classes 11–12, College',
    language: 'Hindi, English',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Home tuition',
      'Coaching institute',
      'Doubt-solving sessions'
    ],
    monthlyFee: 8500,
    experienceYears: 11,
    bio: 'Commerce made clear with everyday business examples.',
    qualification: 'M.Com. · B.Ed.',
    achievements: 'Runs board exam revision groups',
    latitude: 26.2124,
    longitude: 78.1772,
    rating: 4.7,
    reviewCount: 14,
    sampleFeedback: 'Accounts finally feels logical instead of confusing.',
  ),
  _TeacherProfile(
    name: 'Neha Kapoor',
    area: 'City Centre, Gwalior',
    subjects: 'All primary subjects, Handwriting',
    classes: 'Kindergarten, Classes 1–5',
    language: 'Hindi, English',
    teachingPreferences: [
      'Offline demo',
      'Home tuition',
      'Homework help',
      'Beginner-friendly lessons'
    ],
    monthlyFee: 3500,
    experienceYears: 6,
    bio: 'Gentle lessons with stories, games, and daily homework help.',
    qualification: 'B.A. · Diploma in Elementary Education',
    achievements: 'Helps young children enjoy reading',
    latitude: 26.2010,
    longitude: 78.1950,
    rating: 4.8,
    reviewCount: 11,
    sampleFeedback: 'My child now looks forward to homework time.',
  ),
  _TeacherProfile(
    name: 'Vikram Nair',
    area: 'Thatipur, Gwalior',
    subjects: 'Engineering Entrance, Mathematics, Physics',
    classes: 'Classes 11–12, Exam coaching',
    language: 'English, Hindi, Malayalam',
    teachingPreferences: [
      'Online demo',
      'Online classes',
      'Coaching institute',
      'Exam crash courses'
    ],
    monthlyFee: 12000,
    experienceYears: 13,
    bio: 'Step-by-step problem solving for entrance exams.',
    qualification: 'M.Tech. Mechanical Engineering',
    achievements: 'Plans weekly practice tests for every student',
    latitude: 26.2235,
    longitude: 78.2110,
    rating: 4.9,
    reviewCount: 21,
    sampleFeedback: 'The weekly tests showed me exactly what to improve.',
  ),
  _TeacherProfile(
    name: 'Sana Qureshi',
    area: 'Kila Gate, Gwalior',
    subjects: 'Urdu, Hindi, Arabic',
    classes: 'Classes 6–8, Adult learners, Language classes',
    language: 'Urdu, Hindi, English',
    teachingPreferences: [
      'Online demo',
      'Online classes',
      'One-to-one lessons',
      'Evening classes'
    ],
    monthlyFee: 4500,
    experienceYears: 5,
    bio: 'Read, write, and speak with short daily practice.',
    qualification: 'M.A. Urdu',
    achievements: 'Teaches beginners to read poetry',
    latitude: 26.2310,
    longitude: 78.1690,
  ),
  _TeacherProfile(
    name: 'Devika Menon',
    area: 'Kampoo, Gwalior',
    subjects: 'Yoga, Fitness',
    classes: 'Adult learners, Yoga classes',
    language: 'English, Hindi, Malayalam',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Home tuition',
      'Online classes',
      'Early morning classes'
    ],
    monthlyFee: 3000,
    experienceYears: 8,
    bio: 'Calm yoga for all ages, with easy steps for beginners.',
    qualification: 'Diploma in Yoga Education',
    achievements: 'Leads morning groups for senior citizens',
    latitude: 26.1890,
    longitude: 78.1720,
    rating: 4.9,
    reviewCount: 18,
    sampleFeedback: 'Gentle classes that suit my parents very well.',
  ),
  _TeacherProfile(
    name: 'Harpreet Kaur',
    area: 'Gole Ka Mandir, Gwalior',
    subjects: 'Bollywood Dance, Hip Hop',
    classes: 'Classes 1–5, Classes 6–8, Dance classes',
    language: 'Punjabi, Hindi, English',
    teachingPreferences: [
      'Offline demo',
      'Own tuition',
      'Small group classes',
      'Weekend classes'
    ],
    monthlyFee: 3800,
    experienceYears: 4,
    bio: 'Fun dance classes that build rhythm and confidence.',
    qualification: 'Diploma in Dance',
    achievements: 'Prepares groups for school functions',
    latitude: 26.2480,
    longitude: 78.2200,
  ),
  _TeacherProfile(
    name: 'Imran Ansari',
    area: 'Hazira, Gwalior',
    subjects: 'Tabla, Harmonium',
    classes: 'Classes 6–8, Adult learners, Music classes',
    language: 'Hindi, Urdu',
    teachingPreferences: [
      'Online demo',
      'Offline demo',
      'Home tuition',
      'Online classes'
    ],
    monthlyFee: 4200,
    experienceYears: 14,
    bio: 'Classical rhythm taught one clear pattern at a time.',
    qualification: 'M.A. Music',
    achievements: 'Performs and teaches at local music events',
    latitude: 26.2290,
    longitude: 78.1880,
    rating: 4.8,
    reviewCount: 10,
    sampleFeedback: 'Every pattern is explained slowly until it is right.',
  ),
  _TeacherProfile(
    name: 'Pooja Tomar',
    area: 'Govindpuri, Gwalior',
    subjects: 'Science, Social Studies',
    classes: 'Classes 6–8, Classes 9–10',
    language: 'Hindi, English',
    teachingPreferences: [
      'Offline demo',
      'Home tuition',
      'Own tuition',
      'Homework help'
    ],
    monthlyFee: 3200,
    experienceYears: 7,
    bio: 'Simple experiments and maps that make lessons easy to remember.',
    qualification: 'B.Sc. · B.Ed.',
    achievements: 'Guides students for school exhibitions',
    latitude: 26.2050,
    longitude: 78.2000,
  ),
  _TeacherProfile(
    name: 'Joseph Fernandes',
    area: 'Jhansi Road, Gwalior',
    subjects: 'Public Speaking, IELTS and TOEFL, Spoken English',
    classes: 'College, Adult learners, Exam coaching',
    language: 'English, Hindi, Konkani',
    teachingPreferences: [
      'Online demo',
      'Online classes',
      'Small group classes',
      'Evening classes'
    ],
    monthlyFee: 7000,
    experienceYears: 12,
    bio: 'Speak clearly in interviews, exams, and on stage.',
    qualification: 'M.A. English Literature',
    achievements: 'Trains college debate teams',
    latitude: 26.1700,
    longitude: 78.1900,
  ),
  _TeacherProfile(
    name: 'Lakshmi Reddy',
    area: 'Bahodapur, Gwalior',
    subjects: 'Data Science, Python, Robotics',
    classes: 'Classes 9–10, College, Coding classes',
    language: 'English, Telugu, Kannada',
    teachingPreferences: [
      'Online demo',
      'Online classes',
      'One-to-one lessons',
      'Weekend classes'
    ],
    monthlyFee: 9500,
    experienceYears: 9,
    bio: 'Learn by building small projects with real data.',
    qualification: 'M.Tech. Computer Science',
    achievements: 'Mentors student robotics projects',
    latitude: 26.2600,
    longitude: 78.1500,
    rating: 4.9,
    reviewCount: 13,
    sampleFeedback: 'I built my first project in the second week.',
  ),
];

double _distanceBetweenKm(
  double latitude1,
  double longitude1,
  double latitude2,
  double longitude2,
) {
  const earthRadiusKm = 6371.0;
  final latitudeDelta = (latitude2 - latitude1) * math.pi / 180;
  final longitudeDelta = (longitude2 - longitude1) * math.pi / 180;
  final latitude1Radians = latitude1 * math.pi / 180;
  final latitude2Radians = latitude2 * math.pi / 180;
  final haversine = math.pow(math.sin(latitudeDelta / 2), 2) +
      math.cos(latitude1Radians) *
          math.cos(latitude2Radians) *
          math.pow(math.sin(longitudeDelta / 2), 2);
  return earthRadiusKm * 2 * math.asin(math.sqrt(math.min(1, haversine)));
}

String _formatMonthlyFee(int monthlyFee, String currency) {
  final digits = monthlyFee.toString();
  if (currency != 'INR') {
    final grouped = digits.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return '$currency $grouped / month';
  }
  if (digits.length <= 3) return '₹$digits / month';
  final remaining = digits.substring(0, digits.length - 3);
  final groupedRemaining = remaining.replaceAllMapped(
    RegExp(r'\B(?=(\d{2})+(?!\d))'),
    (_) => ',',
  );
  return '₹$groupedRemaining,${digits.substring(digits.length - 3)} / month';
}

/// An approximate position at the centre of a city the user picked.
class _CityPosition extends Position {
  final String city;

  _CityPosition(City city)
      : city = city.name,
        super(
          latitude: city.latitude,
          longitude: city.longitude,
          timestamp: DateTime.now(),
          accuracy: 0,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        );
}

/// Which setting a user has to change before their location can be shared.
enum LocationHelp { appPermission, locationServices }

class _LocationFailure implements Exception {
  const _LocationFailure(this.message, this.help);

  final String message;
  final LocationHelp help;
}

Future<bool> _openDeviceSettings(LocationHelp help) {
  return switch (help) {
    LocationHelp.appPermission => Geolocator.openAppSettings(),
    LocationHelp.locationServices => Geolocator.openLocationSettings(),
  };
}

class TutorApp extends StatelessWidget {
  const TutorApp({
    super.key,
    this.locationProvider,
    this.settingsOpener = _openDeviceSettings,
    this.camerasProvider = availableCameras,
    this.phoneVerifier,
    this.draftStore,
    this.initialDraft,
    this.profileStore,
  });

  final Future<Position> Function()? locationProvider;
  final Future<bool> Function(LocationHelp help) settingsOpener;
  final Future<List<CameraDescription>> Function() camerasProvider;
  final PhoneVerifier? phoneVerifier;
  final DraftStore? draftStore;
  final Map<String, Object?>? initialDraft;

  /// Where profiles are saved. Without one, they stay in this session only.
  final ProfileStore? profileStore;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Find My Tutor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: _paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _green,
          primary: _green,
          surface: _card,
        ),
        inputDecorationTheme: InputDecorationTheme(
          errorMaxLines: 3,
          filled: true,
          fillColor: Colors.white,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          labelStyle: const TextStyle(color: _muted, fontSize: 14),
          hintStyle: const TextStyle(color: Color(0xFFADB1AC), fontSize: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _green, width: 1.4),
          ),
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _errorColor),
          ),
          focusedErrorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _errorColor, width: 1.4),
          ),
        ),
      ),
      home: TutorHomePage(
        locationProvider: locationProvider,
        settingsOpener: settingsOpener,
        camerasProvider: camerasProvider,
        phoneVerifier: phoneVerifier,
        draftStore: draftStore,
        initialDraft: initialDraft,
        profileStore: profileStore,
      ),
    );
  }
}

class TutorHomePage extends StatefulWidget {
  const TutorHomePage({
    super.key,
    this.locationProvider,
    this.settingsOpener = _openDeviceSettings,
    this.camerasProvider = availableCameras,
    this.phoneVerifier,
    this.draftStore,
    this.initialDraft,
    this.profileStore,
  });

  final Future<Position> Function()? locationProvider;
  final Future<bool> Function(LocationHelp help) settingsOpener;
  final Future<List<CameraDescription>> Function() camerasProvider;
  final PhoneVerifier? phoneVerifier;
  final DraftStore? draftStore;
  final Map<String, Object?>? initialDraft;

  /// Where profiles are saved. Without one, they stay in this session only.
  final ProfileStore? profileStore;

  @override
  State<TutorHomePage> createState() => _TutorHomePageState();
}

class _TutorHomePageState extends State<TutorHomePage> {
  final _accountFormKey = GlobalKey<FormState>();
  final _loginFormKey = GlobalKey<FormState>();
  final _teacherFormKey = GlobalKey<FormState>();
  final _moreDetailsFormKey = GlobalKey<FormState>();
  final _phoneFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _teacherBioController = TextEditingController();
  final _qualificationController = TextEditingController();
  final _achievementsController = TextEditingController();
  final _experienceController = TextEditingController();
  final _phoneController = TextEditingController();
  final _areaController = TextEditingController();

  /// Set while the city is chosen but the area in it is not.
  String? _areaCity;
  final _monthlyFeeController = TextEditingController();
  final _subjectPreferencesController = TextEditingController();
  final _teachingLanguageController = TextEditingController();
  final _teacherSearchController = TextEditingController();
  final List<_TeacherProfile> _teacherProfiles = [..._dummyTeacherProfiles];
  final Set<String> _teacherClasses = {};
  final Set<String> _teacherPreferences = {};

  /// Titles of the chip groups that are open.
  final Set<String> _openGroups = {_teachingClassGroups.first.$1};
  final Set<_TeachingSection> _openSections = {_TeachingSection.subjects};
  final Map<_TeachingSection, GlobalKey> _sectionKeys = {
    for (final section in _TeachingSection.values) section: GlobalKey(),
  };

  /// Whether unfinished sections are marked, after the first tap on Next.
  bool _teachingAttempted = false;
  bool _showFilters = false;

  Position? _studentPosition;
  Position? _teacherPosition;
  int _searchRadiusKm = _defaultNearbyRadiusKm;
  _TeacherOrder _teacherOrder = _TeacherOrder.nearest;
  String _categoryFilter = '';
  String _subjectFilter = '';
  int _maximumMonthlyFee = 0;
  String _languageFilter = '';
  String _classFilter = '';
  _FlowStep _step = _FlowStep.role;
  _UserRole? _role;
  _TeacherProfile? _selectedTeacher;
  final Map<_TeacherProfile, ChatConversation> _chats = {};

  /// Teachers whose demo fee is paid. Chat opens only with these.
  final Set<_TeacherProfile> _paidDemoTeachers = {};

  /// Mobile numbers that a paid demo has unlocked.
  final Map<_TeacherProfile, TeacherContact> _teacherContacts = {};
  final Set<_TeacherProfile> _checkingContacts = {};
  final Set<_TeacherProfile> _failedContactChecks = {};
  final Map<_TeacherProfile, Whiteboard> _whiteboards = {};
  final Map<_TeacherProfile, String> _chosenDemoModes = {};
  IntroVideo? _introVideo;
  bool _isCheckingVideo = false;
  PlatformFile? _passportPhoto;
  String? _idType;
  PlatformFile? _idFile;
  bool _acceptedIdCheck = false;
  String? _idTypeError;
  String? _idFileError;
  String? _idConsentError;
  final List<PlatformFile> _teacherDocuments = [];
  String? _videoError;
  String? _classesError;
  String? _teachingPreferencesError;
  String? _documentsError;
  String? _photoError;
  String? _locationError;
  LocationHelp? _locationHelp;

  bool _isFetchingLocation = false;
  bool _acceptedTerms = false;
  bool _termsAttempted = false;
  bool _showPassword = false;

  /// Chosen on the first page. Sets the calling code, cities, and currency.
  Country _country = defaultCountry;
  late final PhoneVerifier _phoneVerifier =
      widget.phoneVerifier ?? DemoPhoneVerifier();

  String? _verifiedPhone;
  String? _verificationError;
  bool _isSendingCode = false;

  /// Whether the first page shows Log in instead of Sign up.
  bool _wantsLogin = false;
  bool _isLoggingIn = false;

  /// The profile of a teacher who logged in, until it is changed.
  SavedTeacher? _loggedInTeacher;
  bool _isSaving = false;
  bool _couldNotLoadTeachers = false;
  String _firstName = '';

  Timer? _draftTimer;
  _FlowStep? _restoredStep;

  /// Form text that is saved on the device. The password is never included.
  late final Map<String, TextEditingController> _savedText = {
    'name': _nameController,
    'phone': _phoneController,
    'area': _areaController,
    'monthlyFee': _monthlyFeeController,
    'bio': _teacherBioController,
    'qualification': _qualificationController,
    'achievements': _achievementsController,
    'experience': _experienceController,
    'subjects': _subjectPreferencesController,
    'language': _teachingLanguageController,
  };

  final _termsKey = GlobalKey();
  final _documentsButtonKey = GlobalKey();
  final _photoButtonKey = GlobalKey();
  final _idTypeKey = GlobalKey();
  final _idFileKey = GlobalKey();
  final _idConsentKey = GlobalKey();
  final _preferencesSectionKey = GlobalKey();
  final _classesSectionKey = GlobalKey();
  final _videoSectionKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final draft = widget.initialDraft;
    if (draft != null) _restoreDraft(draft);
    for (final controller in _savedText.values) {
      controller.addListener(_scheduleDraftSave);
    }
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _scheduleDraftSave();
  }

  void _scheduleDraftSave() {
    if (widget.draftStore == null) return;
    _draftTimer?.cancel();
    _draftTimer = Timer(const Duration(milliseconds: 300), _saveDraft);
  }

  Future<void> _saveDraft() async {
    try {
      if (_role == null) {
        await widget.draftStore?.clear();
      } else {
        await widget.draftStore?.save(_draft);
      }
    } on Exception {
      // Saving is a convenience, so a full or blocked store must not get in
      // the way of registering.
    }
  }

  Map<String, Object?> get _draft {
    String? cityOf(Position? position) =>
        position is _CityPosition ? position.city : null;
    return {
      for (final MapEntry(:key, :value) in _savedText.entries) key: value.text,
      'role': _role?.name,
      // On the front page, a restored form is still waiting to be opened.
      'isPastFirstForm': switch (_step) {
            _FlowStep.role || _FlowStep.login => _restoredStep,
            final step => step,
          } !=
          _FlowStep.account,
      'country': _country.isoCode,
      'verifiedPhone': _verifiedPhone,
      'acceptedTerms': _acceptedTerms,
      'classes': _teacherClasses.toList(),
      'preferences': _teacherPreferences.toList(),
      // Only a chosen city is kept, never exact device coordinates.
      'teacherCity': cityOf(_teacherPosition),
    };
  }

  void _restoreDraft(Map<String, Object?> draft) {
    final role = _UserRole.values.asNameMap()[draft['role']];
    if (role == null) return;
    for (final MapEntry(:key, :value) in _savedText.entries) {
      if (draft[key] case final String text) value.text = text;
    }
    _role = role;
    _country = countries.firstWhere(
      (country) => country.isoCode == draft['country'],
      orElse: () => defaultCountry,
    );
    if (draft['verifiedPhone'] case final String phone) _verifiedPhone = phone;
    _acceptedTerms = draft['acceptedTerms'] == true;
    if (draft['classes'] case final List<Object?> classes) {
      _teacherClasses.addAll(_teachingClassOptions.where(classes.contains));
    }
    if (draft['preferences'] case final List<Object?> preferences) {
      _teacherPreferences
          .addAll(_teachingPreferenceOptions.where(preferences.contains));
    }
    _CityPosition? positionOf(Object? name) {
      for (final city in _country.cities) {
        if (city.name == name) return _CityPosition(city);
      }
      return null;
    }

    _teacherPosition = positionOf(draft['teacherCity']);
    _openSections
      ..clear()
      ..addAll(_unfinishedSections.take(1));
    _firstName = _nameController.text.trim().split(RegExp(r'\s+')).first;
    // Files and exact locations are not saved, so people check their details
    // again. Teachers verify their mobile number on the first page.
    final needsAccount = role == _UserRole.teacher &&
        !(draft['isPastFirstForm'] == true &&
            _acceptedTerms &&
            _isPhoneVerified);
    // The app always opens on the front page. The form comes back when the
    // person picks the same role again.
    _restoredStep = needsAccount ? _FlowStep.account : _FlowStep.profile;
  }

  Widget _buildRestoredNotice() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _notice(
          title: 'Your saved details are back',
          body: _role == _UserRole.teacher
              ? 'Please add your password, files, and exact location again. For safety, they are not saved.'
              : 'Check them, then verify your mobile number.',
          icon: Icons.restore,
        ),
        TextButton(
          onPressed: _startAgain,
          child: const Text('Clear saved details and start again'),
        ),
        const SizedBox(height: 14),
      ],
    );
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    _nameController.dispose();
    _teacherBioController.dispose();
    _qualificationController.dispose();
    _achievementsController.dispose();
    _experienceController.dispose();
    _phoneController.dispose();
    _areaController.dispose();
    _monthlyFeeController.dispose();
    _subjectPreferencesController.dispose();
    _teachingLanguageController.dispose();
    _teacherSearchController.dispose();
    super.dispose();
  }

  /// Leaves the first form of either role. The name and contact are cleared.
  void _backToFrontPage() {
    setState(() {
      if (_step == _FlowStep.login && _role != null) {
        // An unfinished registration is still waiting on the front page.
        _verificationError = null;
        _step = _FlowStep.role;
        return;
      }
      _role = null;
      _studentPosition = null;
      _acceptedTerms = false;
      _termsAttempted = false;
      _nameController.clear();
      _phoneController.clear();
      _verifiedPhone = null;
      _verificationError = null;
      _wantsLogin = false;
      _step = _FlowStep.role;
    });
  }

  /// The page before this one, or null where Back leaves the app.
  _FlowStep? get _previousStep => switch (_step) {
        _FlowStep.role || _FlowStep.complete || _FlowStep.dashboard => null,
        _FlowStep.account || _FlowStep.login => _FlowStep.role,
        _FlowStep.profile =>
          _role == _UserRole.teacher ? _FlowStep.account : _FlowStep.role,
        _FlowStep.verification => _FlowStep.profile,
        _FlowStep.registrationPayment => _FlowStep.verification,
        _FlowStep.moreDetails => _FlowStep.complete,
        _FlowStep.teacherDetails ||
        _FlowStep.paymentComplete =>
          _FlowStep.dashboard,
        _FlowStep.demoPayment => _FlowStep.teacherDetails,
      };

  /// The Back button or gesture of a phone goes back one page.
  void _handlePhoneBack(bool didPop, Object? _) {
    final previous = _previousStep;
    // Wait for a save or code to finish, so that the page does not jump.
    if (didPop || previous == null || _isBusy) return;
    if (previous == _FlowStep.role) {
      _backToFrontPage();
      return;
    }
    setState(() {
      if (previous == _FlowStep.dashboard) _selectedTeacher = null;
      _step = previous;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: _previousStep == null,
      onPopInvokedWithResult: _handlePhoneBack,
      child: _buildPage(),
    );
  }

  Widget _buildPage() {
    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(72),
        child: _buildTopBar(),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 900;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  children: [
                    Expanded(
                      child: _step == _FlowStep.dashboard ||
                              _step == _FlowStep.teacherDetails
                          ? SingleChildScrollView(
                              key: ValueKey(_step),
                              padding: EdgeInsets.symmetric(
                                horizontal: isWide ? 32 : 16,
                                vertical: isWide ? 36 : 20,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_step == _FlowStep.dashboard)
                                    _buildTeacherDashboard(isWide: isWide)
                                  else
                                    _buildTeacherDetails(isWide: isWide),
                                  if (!isWide ||
                                      _step == _FlowStep.teacherDetails)
                                    _buildFooter(),
                                ],
                              ),
                            )
                          : SingleChildScrollView(
                              key: ValueKey(_step),
                              padding: EdgeInsets.symmetric(
                                horizontal: isWide ? 36 : 20,
                                vertical: isWide ? 42 : 16,
                              ),
                              child: isWide
                                  ? Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: _WelcomePanel(
                                            showSubjects:
                                                _step == _FlowStep.role,
                                          ),
                                        ),
                                        const SizedBox(width: 72),
                                        SizedBox(
                                            width: 440,
                                            child: _buildFormPanel()),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        if (_step == _FlowStep.role) ...[
                                          const _WelcomePanel(compact: true),
                                          const SizedBox(height: 16),
                                        ],
                                        _buildFormPanel(),
                                        if (_step == _FlowStep.role) ...[
                                          const SizedBox(height: 28),
                                          const _ExploreSubjects(),
                                          const SizedBox(height: 28),
                                          const _HowItWorks(),
                                        ],
                                        const SizedBox(height: 20),
                                        _buildFooter(),
                                      ],
                                    ),
                            ),
                    ),
                    if (_step == _FlowStep.teacherDetails &&
                        !_paidDemoTeachers.contains(_selectedTeacher))
                      _buildBookingBar(),
                    // On a phone the footer is at the end of the page, so that
                    // it does not cover part of every screen.
                    if (isWide && _step != _FlowStep.teacherDetails)
                      _buildFooter(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  /// Whether the person has finished registering or logged in.
  bool get _isLoggedIn => switch (_step) {
        _FlowStep.complete ||
        _FlowStep.moreDetails ||
        _FlowStep.dashboard ||
        _FlowStep.teacherDetails ||
        _FlowStep.demoPayment ||
        _FlowStep.paymentComplete =>
          true,
        _ => false,
      };

  Future<void> _askToLogOut() async {
    final wantsToLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Do you want to log out?'),
        content: Text(
          _savesOnline
              ? 'You can log in again on this device with your mobile number. Your demo chats will be deleted.'
              : 'Your details and demo chats will be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(backgroundColor: _green),
            child: const Text('Yes, log out'),
          ),
        ],
      ),
    );
    if (mounted && wantsToLeave == true) _startAgain();
  }

  Widget _buildTopBar() {
    final isCompact = MediaQuery.sizeOf(context).width < 420;
    final bar = Container(
      height: 72,
      constraints: const BoxConstraints(maxWidth: 1200),
      padding: EdgeInsets.symmetric(horizontal: isCompact ? 16 : 24),
      child: Row(
        children: [
          Semantics(
            label: 'Find My Tutor logo',
            image: true,
            child: const CustomPaint(
              key: ValueKey('app-logo'),
              size: Size.square(44),
              painter: _LogoPainter(),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: _AppName()),
          if (_isLoggedIn) ...[
            const SizedBox(width: 12),
            OutlinedButton.icon(
              onPressed: _isBusy ? null : _askToLogOut,
              icon: const Icon(Icons.logout, size: 18),
              label: const Text('Log out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Color(0xFFA9C4B6)),
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ] else if (!isCompact) ...[
            const SizedBox(width: 16),
            Container(
              width: 7,
              height: 7,
              decoration: const BoxDecoration(
                color: Color(0xFFFFD98F),
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Your learning community',
              style: TextStyle(color: Color(0xFFE3EDE6), fontSize: 14),
            ),
          ],
        ],
      ),
    );
    // The green also fills the space behind the clock and battery on a phone.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: _green,
        child: SafeArea(bottom: false, child: Center(child: bar)),
      ),
    );
  }

  Widget _buildFormPanel() {
    final panelPadding = MediaQuery.sizeOf(context).width < 380 ? 18.0 : 30.0;
    // Students register on one page, so they have no steps to count.
    final showProgress = _role == _UserRole.teacher &&
        !_wantsLogin &&
        (_step == _FlowStep.account ||
            _step == _FlowStep.profile ||
            _step == _FlowStep.verification ||
            _step == _FlowStep.registrationPayment);
    return Container(
      padding: EdgeInsets.all(panelPadding),
      decoration: BoxDecoration(
        color: _card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFEEECE6)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A374437),
            blurRadius: 40,
            offset: Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showProgress) ...[
            _buildProgress(),
            const SizedBox(height: 26),
          ],
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: KeyedSubtree(
              key: ValueKey(_step),
              child: _restoredStep == _step && !_wantsLogin
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildRestoredNotice(),
                        _buildCurrentStep(),
                      ],
                    )
                  : _buildCurrentStep(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProgress() {
    const labels = [
      'Account',
      'Your teaching',
      'Photo, video and ID',
      'Payment',
    ];
    final currentIndex = switch (_step) {
      _FlowStep.account => 0,
      _FlowStep.profile => 1,
      _FlowStep.verification => 2,
      _ => labels.length - 1,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(
              'Step ${currentIndex + 1} of ${labels.length}',
              style: const TextStyle(
                color: _muted,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              labels[currentIndex],
              style: const TextStyle(
                color: _green,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (currentIndex + 1) / labels.length,
            minHeight: 5,
            backgroundColor: const Color(0xFFE9ECE6),
            valueColor: const AlwaysStoppedAnimation<Color>(_green),
          ),
        ),
      ],
    );
  }

  Widget _buildCurrentStep() {
    return switch (_step) {
      _FlowStep.account => _buildAccountStep(),
      _FlowStep.role => _buildRoleStep(),
      _FlowStep.login => _buildLoginForm(),
      _FlowStep.profile => _role == _UserRole.teacher
          ? _buildTeacherProfileStep()
          : _buildStudentProfileStep(),
      _FlowStep.verification => _buildVerificationStep(),
      _FlowStep.registrationPayment => _buildRegistrationPaymentStep(),
      _FlowStep.complete => _buildCompleteStep(),
      _FlowStep.moreDetails => _buildMoreDetailsStep(),
      _FlowStep.dashboard => _buildTeacherDashboard(
          isWide: MediaQuery.sizeOf(context).width >= 900,
        ),
      _FlowStep.teacherDetails => _buildTeacherDetails(isWide: false),
      _FlowStep.demoPayment => _buildDemoPayment(),
      _FlowStep.paymentComplete => _buildPaymentComplete(),
    };
  }

  /// Checks teacher text that students will see. Contact details stay private,
  /// so that lessons are arranged in the app.
  String? _publicTextProblem(String? value, String emptyMessage) {
    if (value == null || value.trim().isEmpty) return emptyMessage;
    return hasContactDetails(value) ? contactDetailsError : null;
  }

  bool get _isBusy => _isSaving || _isSendingCode || _isLoggingIn;

  /// Lets people choose between a new account and the one they have.
  Widget _buildSignUpOrLogIn() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Sign up')),
          ButtonSegment(value: true, label: Text('Log in')),
        ],
        selected: {_wantsLogin},
        showSelectedIcon: false,
        style: SegmentedButton.styleFrom(
          minimumSize: const Size(0, 48),
          foregroundColor: _green,
          selectedForegroundColor: Colors.white,
          selectedBackgroundColor: _green,
          side: const BorderSide(color: _line),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        onSelectionChanged: _isBusy
            ? null
            : (selected) => setState(() {
                  _wantsLogin = selected.single;
                  _verificationError = null;
                }),
      ),
    );
  }

  Widget _buildLoginForm() {
    final isFromFrontPage = _step == _FlowStep.login;
    final isTeacher = _role == _UserRole.teacher;
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!isFromFrontPage) _buildSignUpOrLogIn(),
          _heading(
            isFromFrontPage
                ? 'Log in'
                : isTeacher
                    ? 'Teacher login'
                    : 'Student login',
            'Use the mobile number you signed up with on this device.',
          ),
          ..._buildPhoneSection(isTeacher: isTeacher, onSubmitted: _logIn),
          const SizedBox(height: 18),
          _primaryButton(
            _isLoggingIn
                ? 'Logging in...'
                : _isSendingCode
                    ? 'Sending...'
                    : 'Send code',
            icon: Icons.login,
            onPressed: _isBusy ? null : _logIn,
          ),
          const SizedBox(height: 6),
          _textButton(
            isFromFrontPage ? 'Back to front page' : 'Back to role selection',
            _backToFrontPage,
          ),
        ],
      ),
    );
  }

  /// Opens the account that is saved on this device.
  Future<void> _logIn() async {
    if (_isBusy) return;
    final invalidFields = _loginFormKey.currentState!.validateGranularly();
    if (invalidFields.isNotEmpty) {
      _goToFirstProblem([for (final field in invalidFields) field.context]);
      return;
    }
    // Logging in always needs a new code.
    _verifiedPhone = null;
    if (!await _verifyPhone('Verify your mobile number to log in.')) return;
    final store = widget.profileStore;
    final phone = _fullPhone;
    // From the front page, the number can belong to either kind of account.
    final isFromFrontPage = _step == _FlowStep.login;
    setState(() => _isLoggingIn = true);
    try {
      final teacher = isFromFrontPage || _role == _UserRole.teacher
          ? await store?.findTeacher(phone)
          : null;
      final student = isFromFrontPage || _role == _UserRole.student
          ? await store?.findStudent(phone)
          : null;
      if (!mounted) return;
      if (teacher != null && student != null) {
        final role = await _askWhichAccount();
        if (!mounted || role == null) return;
        return role == _UserRole.teacher
            ? _openTeacher(teacher)
            : _openStudent(student);
      }
      if (teacher != null) return _openTeacher(teacher);
      if (student != null) return _openStudent(student);
      setState(
        () => _verificationError =
            'No account with this number was found on this device. Check the number, or ${isFromFrontPage ? 'go back and register' : 'tap Sign up'}.',
      );
    } on Exception catch (error) {
      debugPrint('Logging in failed: ${error.runtimeType}');
      if (!mounted) return;
      setState(
        () => _verificationError =
            'Could not log in. Check your internet connection and try again.',
      );
    } finally {
      if (mounted) setState(() => _isLoggingIn = false);
    }
  }

  Future<_UserRole?> _askWhichAccount() {
    return showDialog<_UserRole>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Which account do you want to open?'),
        children: [
          for (final (role, label) in const [
            (_UserRole.student, 'Student account'),
            (_UserRole.teacher, 'Teacher account'),
          ])
            SimpleDialogOption(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              onPressed: () => Navigator.of(context).pop(role),
              child: Text(label, style: const TextStyle(fontSize: 16)),
            ),
        ],
      ),
    );
  }

  void _openStudent(SavedStudent student) {
    setState(() {
      _role = _UserRole.student;
      _useSavedPerson(student.name, student.country);
      _studentPosition = _savedPosition(student.latitude, student.longitude);
      _step = _FlowStep.dashboard;
    });
    unawaited(_loadTeachers());
  }

  void _openTeacher(SavedTeacher teacher) {
    final profile = teacher.profile;
    Iterable<String> chosen(List<String> options, String saved) =>
        options.where((option) => ', $saved, '.contains(', $option, '));
    setState(() {
      _role = _UserRole.teacher;
      _useSavedPerson(profile.name, teacher.contact.country);
      _areaController.text = profile.area;
      _subjectPreferencesController.text = profile.subjects;
      _teachingLanguageController.text = profile.languages;
      _monthlyFeeController.text = '${profile.monthlyFee}';
      _experienceController.text = '${profile.experienceYears}';
      _teacherBioController.text = profile.bio;
      _qualificationController.text = profile.qualification;
      _achievementsController.text = profile.achievements;
      _teacherClasses
        ..clear()
        ..addAll(chosen(_teachingClassOptions, profile.classes));
      _teacherPreferences
        ..clear()
        ..addAll(
          _teachingPreferenceOptions
              .where(profile.teachingPreferences.contains),
        );
      _teacherPosition = _savedPosition(profile.latitude, profile.longitude);
      _teacherProfiles
        ..removeWhere((other) => !other.isSample && other.id == profile.id)
        ..insert(0, _TeacherProfile.fromRecord(profile));
      _loggedInTeacher = teacher;
      _step = _FlowStep.complete;
    });
  }

  /// Fills in what both roles share after logging in.
  void _useSavedPerson(String name, String countryCode) {
    // Some countries share a calling code, such as the US and Canada.
    _country = countries.firstWhere(
      (country) =>
          country.isoCode == countryCode &&
          country.dialCode == _country.dialCode,
      orElse: () => _country,
    );
    _nameController.text = name;
    _firstName = name.split(RegExp(r'\s+')).first;
    // They accepted the terms when they signed up.
    _acceptedTerms = true;
    _wantsLogin = false;
    _restoredStep = null;
  }

  Position _savedPosition(double latitude, double longitude) => Position(
        latitude: latitude,
        longitude: longitude,
        timestamp: DateTime.now(),
        accuracy: 0,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
      );

  Widget _buildAccountStep() {
    if (_wantsLogin) return _buildLoginForm();
    return Form(
      key: _accountFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSignUpOrLogIn(),
          _heading('Create your teacher account'),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(labelText: 'Your name'),
            validator: (value) => _publicTextProblem(value, 'Enter your name.'),
          ),
          const SizedBox(height: 14),
          ..._buildPhoneSection(isTeacher: true, onSubmitted: _continueAccount),
          const SizedBox(height: 14),
          TextFormField(
            obscureText: !_showPassword,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Create a password',
              helperText: 'At least 8 characters',
              suffixIcon: IconButton(
                onPressed: () => setState(() => _showPassword = !_showPassword),
                tooltip: _showPassword ? 'Hide password' : 'Show password',
                icon: Icon(
                  _showPassword
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                ),
              ),
            ),
            validator: (value) {
              if (value == null || value.length < 8) {
                return 'Use at least 8 characters.';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          _buildTermsAcceptance(_UserRole.teacher),
          const SizedBox(height: 18),
          _primaryButton(
            _verificationLabel,
            icon: Icons.arrow_forward,
            onPressed: _isBusy ? null : _continueAccount,
          ),
          const SizedBox(height: 6),
          _textButton('Back to role selection', _backToFrontPage),
        ],
      ),
    );
  }

  String get _phoneDigits =>
      _phoneController.text.replaceAll(RegExp(r'[^0-9]'), '');

  String get _fullPhone => '+${_country.dialCode} $_phoneDigits';

  bool get _isPhoneVerified => _verifiedPhone == _fullPhone;

  String? get _phoneProblem {
    final digits = _phoneDigits;
    if (digits.isEmpty) return 'Enter your mobile number.';
    if (_country.isoCode == 'IN' && digits.length != 10) {
      return 'Enter the 10-digit number without +91.';
    }
    // International numbers have at most 15 digits with the calling code.
    final dialCode = _country.dialCode;
    if (digits.length < 4 || digits.length + dialCode.length > 15) {
      return 'Enter a valid number without +$dialCode.';
    }
    return null;
  }

  Future<void> _chooseCountry() async {
    final country = await _pickCountry();
    if (country == null || !mounted || country == _country) return;
    setState(() {
      if (country.currency != _country.currency) {
        _monthlyFeeController.clear();
        _maximumMonthlyFee = 0;
      }
      // A city from the previous country no longer applies.
      if (_teacherPosition is _CityPosition) _teacherPosition = null;
      _areaController.clear();
      _areaCity = null;
      if (_studentPosition is _CityPosition) _studentPosition = null;
      _country = country;
      _verificationError = null;
    });
  }

  Future<Country?> _pickCountry() {
    return showDialog<Country>(
      context: context,
      builder: (_) => _SearchDialog<Country>(
        title: 'Choose your country or region',
        searchLabel: 'Search by name or code',
        options: countries,
        nameOf: (country) => country.name,
        codeOf: (country) => country.dialCode,
      ),
    );
  }

  Future<void> _pickCity({required bool forTeacher}) async {
    final city = await showDialog<String>(
      context: context,
      builder: (_) => _SearchDialog<String>(
        title: 'Choose your nearest city',
        searchLabel: 'Type a city name',
        options: [for (final city in _country.cities) city.name],
        nameOf: (city) => city,
        noMatchText:
            'No match found. Choose a bigger city near you, or use your current location.',
      ),
    );
    if (!mounted) return;
    _chooseCity(city, forTeacher: forTeacher);
  }

  Future<void> _pickLanguage(FormFieldState<String> field) async {
    final chosen = splitSubjects(_teachingLanguageController.text);
    final language = await showDialog<String>(
      context: context,
      builder: (_) => _SearchDialog<String>(
        title: 'Choose a language',
        searchLabel: 'Type a language name',
        options: [
          for (final language in worldLanguages)
            if (!chosen.contains(language)) language,
        ],
        nameOf: (language) => language,
        fromText: (text) => text[0].toUpperCase() + text.substring(1),
      ),
    );
    if (!mounted || !field.mounted || language == null) return;
    final alreadyChosen = chosen
        .any((value) => value.toLowerCase() == language.trim().toLowerCase());
    if (!alreadyChosen) _setLanguages(field, [...chosen, language]);
  }

  void _setLanguages(FormFieldState<String> field, List<String> languages) {
    setState(() => _teachingLanguageController.text = languages.join(', '));
    field.didChange(_teachingLanguageController.text);
  }

  /// The area and the city that are saved together as "Lashkar, Gwalior".
  (String?, String?) get _chosenArea {
    final text = _areaController.text.trim();
    if (text.isEmpty) return (null, _areaCity);
    final comma = text.lastIndexOf(', ');
    if (comma < 0) return (text, null);
    return (text.substring(0, comma), text.substring(comma + 2));
  }

  Widget _buildAreaPicker() {
    return FormField<String>(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) => _publicTextProblem(
        _areaController.text,
        'Choose your city and your area.',
      ),
      builder: (field) {
        final (area, city) = _chosenArea;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pickerBox(
              key: 'area-city',
              label: 'Your city',
              value: city,
              icon: Icons.search,
              onTap: () => _pickAreaCity(field),
            ),
            const SizedBox(height: 14),
            _pickerBox(
              key: 'area',
              label: 'Your area',
              value: area,
              icon: Icons.search,
              helper: 'All students see your area and city.',
              // The list depends on the city, so that comes first.
              onTap: () =>
                  city == null ? _pickAreaCity(field) : _pickArea(field, city),
            ),
            if (field.errorText case final String error) ...[
              const SizedBox(height: 4),
              _inlineError(error),
            ],
          ],
        );
      },
    );
  }

  /// Names typed by hand must not break up "area, city".
  String _typedPlace(String text) {
    final name = text.replaceAll(RegExp(r'[,\s]+'), ' ').trim();
    if (name.isEmpty) return text;
    final short = name.length > 50 ? name.substring(0, 50).trim() : name;
    return short[0].toUpperCase() + short.substring(1);
  }

  Future<void> _pickAreaCity(FormFieldState<String> field) async {
    final city = await showDialog<String>(
      context: context,
      builder: (_) => _SearchDialog<String>(
        title: 'Choose your city',
        searchLabel: 'Type a city name',
        options: [for (final city in _country.cities) city.name],
        nameOf: (city) => city,
        fromText: _typedPlace,
      ),
    );
    if (!mounted || !field.mounted || city == null) return;
    if (city != _chosenArea.$2) {
      setState(() {
        _areaController.clear();
        _areaCity = city;
        // The centre of the previous city no longer applies.
        if (_teacherPosition is _CityPosition) _teacherPosition = null;
      });
    }
    await _pickArea(field, city);
  }

  Future<void> _pickArea(FormFieldState<String> field, String city) async {
    final area = await showDialog<String>(
      context: context,
      builder: (_) => _SearchDialog<String>(
        title: 'Choose your area in $city',
        searchLabel: 'Type an area name',
        options: areasOf(_country.isoCode, city),
        nameOf: (area) => area,
        fromText: _typedPlace,
        noMatchText: 'Type the name of your area, without a house number.',
      ),
    );
    if (!mounted || !field.mounted || area == null) return;
    setState(() => _areaController.text = '$area, $city');
    field.didChange(_areaController.text);
  }

  Widget _buildLanguagePicker() {
    return FormField<String>(
      autovalidateMode: AutovalidateMode.onUserInteraction,
      validator: (_) => _publicTextProblem(
        _teachingLanguageController.text,
        'Choose at least one language you want to teach in.',
      ),
      builder: (field) {
        final chosen = splitSubjects(_teachingLanguageController.text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _pickerBox(
              key: 'language-picker',
              label: chosen.isEmpty ? 'Add a language' : 'Add another language',
              value: null,
              icon: Icons.search,
              helper: 'You can add more than one.',
              onTap: () => _pickLanguage(field),
            ),
            if (chosen.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 2,
                children: [
                  for (final language in chosen)
                    InputChip(
                      label: Text(language),
                      deleteButtonTooltipMessage: 'Remove $language',
                      onDeleted: () => _setLanguages(
                        field,
                        [
                          for (final value in chosen)
                            if (value != language) value,
                        ],
                      ),
                    ),
                ],
              ),
            ],
            if (field.errorText case final String error) ...[
              const SizedBox(height: 4),
              _inlineError(error),
            ],
          ],
        );
      },
    );
  }

  Widget _countryPicker({
    required String label,
    required Country country,
    required VoidCallback onTap,
  }) {
    return _pickerBox(
      key: 'country-picker',
      label: label,
      value: '${country.name} (+${country.dialCode})',
      icon: Icons.arrow_drop_down,
      onTap: onTap,
    );
  }

  /// A box that looks like the other form fields and opens a searchable list.
  Widget _pickerBox({
    required String key,
    required String label,
    required String? value,
    required IconData icon,
    required VoidCallback? onTap,
    String? helper,
  }) {
    return Semantics(
      button: true,
      child: InkWell(
        key: ValueKey(key),
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: InputDecorator(
          isEmpty: value == null,
          decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            helperMaxLines: 3,
            suffixIcon: Icon(icon),
          ),
          child: value == null ? null : Text(value),
        ),
      ),
    );
  }

  List<String> get _idTypes =>
      _country.isoCode == 'IN' ? _indianIdTypes : _otherIdTypes;

  String get _verificationLabel => _isSaving
      ? 'Saving…'
      : _isPhoneVerified
          ? 'Next'
          : _isSendingCode
              ? 'Sending...'
              : 'Send code';

  Widget _buildVerificationStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Photo, video and ID',
          'Students see your photo and video. Your documents and ID stay private.',
        ),
        ..._buildTeacherFiles(),
        const SizedBox(height: 24),
        _sectionTitle('Your ID proof'),
        ..._buildIdSection(),
        const SizedBox(height: 19),
        _backAndContinue(
          onBack: () => setState(() => _step = _FlowStep.profile),
          onContinue: _continueTeacherFiles,
          continueLabel: 'Next',
        ),
      ],
    );
  }

  List<Widget> _buildIdSection() {
    return [
      Column(
        key: _idTypeKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _fieldLabel('Which ID do you want to use?'),
          _choices(
            options: _idTypes,
            selected: _idType,
            onSelected: (value) => setState(() {
              if (_idType != value) _idFile = null;
              _idType = value;
              _idTypeError = null;
            }),
          ),
          if (_idTypeError case final String error) ...[
            const SizedBox(height: 4),
            _inlineError(error),
          ],
        ],
      ),
      if (_idType == _aadhaar) ...[
        const SizedBox(height: 12),
        _notice(
          title: 'Hide the first 8 digits',
          body:
              'Use a masked Aadhaar, or cover the first 8 digits before you take the photo. Only the last 4 should show. You can also choose another ID.',
          icon: Icons.visibility_off_outlined,
        ),
      ],
      const SizedBox(height: 18),
      Column(
        key: _idFileKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _pickIdFile,
            style: _uploadButtonStyle(),
            icon: Icon(
              _idFile == null
                  ? Icons.badge_outlined
                  : Icons.check_circle_outline,
              size: 18,
            ),
            label: Text(_idFile?.name ?? 'Choose ID photo or PDF'),
          ),
          const SizedBox(height: 6),
          const Text(
            'JPG, PNG or PDF · up to 10 MB',
            style: TextStyle(color: _muted, fontSize: 13),
          ),
          if (_idFileError case final String error) ...[
            const SizedBox(height: 4),
            _inlineError(error),
          ],
        ],
      ),
      const SizedBox(height: 10),
      Column(
        key: _idConsentKey,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            type: MaterialType.transparency,
            child: CheckboxListTile(
              value: _acceptedIdCheck,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'I agree that Find My Tutor may use this ID to check who I am.',
                style: TextStyle(color: _ink, fontSize: 14, height: 1.45),
              ),
              onChanged: (value) => setState(() {
                _acceptedIdCheck = value ?? false;
                _idConsentError = null;
              }),
            ),
          ),
          if (_idConsentError case final String error) _inlineError(error),
        ],
      ),
      const SizedBox(height: 8),
      const Text(
        'This is a preview: your ID is not uploaded, saved, or checked. Use a sample file, not your real ID.',
        style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
      ),
    ];
  }

  Widget _fieldLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Widget _choices({
    required List<String> options,
    required String? selected,
    required ValueChanged<String> onSelected,
  }) {
    return Wrap(
      spacing: 6,
      children: [
        for (final option in options)
          ChoiceChip(
            label: Text(option),
            selected: option == selected,
            selectedColor: _green,
            checkmarkColor: Colors.white,
            labelStyle: TextStyle(
              color: option == selected ? Colors.white : _ink,
              fontSize: 14,
            ),
            onSelected: (_) => onSelected(option),
          ),
      ],
    );
  }

  Future<void> _pickIdFile() async {
    setState(() => _idFileError = null);
    try {
      const extensions = ['jpg', 'jpeg', 'png', 'pdf'];
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensions,
        allowMultiple: false,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      final file = result.files.single;
      setState(() {
        if (!extensions.contains(file.extension?.toLowerCase())) {
          _idFileError = 'Choose a JPG, PNG or PDF file.';
        } else if (file.size > 10 * 1024 * 1024) {
          _idFileError = 'Choose a file smaller than 10 MB.';
        } else {
          _idFile = file;
        }
      });
    } on PlatformException {
      if (!mounted) return;
      setState(() => _idFileError = 'The file picker could not be opened.');
    }
  }

  List<Widget> _buildPhoneSection({
    required bool isTeacher,
    required VoidCallback onSubmitted,
  }) {
    return [
      _sectionTitle('Verify your mobile number'),
      _countryPicker(
        label: 'Your country',
        country: _country,
        onTap: _chooseCountry,
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _phoneController,
        enabled: !_isBusy,
        keyboardType: TextInputType.phone,
        textInputAction: TextInputAction.done,
        autofillHints: const [AutofillHints.telephoneNumberNational],
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9 ()-]')),
        ],
        decoration: InputDecoration(
          labelText: 'Mobile number',
          prefixText: '+${_country.dialCode} ',
          hintText: _country.isoCode == 'IN' ? 'e.g. 98765 43210' : null,
          // The front page login does not know the role yet.
          helperText: _step == _FlowStep.login
              ? null
              : isTeacher
                  ? 'Shown only to students who paid your demo fee.'
                  : 'Never shown to teachers.',
          helperMaxLines: 2,
        ),
        onChanged: (_) => setState(() => _verificationError = null),
        onFieldSubmitted: (_) => onSubmitted(),
        validator: (_) => _phoneProblem,
      ),
      if (_isPhoneVerified) ...[
        const SizedBox(height: 8),
        const Row(
          children: [
            Icon(Icons.verified_outlined, color: _green, size: 18),
            SizedBox(width: 8),
            Flexible(
              child: Text(
                'Mobile number verified',
                style: TextStyle(
                  color: _green,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ],
      if (_verificationError != null) ...[
        const SizedBox(height: 6),
        _inlineError(_verificationError!),
      ],
    ];
  }

  void _continueTeacherFiles() {
    final needsPhoto = _passportPhoto == null;
    final needsVideo = _introVideo == null;
    final needsDocuments = _teacherDocuments.isEmpty;
    // The country can change after an ID was chosen.
    final needsType = !_idTypes.contains(_idType);
    final needsFile = _idFile == null;
    final needsConsent = !_acceptedIdCheck;
    setState(() {
      _photoError = needsPhoto ? 'Choose one clear photo of yourself.' : null;
      _videoError = needsVideo
          ? 'Choose or record an introductory video to continue.'
          : null;
      _documentsError =
          needsDocuments ? 'Upload at least one PDF document.' : null;
      _idTypeError = needsType ? 'Choose the ID you want to use.' : null;
      _idFileError = needsFile ? 'Choose a photo or PDF of your ID.' : null;
      _idConsentError = needsConsent ? 'Tick this box to continue.' : null;
    });
    final problems = [
      if (needsPhoto) _photoButtonKey.currentContext,
      if (needsVideo) _videoSectionKey.currentContext,
      if (needsDocuments) _documentsButtonKey.currentContext,
      if (needsType) _idTypeKey.currentContext,
      if (needsFile) _idFileKey.currentContext,
      if (needsConsent) _idConsentKey.currentContext,
    ];
    if (problems.isNotEmpty) {
      _goToFirstProblem(problems);
      return;
    }
    setState(() => _step = _FlowStep.registrationPayment);
  }

  /// Finishes the one page that students fill in.
  Future<void> _continueStudent() async {
    if (_isBusy || !_checkFirstPage(_phoneFormKey)) return;
    if (!await _verifyPhone()) return;
    // Students pay no registration fee, so they see the teachers right away.
    if (_studentPosition == null) await _askForLocation(forTeacher: false);
    if (mounted && _studentPosition != null) _finishRegistration();
  }

  /// Shows what is missing on the first page of either role.
  bool _checkFirstPage(GlobalKey<FormState> formKey) {
    final invalidFields = formKey.currentState!.validateGranularly();
    setState(() => _termsAttempted = true);
    if (invalidFields.isNotEmpty || !_acceptedTerms) {
      _goToFirstProblem([
        for (final field in invalidFields) field.context,
        if (!_acceptedTerms) _termsKey.currentContext,
      ]);
      return false;
    }
    _firstName = _nameController.text.trim().split(RegExp(r'\s+')).first;
    return true;
  }

  /// Sends a code and asks for it, unless the number is verified already.
  Future<bool> _verifyPhone([
    String cancelledMessage =
        'Verify your mobile number to finish registration.',
  ]) async {
    if (_isPhoneVerified) return true;
    final phone = _fullPhone;
    setState(() {
      _isSendingCode = true;
      _verificationError = null;
    });
    String? demoCode;
    try {
      demoCode = await _phoneVerifier.sendCode(phone);
    } on Exception {
      if (!mounted) return false;
      setState(
        () => _verificationError =
            'The code could not be sent. Check the number and try again.',
      );
      return false;
    } finally {
      if (mounted) setState(() => _isSendingCode = false);
    }
    if (!mounted) return false;
    final isVerified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CodeDialog(
        verifier: _phoneVerifier,
        phone: phone,
        demoCode: demoCode,
      ),
    );
    if (!mounted) return false;
    setState(() {
      if (isVerified == true) {
        _verifiedPhone = phone;
      } else {
        _verificationError = cancelledMessage;
      }
    });
    return isVerified == true;
  }

  /// Asks for a location, or a city, which the distances in the teacher list
  /// need. Closing the window keeps what was there before.
  Future<void> _askForLocation({required bool forTeacher}) {
    Position? position() => forTeacher ? _teacherPosition : _studentPosition;
    final before = position();
    final (_, areaCity) = _chosenArea;
    final isCityKnown =
        forTeacher && _country.cities.any((option) => option.name == areaCity);
    _locationError = null;
    _locationHelp = null;
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => StatefulBuilder(
        builder: (context, refresh) {
          Future<void> run(Future<void> Function() action) async {
            final work = action();
            refresh(() {});
            await work;
            if (!context.mounted) return;
            if (!identical(position(), before)) {
              Navigator.of(context).pop();
            } else {
              refresh(() {});
            }
          }

          final help = _locationHelp;
          return PopScope(
            canPop: !_isFetchingLocation,
            child: AlertDialog(
              scrollable: true,
              icon: const Icon(
                Icons.location_on_outlined,
                color: _green,
                size: 34,
              ),
              title: const Text(
                'Allow your location?',
                textAlign: TextAlign.center,
              ),
              content: SizedBox(
                width: 360,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      forTeacher
                          ? 'Allow it while you are at home, so that students near you can find you. They see only your area and the distance.'
                          : 'We use it to show teachers near you. Teachers never see it.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: _muted, fontSize: 14),
                    ),
                    if (_locationError != null) ...[
                      const SizedBox(height: 12),
                      _inlineError(_locationError!),
                    ],
                    if (help != null) ...[
                      const SizedBox(height: 8),
                      _buildLocationHelp(
                        help,
                        onOpenSettings: () =>
                            run(() => _openLocationSettings(help)),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _isFetchingLocation
                          ? null
                          : () => run(
                                () => _captureLocation(forTeacher: forTeacher),
                              ),
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      child: Text(
                        _isFetchingLocation
                            ? 'Getting location...'
                            : 'Allow location',
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: _isFetchingLocation
                          ? null
                          : () => run(
                                () async => isCityKnown
                                    ? _chooseCity(areaCity, forTeacher: true)
                                    : await _pickCity(forTeacher: forTeacher),
                              ),
                      child: Text(
                        isCityKnown
                            ? 'Use $areaCity instead'
                            : 'Choose my city instead',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildRegistrationPaymentStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Pay the registration fee',
          'Your number is verified. This is the last step.',
        ),
        _notice(
          title: 'Registration fee: ₹99',
          body:
              '₹99 for the first 999 teachers, then ₹199. This is a preview: no money is taken, so do not enter card or bank details.',
          icon: Icons.payments_outlined,
        ),
        const SizedBox(height: 19),
        _primaryButton(
          _isSaving ? 'Saving your profile…' : 'Simulate payment · ₹99',
          icon: Icons.lock_outline,
          onPressed: _isSaving ? null : _finishRegistration,
        ),
        const SizedBox(height: 6),
        _textButton(
          'Back to photo, video and ID',
          () => setState(() => _step = _FlowStep.verification),
        ),
      ],
    );
  }

  Future<void> _continueAccount() async {
    if (_isBusy || !_checkFirstPage(_accountFormKey)) return;
    if (!await _verifyPhone()) return;
    setState(() => _step = _FlowStep.profile);
  }

  Widget _buildTermsAcceptance(_UserRole role) {
    final roleLabel = role == _UserRole.student ? 'Student' : 'Teacher';
    return Column(
      key: _termsKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              height: 40,
              child: Checkbox(
                value: _acceptedTerms,
                activeColor: _green,
                onChanged: (value) =>
                    setState(() => _acceptedTerms = value ?? false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: GestureDetector(
                  onTap: () => setState(() => _acceptedTerms = !_acceptedTerms),
                  child: Text(
                    'I agree to the $roleLabel Terms and Conditions.',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 14,
                      height: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_termsAttempted && !_acceptedTerms) ...[
          const SizedBox(height: 5),
          const Text(
            'Accept the terms to continue.',
            style: TextStyle(color: _errorColor, fontSize: 14),
          ),
        ],
        TextButton(
          onPressed: () => _showTermsAndConditions(role),
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            foregroundColor: _green,
          ),
          child: Text('Read $roleLabel Terms and Conditions'),
        ),
      ],
    );
  }

  Future<void> _showTermsAndConditions(_UserRole role) async {
    final isTeacher = role == _UserRole.teacher;
    final title = '${isTeacher ? 'Teacher' : 'Student'} Terms and Conditions';
    final sections = isTeacher
        ? [
            '1. Preview service: Find My Tutor is a prototype. ${_savesOnline ? 'Your profile and mobile number are saved in the online database of Find My Tutor. Your password, photo, video, documents, and ID are not. Students can see your profile once it is approved.' : 'Accounts and profiles are not created on a server, and your profile is only available during this app session.'} ${kIsWeb ? 'The form is saved on your device for up to 30 days so you can continue later, except your password, exact location, and files.' : 'An unfinished form does not come back after you close the app.'} Demo chat messages are not sent to anyone and are deleted when the app closes.',
            '2. Accurate profile: Provide truthful details about your identity, qualifications, achievements, subjects, teaching preferences, and expected monthly fee. Do not claim credentials or results you do not have. Teachers add an ID proof when registering. Aadhaar is one choice, with the first 8 digits hidden; another government ID is accepted too. Other users never see it, and this preview does not upload, save, or check it.',
            '3. Teaching content: Only upload photos, videos, and documents you are allowed to use. The preview does not verify credentials or process uploaded documents.',
            '4. Fees and payments: The planned registration fee is ₹99 for the first 999 teachers to register, then ₹199. Students pay no registration fee. This preview does not track promotion eligibility or collect payment. Your expected monthly fee is informational only. Chat and the online classroom open only after the demo fee for that teacher is paid. The demo fee is paid to Find My Tutor and counts towards the first monthly fee if lessons continue. The online classroom is a demo: no one else is connected and nothing is recorded. The ₹99 demo payment is simulated; no money is collected, no lesson is booked, and no refund is processed. Any refund message shown is not an active payment promise.',
            '5. Location and privacy: After your teaching details, a window asks for your location. You can use your city instead. Students can see your basic teaching details, photo, introductory video, area and city, and an approximate distance. Your mobile number is shown only to a student whose demo fee for you is paid. Your ID proof, documents, and exact coordinates are not shown to them.${_savesOnline ? ' Your map location is saved online only to about 1 km.' : ''} Do not put contact details in your profile, photo, or video.',
            '6. Safe conduct: Treat students respectfully, protect their personal information, and involve a parent or guardian when teaching minors.',
          ]
        : [
            '1. Preview service: Find My Tutor is a prototype. ${_savesOnline ? 'Your name, mobile number, country, approximate location, the teachers you choose, and your demo bookings are saved in the online database of Find My Tutor. Teachers cannot see them there.' : 'Student details are not saved to an account on a server.'} ${kIsWeb ? 'The form is saved on your device for up to 30 days so you can continue later, except your exact location.' : 'An unfinished form does not come back after you close the app.'} Demo chat messages are not sent to anyone and are deleted when the app closes.',
            '2. Accurate details: Provide a name and mobile number you are authorized to use. Keep your sign-in or contact details private. A teacher’s mobile number is shown to you only after your demo fee for that teacher is paid. Use it only to arrange lessons, and do not share it.',
            '3. Location and privacy: After your mobile number is verified, a window asks for your location. You can choose your city instead. It is used to show teachers within your chosen distance, starting at 20 km; your precise coordinates are not shown to teachers.',
            '4. Teachers and lessons: Review a teacher’s profile, qualifications, teaching preferences, and expected monthly fee before choosing. The preview does not verify credentials or book lessons.',
            '5. Fees and refunds: Students pay no registration fee. Chat and the online classroom open only after the demo fee for that teacher is paid. The demo fee is paid to Find My Tutor and counts towards the first monthly fee if lessons continue. The online classroom is a demo: no one else is connected and nothing is recorded. The ₹99 demo lesson payment is simulated; no money is collected, no lesson is booked, and no refund is processed in this preview. Any refund message shown is not an active payment promise.',
            '6. Minors and safety: Students under 18 should use the service with a parent or legal guardian’s permission and supervision. Treat teachers and other users respectfully.',
          ];

    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480, maxHeight: 400),
          child: SingleChildScrollView(
            child: Text(
              [
                ...sections,
                'These are draft terms for the preview and should be reviewed and replaced with official terms before public launch.',
              ].join('\n\n'),
              style: const TextStyle(color: _muted, fontSize: 14, height: 1.6),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'What would you like to do?',
          'Pick one to begin.',
        ),
        _roleCard(
          icon: Icons.menu_book_outlined,
          title: 'I’m here to learn',
          label: 'STUDENT REGISTRATION',
          description: 'For children, students, adults, and seniors.',
          role: _UserRole.student,
        ),
        const SizedBox(height: 11),
        _roleCard(
          icon: Icons.co_present_outlined,
          title: 'I’m here to teach',
          label: 'TUTOR REGISTRATION',
          description: 'Any school subject, skill, art, or sport.',
          role: _UserRole.teacher,
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _openLogin,
          icon: const Icon(Icons.login, size: 20),
          label: const Text(
            'Already a user? Log in',
            textAlign: TextAlign.center,
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: _loginBlue,
            backgroundColor: const Color(0xFFEEF4FF),
            minimumSize: const Size(0, 52),
            side: const BorderSide(color: _loginBlue, width: 1.5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  void _openLogin() {
    setState(() {
      // Logging in can change the number, so a teacher's unfinished form goes
      // back to the page that checks it.
      if (_role == _UserRole.teacher) _restoredStep = _FlowStep.account;
      _wantsLogin = false;
      _verificationError = null;
      _step = _FlowStep.login;
    });
  }

  void _chooseRole(_UserRole role) {
    final restoredStep = _restoredStep;
    setState(() {
      if (restoredStep != null && _role == role) {
        _step = restoredStep;
        return;
      }
      if (_role != null) {
        // The saved details belong to the other role.
        _nameController.clear();
        _phoneController.clear();
      }
      _restoredStep = null;
      _wantsLogin = false;
      _role = role;
      _categoryFilter = '';
      _acceptedTerms = false;
      _termsAttempted = false;
      _step = role == _UserRole.student ? _FlowStep.profile : _FlowStep.account;
    });
  }

  Widget _roleCard({
    required IconData icon,
    required String title,
    String? label,
    required String description,
    required _UserRole role,
  }) {
    final isTeacher = role == _UserRole.teacher;
    return Material(
      color: isTeacher ? const Color(0xFFF1F7F1) : const Color(0xFFFFF6EC),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _chooseRole(role),
        child: Container(
          constraints: const BoxConstraints(minHeight: 92),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(
              color:
                  isTeacher ? const Color(0xFFCFE0D1) : const Color(0xFFF3DCC2),
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isTeacher ? _green : _orange,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (label != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        label,
                        style: const TextStyle(
                          color: _green,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward, color: _muted, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStudentProfileStep() {
    if (_wantsLogin) return _buildLoginForm();
    return Form(
      key: _phoneFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildSignUpOrLogIn(),
          _heading('Student registration'),
          TextFormField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            autofillHints: const [AutofillHints.name],
            decoration: const InputDecoration(
              labelText: 'Student name',
              hintText: 'e.g. Alex Morgan',
              helperText:
                  'For a child, a parent or guardian fills in this form.',
              helperMaxLines: 2,
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter the student’s name.'
                : null,
          ),
          const SizedBox(height: 22),
          ..._buildPhoneSection(
              isTeacher: false, onSubmitted: _continueStudent),
          const SizedBox(height: 14),
          _buildTermsAcceptance(_UserRole.student),
          const SizedBox(height: 14),
          _backAndContinue(
            onBack: _backToFrontPage,
            onContinue: _continueStudent,
            continueLabel: _verificationLabel,
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(
          text,
          style: const TextStyle(
            color: _ink,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  /// Scrolls to the topmost problem and puts the cursor in it.
  void _goToFirstProblem(List<BuildContext?> problems) {
    // Wait for the error messages to be laid out before measuring.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      BuildContext? first;
      var firstTop = double.infinity;
      for (final problem in problems) {
        if (problem == null || !problem.mounted) continue;
        final box = problem.findRenderObject();
        if (box is! RenderBox) continue;
        final top = box.localToGlobal(Offset.zero).dy;
        if (top < firstTop) {
          firstTop = top;
          first = problem;
        }
      }
      if (first == null) return;
      // Scroll before focusing, because a text box also scrolls when focused.
      await Scrollable.ensureVisible(
        first,
        alignment: 0.1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
      if (first.mounted) _focusInside(first);
    });
  }

  /// Focuses the text box inside [section], or its first control if it has none.
  void _focusInside(BuildContext section) {
    FocusNode? firstControl;
    for (final node in FocusScope.of(section).traversalDescendants) {
      final nodeContext = node.context;
      if (nodeContext == null || !node.canRequestFocus) continue;
      var isInside = false;
      nodeContext.visitAncestorElements((ancestor) {
        isInside = ancestor == section;
        return !isInside;
      });
      if (!isInside) continue;
      if (nodeContext.findAncestorStateOfType<EditableTextState>() != null) {
        node.requestFocus();
        return;
      }
      firstControl ??= node;
    }
    firstControl?.requestFocus();
  }

  Widget _buildTeacherDashboard({required bool isWide}) {
    final query = _teacherSearchController.text.trim().toLowerCase();
    final subjectOptions = _teacherProfiles
        .expand((teacher) => splitSubjects(teacher.subjects))
        .where(
          (subject) =>
              _categoryFilter.isEmpty ||
              categoriesOf(subject).contains(_categoryFilter),
        )
        .toSet()
        .toList()
      ..sort();
    final languageOptions = _teacherProfiles
        .expand((teacher) => teacher.language.split(','))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    final taughtClasses = _teacherProfiles
        .expand((teacher) => teacher.classes.split(','))
        .map((value) => value.trim())
        .toSet();
    final classOptions =
        _teachingClassOptions.where(taughtClasses.contains).toList();
    final nearbyTeachers = _teacherProfiles.where((teacher) {
      if (_searchRadiusKm != _anyDistance &&
          _distanceToStudent(teacher) > _searchRadiusKm) {
        return false;
      }
      if (_categoryFilter.isNotEmpty &&
          !categoriesOf(teacher.subjects).contains(_categoryFilter)) {
        return false;
      }
      if (_subjectFilter.isNotEmpty &&
          !splitSubjects(teacher.subjects).contains(_subjectFilter)) {
        return false;
      }
      if (_maximumMonthlyFee > 0 &&
          (teacher.currency != 'INR' ||
              teacher.monthlyFee > _maximumMonthlyFee)) {
        return false;
      }
      if (_languageFilter.isNotEmpty &&
          !teacher.language
              .split(',')
              .map((language) => language.trim())
              .contains(_languageFilter)) {
        return false;
      }
      if (_classFilter.isNotEmpty &&
          !teacher.classes
              .split(',')
              .map((studentClass) => studentClass.trim())
              .contains(_classFilter)) {
        return false;
      }
      if (query.isEmpty) return true;
      final searchableDetails = [
        teacher.name,
        teacher.area,
        teacher.subjects,
        ...categoriesOf(teacher.subjects),
        teacher.classes,
        teacher.language,
        teacher.bio,
        teacher.qualification,
        teacher.achievements,
        teacher.teachingPreferences.join(' '),
      ].join(' ').toLowerCase();
      return searchableDetails.contains(query);
    }).toList()
      ..sort(
        (first, second) {
          if (_teacherOrder == _TeacherOrder.mostExperienced &&
              first.experienceYears != second.experienceYears) {
            return second.experienceYears.compareTo(first.experienceYears);
          }
          return _distanceToStudent(first)
              .compareTo(_distanceToStudent(second));
        },
      );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: EdgeInsets.all(isWide ? 24 : 18),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF1E9),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.school_outlined,
                  color: _green,
                  size: 25,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'STUDENT DASHBOARD',
                      style: TextStyle(
                        color: _green,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'Welcome back, $_firstName',
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Discover teachers near ${switch (_studentPosition) {
                        _CityPosition(:final city) => city,
                        _ => 'you',
                      }}.',
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
              if (isWide) ...[
                const SizedBox(width: 16),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF3F7F2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: _green,
                        size: 16,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        _searchRadiusKm == _anyDistance
                            ? 'Searching any distance'
                            : '$_searchRadiusKm km search radius',
                        style: const TextStyle(
                          color: _green,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        TextField(
          key: const ValueKey('teacher-search'),
          controller: _teacherSearchController,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'Search a teacher or subject',
            prefixIcon: const Icon(Icons.search, color: _muted),
            filled: true,
            fillColor: Colors.white,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: _line),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: _line),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(11),
              borderSide: const BorderSide(color: _green, width: 1.4),
            ),
          ),
        ),
        const SizedBox(height: 14),
        _buildCategoryFilter(isWide: isWide),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (!isWide)
              OutlinedButton.icon(
                key: const ValueKey('toggle-filters'),
                onPressed: () => setState(() => _showFilters = !_showFilters),
                style: _smallButtonStyle,
                icon: const Icon(Icons.tune, size: 18),
                label: Text(
                  _showFilters
                      ? 'Hide filters'
                      : _hasTeacherFilters
                          ? 'Filters (on)'
                          : 'Filters',
                ),
              ),
            OutlinedButton.icon(
              onPressed: _openMessages,
              style: _smallButtonStyle,
              icon: const Icon(Icons.forum_outlined, size: 18),
              label: const Text('Messages'),
            ),
          ],
        ),
        if (isWide || _showFilters) ...[
          const SizedBox(height: 14),
          _buildTeacherFilters(
            isWide: isWide,
            subjects: subjectOptions,
            languages: languageOptions,
            classes: classOptions,
          ),
        ],
        if (!isWide && _showFilters) ...[
          const SizedBox(height: 14),
          _buildDistanceAndOrder(),
        ],
        const SizedBox(height: 22),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 270, child: _buildStudentSummaryCard()),
              const SizedBox(width: 20),
              Expanded(
                child: _buildTeacherResults(
                  nearbyTeachers,
                  query: query,
                  isWide: true,
                ),
              ),
            ],
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTeacherResults(
                nearbyTeachers,
                query: query,
                isWide: false,
              ),
              const SizedBox(height: 10),
              _buildStudentSummaryCard(),
            ],
          ),
      ],
    );
  }

  ButtonStyle get _smallButtonStyle => OutlinedButton.styleFrom(
        foregroundColor: _green,
        side: const BorderSide(color: Color(0xFFC9D6CB)),
        backgroundColor: Colors.white,
      );

  Widget _buildCategoryFilter({required bool isWide}) {
    final chips = [
      _CategoryChip(
        label: 'All teachers',
        icon: Icons.groups_outlined,
        selected: _categoryFilter.isEmpty,
        onSelected: () => _filterByCategory(''),
      ),
      for (final category in teacherCategories)
        _CategoryChip(
          label: category.name,
          icon: category.icon,
          selected: _categoryFilter == category.name,
          onSelected: () => _filterByCategory(category.name),
        ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'What type of teacher do you need?',
          style: TextStyle(
            color: _ink,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        if (isWide)
          Wrap(spacing: 7, runSpacing: 7, children: chips)
        else
          // One row that slides sideways, so teachers stay on the screen.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(spacing: 7, children: chips),
          ),
      ],
    );
  }

  void _filterByCategory(String category) {
    setState(() {
      _categoryFilter = category;
      // The chosen subject may not belong to the new type of teacher.
      _subjectFilter = '';
    });
  }

  bool get _hasTeacherFilters =>
      _categoryFilter.isNotEmpty ||
      _subjectFilter.isNotEmpty ||
      _maximumMonthlyFee > 0 ||
      _languageFilter.isNotEmpty ||
      _classFilter.isNotEmpty;

  Widget _buildTeacherFilters({
    required bool isWide,
    required List<String> subjects,
    required List<String> languages,
    required List<String> classes,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Filter teachers',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_hasTeacherFilters)
                TextButton(
                  key: const ValueKey('clear-teacher-filters'),
                  onPressed: () => setState(() {
                    _categoryFilter = '';
                    _subjectFilter = '';
                    _maximumMonthlyFee = 0;
                    _languageFilter = '';
                    _classFilter = '';
                  }),
                  child: const Text('Clear filters'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              SizedBox(
                width: isWide ? 190 : 145,
                child: _buildStringTeacherFilter(
                  key: 'filter-subject',
                  label: 'Subject',
                  anyLabel: 'Any subject',
                  value: _subjectFilter,
                  options: subjects,
                  onChanged: (value) =>
                      setState(() => _subjectFilter = value ?? ''),
                ),
              ),
              // The budget steps are in rupees, so they only suit that currency.
              if (_country.currency == 'INR')
                SizedBox(
                  width: isWide ? 190 : 145,
                  child: DropdownButtonFormField<int>(
                    key: const ValueKey('filter-monthly-fee'),
                    initialValue: _maximumMonthlyFee,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Monthly fee',
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('Any budget'),
                      ),
                      ..._monthlyFeeFilterOptions.map(
                        (fee) => DropdownMenuItem(
                          value: fee,
                          child: Text(
                            'Up to ${_formatMonthlyFee(fee, 'INR')}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                    onChanged: (value) =>
                        setState(() => _maximumMonthlyFee = value ?? 0),
                  ),
                ),
              SizedBox(
                width: isWide ? 190 : double.infinity,
                child: _buildStringTeacherFilter(
                  key: 'filter-language',
                  label: 'Language',
                  anyLabel: 'Any language',
                  value: _languageFilter,
                  options: languages,
                  onChanged: (value) =>
                      setState(() => _languageFilter = value ?? ''),
                ),
              ),
              SizedBox(
                // Wide enough for names such as Sports and fitness classes.
                width: isWide ? 260 : double.infinity,
                child: _buildStringTeacherFilter(
                  key: 'filter-class',
                  label: 'Class',
                  anyLabel: 'Any class',
                  value: _classFilter,
                  options: classes,
                  onChanged: (value) =>
                      setState(() => _classFilter = value ?? ''),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStringTeacherFilter({
    required String key,
    required String label,
    required String anyLabel,
    required String value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      key: ValueKey(key),
      initialValue: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 10,
        ),
      ),
      items: [
        DropdownMenuItem(value: '', child: Text(anyLabel)),
        ...options.map(
          (option) => DropdownMenuItem(
            value: option,
            child: Text(option, overflow: TextOverflow.ellipsis),
          ),
        ),
      ],
      onChanged: onChanged,
    );
  }

  Widget _buildStudentSummaryCard() {
    final name = _nameController.text.trim();
    final initials = name
        .split(RegExp(r'\s+'))
        .take(2)
        .map((part) => part.isEmpty ? '' : part[0])
        .join()
        .toUpperCase();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: const Color(0xFFEAF1E9),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: _green,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'STUDENT PROFILE',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Divider(color: _line, height: 1),
          const SizedBox(height: 15),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF5F7F4),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_outlined,
                  color: _green,
                  size: 16,
                ),
                const SizedBox(width: 7),
                Expanded(
                  child: Text(
                    _searchRadiusKm == _anyDistance
                        ? 'Showing teachers at any distance. Your exact location stays private.'
                        : 'Nearby search uses a $_searchRadiusKm km radius. Your exact location stays private.',
                    style: const TextStyle(
                      color: _muted,
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDistanceAndOrder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'How far can the teacher be?',
          style: TextStyle(
            color: _muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: _nearbyRadiusOptionsKm.map((radiusKm) {
            return ChoiceChip(
              label: Text(
                radiusKm == _anyDistance ? 'Far away too' : '$radiusKm km',
              ),
              selected: _searchRadiusKm == radiusKm,
              selectedColor: const Color(0xFFEAF1E9),
              labelStyle: TextStyle(
                color: _searchRadiusKm == radiusKm ? _green : _muted,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (selected) {
                if (selected) setState(() => _searchRadiusKm = radiusKm);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        const Text(
          'Show first',
          style: TextStyle(
            color: _muted,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (final (order, label) in const [
              (_TeacherOrder.nearest, 'Nearest'),
              (_TeacherOrder.mostExperienced, 'Most experienced'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: _teacherOrder == order,
                selectedColor: const Color(0xFFEAF1E9),
                labelStyle: TextStyle(
                  color: _teacherOrder == order ? _green : _muted,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
                onSelected: (_) => setState(() => _teacherOrder = order),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildTeacherResults(
    List<_TeacherProfile> teachers, {
    required String query,
    required bool isWide,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _categoryFilter.isEmpty
                        ? 'Teachers for you'
                        : 'Teachers for $_categoryFilter',
                    style: const TextStyle(
                      color: _ink,
                      fontSize: 21,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${teachers.length} ${teachers.length == 1 ? 'match' : 'matches'} · ${_teacherOrder == _TeacherOrder.nearest ? 'nearest first' : 'most experienced first'}',
                    style: const TextStyle(color: _muted, fontSize: 14),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF3F7F2),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                _searchRadiusKm == _anyDistance
                    ? 'Any distance'
                    : 'Within $_searchRadiusKm km',
                style: const TextStyle(
                  color: _green,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        if (isWide) ...[
          const SizedBox(height: 13),
          _buildDistanceAndOrder(),
        ],
        const SizedBox(height: 14),
        if (_couldNotLoadTeachers) ...[
          _notice(
            title: 'Some teachers could not be loaded',
            body: 'Check your internet connection and try again.',
            icon: Icons.cloud_off_outlined,
          ),
          _textButton('Load teachers again', _loadTeachers),
        ],
        if (teachers.isEmpty)
          _notice(
            title: query.isEmpty && !_hasTeacherFilters
                ? 'No nearby teachers yet'
                : 'No matching teachers found',
            body: query.isEmpty && !_hasTeacherFilters
                ? 'There are no teacher profiles within $_searchRadiusKm km of your location.'
                : 'Try another type of teacher, clear your search and filters, or choose a bigger search radius.',
            icon: Icons.location_searching,
          ),
        if (teachers.isEmpty && _searchRadiusKm != _anyDistance) ...[
          const SizedBox(height: 10),
          _primaryButton(
            'Show teachers far away too',
            icon: Icons.public,
            onPressed: () => setState(() => _searchRadiusKm = _anyDistance),
          ),
        ],
        ...teachers.map(_teacherCard),
      ],
    );
  }

  String _distanceLabel(_TeacherProfile teacher) {
    final km = _distanceToStudent(teacher);
    final distance = km < 1
        ? 'Less than 1 km away'
        : 'About ${km.toStringAsFixed(km < 100 ? 1 : 0)} km away';
    if (km <= _farAwayKm) return distance;
    return teacher.teachesOnline
        ? '$distance · teaches online'
        : '$distance · no online classes';
  }

  String _experienceLabel(_TeacherProfile teacher) =>
      switch (teacher.experienceYears) {
        0 => 'New to teaching',
        1 => '1 year of teaching experience',
        final years => '$years years of teaching experience',
      };

  double _distanceToStudent(_TeacherProfile teacher) {
    final student = _studentPosition!;
    return _distanceBetweenKm(
      student.latitude,
      student.longitude,
      teacher.latitude,
      teacher.longitude,
    );
  }

  /// What the location window saved, with a way to change it.
  Widget _buildSavedLocation(Position location) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 18),
        _fieldLabel('Your home location'),
        Text(
          location is _CityPosition
              ? 'Using ${location.city} as your location. Distances are approximate.'
              : 'Location ready. Students see only your area and the distance.',
          style: const TextStyle(color: _green, fontSize: 13, height: 1.5),
        ),
        TextButton(
          onPressed: () => _askForLocation(forTeacher: true),
          child: const Text('Change location'),
        ),
      ],
    );
  }

  void _chooseCity(String? city, {required bool forTeacher}) {
    if (city == null) return;
    final position = _CityPosition(
      _country.cities.firstWhere((option) => option.name == city),
    );
    setState(() {
      if (forTeacher) {
        _teacherPosition = position;
      } else {
        _studentPosition = position;
      }
      _locationError = null;
      _locationHelp = null;
    });
  }

  Widget _buildLocationHelp(
    LocationHelp help, {
    required VoidCallback onOpenSettings,
  }) {
    final needsPermission = help == LocationHelp.appPermission;
    final steps = kIsWeb
        ? [
            if (needsPermission) ...[
              'Select the icon beside the web address at the top of your browser.',
              'Set Location to Allow for this site.',
            ] else ...[
              'Turn on location in your computer or phone settings.',
              'Make sure your browser is allowed to use it.',
            ],
            'Come back here and tap “Allow location” again. If it is still blocked, reload the page; you will need to fill in this form again.',
          ]
        : [
            if (needsPermission)
              'Open settings and allow location for Find My Tutor.'
            else
              'Open settings and turn on location.',
            'Come back here and tap “Allow location” again.',
          ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFCF9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFC9D6CB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            needsPermission
                ? 'How to allow location'
                : 'How to turn on location',
            style: const TextStyle(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final (index, step) in steps.indexed) ...[
            const SizedBox(height: 5),
            Text(
              '${index + 1}. $step',
              style: const TextStyle(color: _ink, fontSize: 14, height: 1.5),
            ),
          ],
          if (!kIsWeb) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onOpenSettings,
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: const Text('Open settings'),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openLocationSettings(LocationHelp help) async {
    var opened = false;
    try {
      opened = await widget.settingsOpener(help);
    } on PlatformException {
      // Handled below, the same as settings that could not be opened.
    }
    if (opened || !mounted) return;
    setState(
      () => _locationError =
          'Could not open settings. Open your device settings yourself and allow location.',
    );
  }

  Future<void> _captureLocation({required bool forTeacher}) async {
    setState(() {
      _isFetchingLocation = true;
      _locationError = null;
      _locationHelp = null;
    });

    try {
      final position = widget.locationProvider == null
          ? await _requestDeviceLocation()
          : await widget.locationProvider!();
      if (!mounted) return;
      setState(() {
        if (forTeacher) {
          _teacherPosition = position;
        } else {
          _studentPosition = position;
        }
      });
    } on _LocationFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _locationError = error.message;
        _locationHelp = error.help;
      });
    } on TimeoutException {
      if (!mounted) return;
      setState(
        () => _locationError =
            'Location lookup timed out. Check your signal and try again.',
      );
    } on LocationServiceDisabledException {
      if (!mounted) return;
      setState(() {
        _locationError =
            'Turn on location services, then try sharing your location again.';
        _locationHelp = LocationHelp.locationServices;
      });
    } on PermissionDeniedException {
      if (!mounted) return;
      setState(() {
        _locationError =
            'Location permission was denied. Allow location access in your device or browser settings.';
        _locationHelp = LocationHelp.appPermission;
      });
    } on PositionUpdateException {
      if (!mounted) return;
      setState(() {
        _locationError =
            'Your location is not available right now. Check that location is turned on, then try again.';
        _locationHelp = LocationHelp.locationServices;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(
        () => _locationError =
            'Could not get your location (${error.code}). Check your location settings and try again.',
      );
    } finally {
      if (mounted) {
        setState(() => _isFetchingLocation = false);
      }
    }
  }

  Future<Position> _requestDeviceLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const _LocationFailure(
        'Turn on location services, then try sharing your location again.',
        LocationHelp.locationServices,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const _LocationFailure(
        'Location permission was denied. Allow location access to continue.',
        LocationHelp.appPermission,
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const _LocationFailure(
        'Location permission is blocked. Allow it in your device or browser settings, then try again.',
        LocationHelp.appPermission,
      );
    }

    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }

  Widget _buildProfilePhoto(_TeacherProfile profile, {required double radius}) {
    final ImageProvider<Object>? image;
    if (profile.profilePhotoBytes != null) {
      image = MemoryImage(profile.profilePhotoBytes!);
    } else if (profile.profilePhotoAsset != null) {
      image = AssetImage(profile.profilePhotoAsset!);
    } else {
      image = null;
    }

    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFEAF1E9),
      backgroundImage: image,
      child: image == null
          ? Text(
              profile.initials,
              style: const TextStyle(
                color: _green,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }

  /// Subjects in the colour and with the picture of their type.
  Widget _subjectTags(_TeacherProfile teacher) {
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final subject in splitSubjects(teacher.subjects))
          () {
            final names = categoriesOf(subject);
            final category = teacherCategories.firstWhere(
              (category) => names.contains(category.name),
            );
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
              decoration: BoxDecoration(
                color: category.color,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(category.icon, color: _ink, size: 17),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      subject,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }(),
      ],
    );
  }

  /// What most people compare first: the fee, distance, experience, and demo.
  List<Widget> _mainFacts(_TeacherProfile teacher) => [
        _fact(
          Icons.payments_outlined,
          _formatMonthlyFee(teacher.monthlyFee, teacher.currency),
          isStrong: true,
        ),
        if (teacher.area.isNotEmpty) _fact(Icons.home_outlined, teacher.area),
        _fact(Icons.place_outlined, _distanceLabel(teacher)),
        _fact(Icons.workspace_premium_outlined, _experienceLabel(teacher)),
        _fact(
          Icons.video_camera_front_outlined,
          'Demo lesson: ${_demoLabel(teacher)}',
        ),
      ];

  Widget _fact(IconData icon, String text, {bool isStrong = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _green, size: 20),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: _ink,
                fontSize: isStrong ? 16 : 14,
                fontWeight: isStrong ? FontWeight.w700 : FontWeight.w400,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacherCard(_TeacherProfile profile) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080E2D20),
            blurRadius: 18,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _buildProfilePhoto(profile, radius: 28),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile.name,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      profile.isSample
                          ? 'Teacher · Sample profile'
                          : 'Teacher · New profile',
                      style: const TextStyle(color: _muted, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _subjectTags(profile),
          const SizedBox(height: 10),
          ..._mainFacts(profile),
          _fact(Icons.groups_outlined, 'Teaches: ${profile.classes}'),
          _fact(Icons.language_outlined, 'Teaches in: ${profile.language}'),
          if (profile.isSample && profile.rating != null)
            _fact(
              Icons.star_rounded,
              '${profile.rating!.toStringAsFixed(1)} / 5 · ${profile.reviewCount} sample reviews',
            ),
          const SizedBox(height: 15),
          FilledButton(
            onPressed: () => setState(() {
              _selectedTeacher = profile;
              _step = _FlowStep.teacherDetails;
            }),
            style: FilledButton.styleFrom(
              backgroundColor: _green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            child: const Text('View profile'),
          ),
        ],
      ),
    );
  }

  Widget _teacherFeedback(_TeacherProfile profile) {
    final rating = profile.rating;
    final hasSampleFeedback = profile.isSample &&
        rating != null &&
        profile.reviewCount > 0 &&
        profile.sampleFeedback != null;

    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        border: Border.all(color: const Color(0xFFF0E8D8)),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasSampleFeedback)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              runSpacing: 4,
              children: [
                ...List.generate(
                  5,
                  (index) => Icon(
                    index < rating.round()
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: const Color(0xFFD59B35),
                    size: 15,
                  ),
                ),
                Text(
                  '${rating.toStringAsFixed(1)} / 5 · ${profile.reviewCount} sample reviews',
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            )
          else
            const Row(
              children: [
                Icon(
                  Icons.star_outline_rounded,
                  color: _muted,
                  size: 16,
                ),
                SizedBox(width: 5),
                Expanded(
                  child: Text(
                    'No ratings or feedback yet',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          if (hasSampleFeedback) ...[
            const SizedBox(height: 8),
            const Text(
              'SAMPLE STUDENT FEEDBACK',
              style: TextStyle(
                color: _muted,
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '“${profile.sampleFeedback}”',
              style: const TextStyle(
                color: _ink,
                fontSize: 14,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Example only · not collected from students',
              style: TextStyle(color: _muted, fontSize: 12),
            ),
          ] else
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                'New teacher profiles start unrated.',
                style: TextStyle(color: _muted, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTeacherDetails({required bool isWide}) {
    final teacher = _selectedTeacher!;
    final video = teacher.introVideo;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() {
                  _selectedTeacher = null;
                  _step = _FlowStep.dashboard;
                }),
                style: TextButton.styleFrom(foregroundColor: _green),
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Back to teachers'),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: EdgeInsets.all(isWide ? 30 : 18),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: _line),
                borderRadius: BorderRadius.circular(17),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      _buildProfilePhoto(teacher, radius: 40),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              teacher.name,
                              style: const TextStyle(
                                color: _ink,
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.4,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              teacher.isSample
                                  ? 'Teacher · Sample profile'
                                  : 'Teacher · New profile',
                              style:
                                  const TextStyle(color: _muted, fontSize: 14),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _subjectTags(teacher),
                  const SizedBox(height: 10),
                  ..._mainFacts(teacher),
                  _profileSection(
                    'Introductory video',
                    video == null
                        ? const IntroVideoPlaceholder()
                        : IntroVideoPlayer(
                            key: ValueKey(video),
                            video: video,
                          ),
                  ),
                  if (teacher.bio.isNotEmpty)
                    _profileText('About me', teacher.bio),
                  _profileText('Classes', teacher.classes),
                  _profileText('Teaches in', teacher.language),
                  _profileText(
                    'Teaching preferences',
                    teacher.teachingStyle.join(', '),
                  ),
                  _profileText('Qualification', teacher.qualification),
                  if (teacher.achievements.isNotEmpty)
                    _profileText('Achievements', teacher.achievements),
                  _profileSection(
                    'Ratings and feedback',
                    _teacherFeedback(teacher),
                  ),
                  const SizedBox(height: 20),
                  _notice(
                    title: 'Private details are hidden',
                    body:
                        'You see only basic teaching details. The mobile number is shown after the ₹99 demo fee is paid. ID proof, certificates, and email are never shown.',
                    icon: Icons.lock_outline,
                  ),
                  const SizedBox(height: 18),
                  if (_paidDemoTeachers.contains(teacher)) ...[
                    _notice(
                      title: 'Demo fee paid',
                      body: 'This payment was simulated. No money was taken.',
                      icon: Icons.check_circle_outline,
                    ),
                    const SizedBox(height: 10),
                    ..._contactSection(teacher),
                    const SizedBox(height: 10),
                    _messageButton('Message teacher', teacher),
                    ..._classroomButton(teacher),
                  ] else ...[
                    _notice(
                      title: teacher.usesClassroom
                          ? 'Chat and online classroom are locked'
                          : 'Chat is locked',
                      body: teacher.usesClassroom
                          ? 'Pay the ₹99 demo fee for this teacher to open the chat and the online classroom, and to get the mobile number.'
                          : 'Pay the ₹99 demo fee for this teacher to open the chat and get the mobile number.',
                      icon: Icons.speaker_notes_off_outlined,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Stays at the bottom of the screen, so nobody has to look for it.
  Widget _buildBookingBar() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: _primaryButton(
            'Book a demo lesson · ₹99',
            icon: Icons.arrow_forward,
            onPressed: () {
              setState(() => _step = _FlowStep.demoPayment);
              unawaited(_saveChosenTeacher(_selectedTeacher!));
            },
          ),
        ),
      ),
    );
  }

  /// Booking still works when this fails, and paying saves the choice again.
  Future<void> _saveChosenTeacher(_TeacherProfile teacher) async {
    final id = teacher.id;
    if (id == null) return;
    try {
      await widget.profileStore?.chooseTeacher(id, _demoModeFor(teacher));
    } on Exception catch (error) {
      debugPrint('Saving the chosen teacher failed: ${error.runtimeType}');
    }
  }

  /// Asks the database for the number. The database decides whether
  /// the demo fee is really paid, because an app on a phone can be changed.
  Future<void> _askForContact(_TeacherProfile teacher) async {
    final store = widget.profileStore;
    final id = teacher.id;
    if (store == null || id == null || !_checkingContacts.add(teacher)) return;
    setState(() => _failedContactChecks.remove(teacher));
    try {
      final contact = await store.requestDemo(id, _demoModeFor(teacher));
      if (!mounted) return;
      if (contact == null) {
        _teacherContacts.remove(teacher);
      } else {
        _teacherContacts[teacher] = contact;
      }
    } on Exception catch (error) {
      debugPrint('Asking for contact details failed: ${error.runtimeType}');
      _failedContactChecks.add(teacher);
    } finally {
      _checkingContacts.remove(teacher);
      if (mounted) setState(() {});
    }
  }

  /// Only for teachers whose demo fee is paid.
  List<Widget> _contactSection(_TeacherProfile teacher) {
    const icon = Icons.phone_outlined;
    if (teacher.isSample) {
      return [
        _notice(
          title: 'Mobile number: +91 00000 00000',
          body: 'This is a sample teacher, so the number is not real.',
          icon: icon,
        ),
      ];
    }
    final contact = _teacherContacts[teacher];
    if (contact != null) {
      return [
        SelectionArea(
          child: _notice(
            title: 'Mobile number: ${contact.phone}',
            body: 'Use it only to arrange lessons, and do not share it.',
            icon: icon,
          ),
        ),
      ];
    }
    final isChecking = _checkingContacts.contains(teacher);
    return [
      _notice(
        title: 'Mobile number is still locked',
        body: _failedContactChecks.contains(teacher)
            ? 'It could not be checked. Check your internet connection and try again.'
            : 'You will see it here once Find My Tutor confirms your ₹99 payment.',
        icon: icon,
      ),
      _textButton(
        isChecking ? 'Checking…' : 'Check again',
        () => _askForContact(teacher),
      ),
    ];
  }

  Widget _messageButton(String label, _TeacherProfile teacher) {
    return OutlinedButton.icon(
      onPressed: () => _openChat(teacher),
      style: _uploadButtonStyle().copyWith(
        alignment: Alignment.center,
      ),
      icon: const Icon(Icons.forum_outlined, size: 18),
      label: Text(label),
    );
  }

  /// Only for teachers who chose online classes or online demos.
  List<Widget> _classroomButton(_TeacherProfile teacher) {
    return [
      if (teacher.usesClassroom) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _openClassroom(teacher),
          style: _uploadButtonStyle().copyWith(
            alignment: Alignment.center,
          ),
          icon: const Icon(Icons.video_camera_front_outlined, size: 18),
          label: const Text('Open online classroom'),
        ),
      ],
    ];
  }

  void _openClassroom(_TeacherProfile teacher) {
    if (!_paidDemoTeachers.contains(teacher)) return;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ClassroomPage(
          otherName: teacher.name,
          otherPhoto: _buildProfilePhoto(teacher, radius: 26),
          whiteboard: _whiteboards.putIfAbsent(teacher, Whiteboard.new),
          camerasProvider: widget.camerasProvider,
          onOpenChat: () => _openChat(teacher),
        ),
      ),
    );
  }

  /// Lets a new teacher see the classroom that their students will use.
  void _tryClassroom() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ClassroomPage(
          otherName: 'Your student',
          otherPhoto: const CircleAvatar(
            radius: 26,
            backgroundColor: Colors.white,
            child: Icon(Icons.person_outline, color: _green),
          ),
          whiteboard: Whiteboard(),
          camerasProvider: widget.camerasProvider,
        ),
      ),
    );
  }

  void _openChat(_TeacherProfile teacher) {
    if (!_paidDemoTeachers.contains(teacher)) return;
    final conversation = _chats.putIfAbsent(
      teacher,
      () => ChatConversation(
        teacherName: teacher.name,
        studentName: _nameController.text.trim(),
        teacherPhoto: _buildProfilePhoto(teacher, radius: 20),
      ),
    );
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChatPage(conversation: conversation),
      ),
    );
  }

  void _openMessages() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ChatListPage(conversations: _chats.values.toList()),
      ),
    );
  }

  Widget _profileSection(String title, Widget child) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _muted,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 7),
          child,
        ],
      ),
    );
  }

  Widget _profileText(String title, String text) => _profileSection(
        title,
        Text(
          text,
          style: const TextStyle(color: _ink, fontSize: 15, height: 1.5),
        ),
      );

  String _demoLabel(_TeacherProfile teacher) => [
        for (final mode in teacher.demoModes)
          mode == _onlineDemo ? 'Online' : 'Offline (in person)',
      ].join(' or ').replaceFirst('or Offline', 'or offline');

  /// What the student chose, or the teacher's first way.
  String _demoModeFor(_TeacherProfile teacher) =>
      _chosenDemoModes[teacher] ?? teacher.demoModes.first;

  Widget _buildDemoModeChoice(_TeacherProfile teacher) {
    final isOnline = _demoModeFor(teacher) == _onlineDemo;
    final isFar = _distanceToStudent(teacher) > _farAwayKm;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _fieldLabel('How do you want the demo?'),
        _choices(
          options: teacher.demoModes,
          selected: _demoModeFor(teacher),
          onSelected: (mode) =>
              setState(() => _chosenDemoModes[teacher] = mode),
        ),
        const SizedBox(height: 6),
        Text(
          isOnline
              ? 'You meet in the online classroom in this app.'
              : 'You meet in person. After paying, agree the time and place in the chat.${isFar ? ' This teacher is far away: ${_distanceLabel(teacher)}.' : ''}',
          style: const TextStyle(color: _muted, fontSize: 14, height: 1.5),
        ),
      ],
    );
  }

  /// The demo fee counts towards the first monthly fee.
  String _firstMonthNote(_TeacherProfile teacher) {
    const start =
        'If you continue after the demo, this ₹99 counts towards your first monthly fee.';
    if (teacher.currency != 'INR' || teacher.monthlyFee <= _demoFee) {
      return start;
    }
    String amount(int value) =>
        _formatMonthlyFee(value, teacher.currency).split(' / ').first;
    return '$start At the end of the month you pay ${amount(teacher.monthlyFee - _demoFee)} instead of ${amount(teacher.monthlyFee)}.';
  }

  Widget _buildDemoPayment() {
    final teacher = _selectedTeacher!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Book a demo lesson',
          'Paying opens the chat and shows this teacher’s mobile number.',
        ),
        _teacherCardSummary(teacher),
        const SizedBox(height: 16),
        _buildDemoModeChoice(teacher),
        const SizedBox(height: 16),
        _notice(
          title: 'Demo fee: ₹99',
          body:
              'You pay this to Find My Tutor. ${_firstMonthNote(teacher)} This is a preview: no real money is taken.',
          icon: Icons.payments_outlined,
        ),
        const SizedBox(height: 8),
        const Text(
          'Includes a free 2-day demo. The ₹99 fee is refundable after the demo classes.',
          style: TextStyle(color: _muted, fontSize: 14, height: 1.5),
        ),
        const SizedBox(height: 16),
        _primaryButton(
          'Simulate payment · ₹99',
          icon: Icons.lock_outline,
          onPressed: () {
            setState(() {
              _paidDemoTeachers.add(teacher);
              _step = _FlowStep.paymentComplete;
            });
            unawaited(_askForContact(teacher));
          },
        ),
        const SizedBox(height: 8),
        _textButton(
          'Back to profile',
          () => setState(() => _step = _FlowStep.teacherDetails),
        ),
      ],
    );
  }

  Widget _teacherCardSummary(_TeacherProfile teacher) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildProfilePhoto(teacher, radius: 26),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  teacher.name,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            teacher.subjects,
            style: const TextStyle(
              color: _green,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Expected monthly fee: ${_formatMonthlyFee(teacher.monthlyFee, teacher.currency)}',
            style: const TextStyle(
              color: _green,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _distanceLabel(teacher),
            style: const TextStyle(color: _green, fontSize: 13),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentComplete() {
    final teacher = _selectedTeacher!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _heading(
          'Demo request ready',
          'Your prototype request with ${teacher.name} is ready.',
        ),
        _notice(
          title: 'Payment simulated · ₹99',
          body:
              'This is a prototype only. No real payment was processed and no lesson was booked.',
          icon: Icons.check_circle_outline,
        ),
        const SizedBox(height: 18),
        _teacherCardSummary(teacher),
        const SizedBox(height: 18),
        _demoModeFor(teacher) == _onlineDemo
            ? _notice(
                title: 'Online demo',
                body:
                    'Agree a time in the chat, then meet in the online classroom.',
                icon: Icons.video_camera_front_outlined,
              )
            : _notice(
                title: 'Offline demo',
                body:
                    'Agree the time and place in the chat. For the first meeting, choose a public place or have a family member with you. If you are under 18, a parent or guardian must come too.',
                icon: Icons.place_outlined,
              ),
        const SizedBox(height: 10),
        ..._contactSection(teacher),
        const SizedBox(height: 10),
        _messageButton('Message teacher to agree a time', teacher),
        ..._classroomButton(teacher),
        const SizedBox(height: 10),
        _primaryButton(
          'Back to teacher list',
          icon: Icons.arrow_back,
          onPressed: () => setState(() {
            _selectedTeacher = null;
            _step = _FlowStep.dashboard;
          }),
        ),
      ],
    );
  }

  Widget _buildTeacherProfileStep() {
    return Form(
      key: _teacherFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            'Your teaching',
            'Fill in one part at a time. Tap a part to open or close it.',
          ),
          _buildTeachingProgress(),
          const SizedBox(height: 14),
          _buildTeachingSection(_TeachingSection.subjects, [
            _SubjectPicker(controller: _subjectPreferencesController),
            const SizedBox(height: 14),
            TextFormField(
              controller: _subjectPreferencesController,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Your subjects',
                hintText: 'Tap subjects above, or type your own.',
              ),
              validator: (value) => _publicTextProblem(
                value,
                'Choose or type at least one subject.',
              ),
            ),
          ]),
          _buildTeachingSection(_TeachingSection.languages, [
            _buildLanguagePicker(),
          ]),
          _whenTeachingChanges(
            (_) => _needsClasses
                ? _buildTeachingSection(_TeachingSection.classes, [
                    _buildClassSelector(),
                  ])
                : const SizedBox.shrink(),
          ),
          _buildTeachingSection(_TeachingSection.places, [
            _buildTeachingPreferenceSelector(),
          ]),
          _buildTeachingSection(_TeachingSection.fee, [
            TextFormField(
              controller: _monthlyFeeController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: 'Monthly fee for one student',
                hintText: _country.currency == 'INR' ? 'e.g. 8000' : null,
                prefixText: _currencyPrefix,
              ),
              validator: _monthlyFeeProblem,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _experienceController,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(2),
              ],
              decoration: const InputDecoration(
                labelText: 'Years of teaching experience',
                hintText: '0 if you are new to teaching',
              ),
              validator: _experienceProblem,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _qualificationController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Qualification or training',
                hintText: 'e.g. B.Ed., music diploma, coaching course',
              ),
              validator: (value) => _publicTextProblem(
                  value, 'Enter your qualification or training.'),
            ),
          ]),
          _buildTeachingSection(_TeachingSection.area, [
            _buildAreaPicker(),
            if (_teacherPosition case final location?)
              _buildSavedLocation(location),
          ]),
          const SizedBox(height: 9),
          _backAndContinue(
            onBack: () => setState(() => _step = _FlowStep.account),
            onContinue: _continueTeacherProfile,
            continueLabel: 'Next',
          ),
        ],
      ),
    );
  }

  String get _currencyPrefix =>
      _country.currency == 'INR' ? '₹ ' : '${_country.currency} ';

  String? _monthlyFeeProblem(String? value) {
    final monthlyFee = int.tryParse(value?.trim() ?? '');
    if (monthlyFee == null || monthlyFee <= 0) {
      return 'Enter a monthly fee greater than zero.';
    }
    if (monthlyFee > 100000000) {
      return 'This fee is too high. Check the number.';
    }
    return null;
  }

  String? _experienceProblem(String? value) {
    final years = int.tryParse(value?.trim() ?? '');
    if (years == null) return 'Enter your years of experience.';
    return years > 70 ? 'Enter 70 years or fewer.' : null;
  }

  bool _isSectionDone(_TeachingSection section) {
    bool isValid(TextEditingController controller) =>
        _publicTextProblem(controller.text, '') == null;
    return switch (section) {
      _TeachingSection.subjects => isValid(_subjectPreferencesController),
      _TeachingSection.languages => isValid(_teachingLanguageController),
      _TeachingSection.classes => _teacherClasses.isNotEmpty,
      _TeachingSection.places =>
        _teachingPlaceOptions.any(_teacherPreferences.contains) &&
            _demoOptions.any(_teacherPreferences.contains),
      _TeachingSection.fee =>
        _monthlyFeeProblem(_monthlyFeeController.text) == null &&
            _experienceProblem(_experienceController.text) == null &&
            isValid(_qualificationController),
      _TeachingSection.area => isValid(_areaController),
    };
  }

  bool get _needsClasses => teachesSchool(_subjectPreferencesController.text);

  /// Classes that were chosen before the school subject was removed again do
  /// not count.
  String get _classesText {
    final classes = _needsClasses
        ? _teacherClasses
        : classesFor(_subjectPreferencesController.text);
    return _teachingClassOptions.where(classes.contains).join(', ');
  }

  Iterable<_TeachingSection> get _visibleSections =>
      _TeachingSection.values.where(
        (section) => section != _TeachingSection.classes || _needsClasses,
      );

  Iterable<_TeachingSection> get _unfinishedSections =>
      _visibleSections.where((section) => !_isSectionDone(section));

  /// What is already filled in, shown while the section is closed.
  String _sectionSummary(_TeachingSection section) {
    return switch (section) {
      _TeachingSection.subjects =>
        splitSubjects(_subjectPreferencesController.text).join(', '),
      _TeachingSection.languages => _teachingLanguageController.text,
      _TeachingSection.classes =>
        _teachingClassOptions.where(_teacherClasses.contains).join(', '),
      _TeachingSection.places => [
          ..._teachingPlaceOptions,
          ..._demoOptions,
        ].where(_teacherPreferences.contains).join(', '),
      _TeachingSection.fee => [
          if (_monthlyFeeController.text.isNotEmpty)
            '$_currencyPrefix${_monthlyFeeController.text} a month',
          if (_experienceController.text.isNotEmpty)
            _experienceController.text == '1'
                ? '1 year'
                : '${_experienceController.text} years',
        ].join(' · '),
      _TeachingSection.area => _areaController.text.trim(),
    };
  }

  /// Rebuilds [builder] as people type, which does not rebuild the whole page.
  Widget _whenTeachingChanges(WidgetBuilder builder) => ListenableBuilder(
        listenable: Listenable.merge([
          _subjectPreferencesController,
          _teachingLanguageController,
          _monthlyFeeController,
          _experienceController,
          _qualificationController,
          _areaController,
        ]),
        builder: (context, _) => builder(context),
      );

  Widget _buildTeachingProgress() {
    return _whenTeachingChanges((context) {
      final total = _visibleSections.length;
      final done = total - _unfinishedSections.length;
      return Row(
        children: [
          Icon(
            done == total ? Icons.check_circle : Icons.checklist,
            color: _green,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              done == total
                  ? 'All parts are done. Tap Next.'
                  : '$done of $total parts done',
              style: const TextStyle(
                color: _green,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      );
    });
  }

  /// A card that opens and closes. Closed fields stay in the form, so that
  /// they are still checked and keep their text.
  Widget _buildTeachingSection(
    _TeachingSection section,
    List<Widget> children,
  ) {
    final isOpen = _openSections.contains(section);
    return Padding(
      key: _sectionKeys[section],
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _whenTeachingChanges((_) => _sectionHeader(section, isOpen)),
            Visibility(
              visible: isOpen,
              maintainState: true,
              child: ExcludeFocus(
                excluding: !isOpen,
                child: Padding(
                  key: ValueKey('section-${section.name}-content'),
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...children,
                      const SizedBox(height: 14),
                      FilledButton.tonal(
                        key: ValueKey('section-${section.name}-continue'),
                        onPressed: () => _leaveSection(section),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: const Color(0xFFE6EFE8),
                          foregroundColor: _green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Continue',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(_TeachingSection section, bool isOpen) {
    final isDone = _isSectionDone(section);
    final needsAttention = _teachingAttempted && !isDone;
    final summary = _sectionSummary(section);
    return Semantics(
      button: true,
      expanded: isOpen,
      child: InkWell(
        key: ValueKey('section-${section.name}'),
        onTap: () {
          FocusScope.of(context).unfocus();
          setState(() {
            if (!_openSections.remove(section)) _openSections.add(section);
          });
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDone ? _green : const Color(0xFFF3F7F2),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isDone ? Icons.check : section.icon,
                  color: isDone ? Colors.white : _green,
                  size: 20,
                  semanticLabel: isDone ? 'Done' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      section.title,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOpen
                          ? section.hint
                          : needsAttention
                              ? 'Needs your attention'
                              : summary.isEmpty
                                  ? 'Not added yet'
                                  : summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: needsAttention && !isOpen ? _errorColor : _muted,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: isOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: const Icon(Icons.expand_more, color: _muted),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Closes [section] and opens the next one that still needs something.
  void _leaveSection(_TeachingSection section) {
    FocusScope.of(context).unfocus();
    final others = _unfinishedSections.where((other) => other != section);
    final next =
        others.where((other) => other.index > section.index).firstOrNull ??
            others.firstOrNull;
    setState(() {
      _openSections.remove(section);
      if (next != null) _openSections.add(next);
    });
    // Wait until the closed section no longer takes space.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _sectionKeys[next ?? section]!.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.05,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  /// Chips under small headings. People can choose as many as they like.
  /// Long lists can be [collapsible], so that only the open groups take space.
  List<Widget> _chipGroups({
    required Iterable<(String, List<String>)> groups,
    required Set<String> chosen,
    required VoidCallback onChanged,
    bool collapsible = false,
  }) {
    return [
      for (final (title, options) in groups) ...[
        if (collapsible)
          _GroupHeader(
            title: title,
            chosenCount: options.where(chosen.contains).length,
            isOpen: _openGroups.contains(title),
            onTap: () => setState(() {
              if (!_openGroups.remove(title)) _openGroups.add(title);
            }),
          )
        else ...[
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
        ],
        if (!collapsible || _openGroups.contains(title))
          Wrap(
            spacing: 6,
            children: options.map((option) {
              final selected = chosen.contains(option);
              return FilterChip(
                label: Text(option),
                selected: selected,
                selectedColor: _green,
                checkmarkColor: Colors.white,
                labelStyle: TextStyle(
                  color: selected ? Colors.white : _ink,
                  fontSize: 14,
                ),
                onSelected: (value) => setState(() {
                  if (value) {
                    chosen.add(option);
                  } else {
                    chosen.remove(option);
                  }
                  onChanged();
                }),
              );
            }).toList(),
          ),
      ],
    ];
  }

  Widget _buildTeachingPreferenceSelector() {
    return Column(
      key: _preferencesSectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._chipGroups(
          groups: _teachingPreferenceGroups.take(_requiredPreferenceGroups),
          chosen: _teacherPreferences,
          onChanged: () => _teachingPreferencesError = null,
        ),
        if (_teachingPreferencesError != null) ...[
          const SizedBox(height: 4),
          _inlineError(_teachingPreferencesError!),
        ],
      ],
    );
  }

  Widget _buildClassSelector() {
    return Column(
      key: _classesSectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ..._chipGroups(
          groups: _teachingClassGroups,
          collapsible: true,
          chosen: _teacherClasses,
          onChanged: () => _classesError = null,
        ),
        if (_classesError != null) ...[
          const SizedBox(height: 4),
          _inlineError(_classesError!),
        ],
      ],
    );
  }

  Widget _buildVideoPicker() {
    return Column(
      key: _videoSectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: _isCheckingVideo ? null : _pickIntroVideo,
          style: OutlinedButton.styleFrom(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.all(14),
            side: const BorderSide(color: Color(0xFFC9D6CB)),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            backgroundColor: const Color(0xFFFAFCF9),
          ),
          child: Row(
            children: [
              Icon(
                _introVideo == null
                    ? Icons.video_call_outlined
                    : Icons.check_circle_outline,
                color: _green,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isCheckingVideo
                          ? 'Checking your video...'
                          : _introVideo?.name ?? 'Choose an introductory video',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: _green,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _introVideo == null
                          ? 'Up to 1 minute · MP4, MOV or WebM'
                          : '${(_introVideo!.size / (1024 * 1024)).toStringAsFixed(1)} MB · selected for preview',
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              const Icon(Icons.upload_file_outlined, color: _green, size: 18),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: _isCheckingVideo ? null : _recordIntroVideo,
          icon: const Icon(Icons.videocam_outlined, size: 18),
          label: const Text('Record a video with camera'),
          style: _uploadButtonStyle(),
        ),
      ],
    );
  }

  Future<void> _pickIntroVideo() async {
    setState(() => _videoError = null);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
        allowMultiple: false,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final file = result.files.single;
      if (file.size > 100 * 1024 * 1024) {
        setState(() {
          _introVideo = null;
          _videoError = 'Choose a video smaller than 100 MB.';
        });
        return;
      }
      final video = IntroVideo.fromPicked(file);
      setState(() {
        _introVideo = null;
        _isCheckingVideo = true;
      });
      final problem = await video.findLengthProblem();
      if (!mounted) return;
      setState(() {
        _isCheckingVideo = false;
        _videoError = problem;
        if (problem == null) _introVideo = video;
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _videoError = error.message == null
            ? 'The video picker could not be opened (${error.code}).'
            : 'The video picker could not be opened: ${error.message}';
      });
    }
  }

  Future<void> _recordIntroVideo() async {
    setState(() => _videoError = null);
    final recordedFile = await Navigator.of(context).push<IntroVideo>(
      MaterialPageRoute(
        builder: (_) => _CameraRecordingPage(
          camerasProvider: widget.camerasProvider,
          openSettings: () => widget.settingsOpener(LocationHelp.appPermission),
          onChooseFile: _pickIntroVideo,
        ),
      ),
    );
    if (!mounted || recordedFile == null) return;
    if (recordedFile.size > 100 * 1024 * 1024) {
      setState(() {
        _introVideo = null;
        _videoError = 'Choose or record a video smaller than 100 MB.';
      });
      return;
    }
    setState(() => _introVideo = recordedFile);
  }

  Future<void> _continueTeacherProfile() async {
    final invalidFields = _teacherFormKey.currentState!.validateGranularly();
    final preferenceProblems = [
      if (!_teachingPlaceOptions.any(_teacherPreferences.contains))
        'Choose at least one place where you teach.',
      if (!_demoOptions.any(_teacherPreferences.contains))
        'Choose how you give demo lessons: online, offline, or both.',
    ];
    final needsPreference = preferenceProblems.isNotEmpty;
    final needsClass = _needsClasses && _teacherClasses.isEmpty;
    setState(() {
      if (needsPreference) {
        _teachingPreferencesError = preferenceProblems.join('\n');
      }
      if (needsClass) _classesError = 'Select at least one class.';
      _teachingAttempted = true;
      // Only the first part to fix opens. The others are marked.
      _openSections
        ..clear()
        ..addAll(_unfinishedSections.take(1));
    });
    if (invalidFields.isNotEmpty || needsPreference || needsClass) {
      final section = _sectionKeys[_openSections.firstOrNull]?.currentContext;
      bool isInSection(BuildContext? problem) {
        var isInside = false;
        problem?.visitAncestorElements((ancestor) {
          isInside = ancestor == section;
          return !isInside;
        });
        return isInside;
      }

      _goToFirstProblem(
        [
          for (final field in invalidFields) field.context,
          if (needsPreference) _preferencesSectionKey.currentContext,
          if (needsClass) _classesSectionKey.currentContext,
        ].where(isInSection).toList(),
      );
      return;
    }
    if (_teacherPosition == null) await _askForLocation(forTeacher: true);
    if (!mounted || _teacherPosition == null) return;
    setState(() => _step = _FlowStep.verification);
  }

  List<Widget> _buildTeacherFiles() {
    return [
      _fieldLabel('Your photo'),
      OutlinedButton.icon(
        key: _photoButtonKey,
        onPressed: _pickPassportPhoto,
        icon: Icon(
          _passportPhoto == null
              ? Icons.add_a_photo_outlined
              : Icons.check_circle_outline,
          size: 18,
        ),
        label: Text(_passportPhoto?.name ?? 'Choose one photo'),
        style: _uploadButtonStyle(),
      ),
      if (_photoError case final String error) ...[
        const SizedBox(height: 6),
        _inlineError(error),
      ],
      const SizedBox(height: 18),
      _fieldLabel('Your introductory video'),
      _buildVideoPicker(),
      const SizedBox(height: 6),
      const Text(
        'A short hello of up to 1 minute. Do not say or show your phone number or email.',
        style: TextStyle(color: _muted, fontSize: 13, height: 1.5),
      ),
      if (_videoError case final String error) ...[
        const SizedBox(height: 6),
        _inlineError(error),
      ],
      const SizedBox(height: 18),
      _fieldLabel('Your certificate or training proof (PDF)'),
      OutlinedButton.icon(
        key: _documentsButtonKey,
        onPressed: _pickTeacherDocuments,
        icon: const Icon(Icons.upload_file_outlined, size: 18),
        label: const Text('Choose PDF documents'),
        style: _uploadButtonStyle(),
      ),
      for (final (index, file) in _teacherDocuments.indexed)
        _selectedFileRow(
          file.name,
          Icons.picture_as_pdf_outlined,
          () => setState(() => _teacherDocuments.removeAt(index)),
        ),
      if (_documentsError case final String error) ...[
        const SizedBox(height: 6),
        _inlineError(error),
      ],
    ];
  }

  ButtonStyle _uploadButtonStyle() {
    return OutlinedButton.styleFrom(
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.all(14),
      foregroundColor: _green,
      side: const BorderSide(color: Color(0xFFC9D6CB)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      backgroundColor: const Color(0xFFFAFCF9),
      textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
    );
  }

  Widget _selectedFileRow(
    String fileName,
    IconData icon,
    VoidCallback onRemove,
  ) {
    return Padding(
      padding: const EdgeInsets.only(top: 5),
      child: Row(
        children: [
          Icon(icon, color: _green, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: _ink, fontSize: 13),
            ),
          ),
          IconButton(
            onPressed: onRemove,
            tooltip: 'Remove $fileName',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 16),
          ),
        ],
      ),
    );
  }

  Widget _inlineError(String message) {
    return Text(
      message,
      style: const TextStyle(color: _errorColor, fontSize: 14),
    );
  }

  Future<void> _pickTeacherDocuments() async {
    setState(() => _documentsError = null);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
        allowMultiple: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;

      final invalidFile = result.files.any(
        (file) => file.extension?.toLowerCase() != 'pdf',
      );
      if (invalidFile) {
        setState(() => _documentsError = 'Only PDF documents are accepted.');
        return;
      }
      setState(() {
        for (final file in result.files) {
          final alreadyAdded = _teacherDocuments.any(
            (existing) =>
                existing.name == file.name && existing.size == file.size,
          );
          if (!alreadyAdded) _teacherDocuments.add(file);
        }
      });
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _documentsError = error.message == null
            ? 'The document picker could not be opened (${error.code}).'
            : 'The document picker could not be opened: ${error.message}';
      });
    }
  }

  Future<void> _pickPassportPhoto() async {
    setState(() => _photoError = null);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: true,
      );
      if (!mounted || result == null || result.files.isEmpty) return;
      setState(() => _passportPhoto = result.files.single);
    } on PlatformException catch (error) {
      if (!mounted) return;
      setState(() {
        _photoError = error.message == null
            ? 'The photo picker could not be opened (${error.code}).'
            : 'The photo picker could not be opened: ${error.message}';
      });
    }
  }

  /// Opens the dashboard for a student, or shows a new teacher to students.
  bool get _savesOnline => widget.profileStore != null;

  /// Runs [save], and offers another try for as long as it fails. Returns
  /// whether it worked.
  Future<bool> _saveOnline(Future<void> Function() save) async {
    while (true) {
      setState(() => _isSaving = true);
      try {
        await save();
        return mounted;
      } on Exception catch (error) {
        // Only the kind of error, as the message can repeat personal details.
        debugPrint('Saving a profile failed: ${error.runtimeType}');
      } finally {
        if (mounted) setState(() => _isSaving = false);
      }
      if (!mounted) return false;
      final tryAgain = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Your details were not saved'),
          content: const Text(
            'Check your internet connection and try again. What you filled in is still here.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Try again'),
            ),
          ],
        ),
      );
      if (tryAgain != true || !mounted) return false;
    }
  }

  /// Adds the approved teachers from the database to the list.
  Future<void> _loadTeachers() async {
    final store = widget.profileStore;
    if (store == null) return;
    setState(() => _couldNotLoadTeachers = false);
    try {
      final records = await store.loadTeachers();
      final paid = await store.loadPaidDemos();
      if (!mounted) return;
      // Teachers already in the list stay, as open chats belong to them.
      final known = {for (final teacher in _teacherProfiles) teacher.id};
      setState(() {
        _teacherProfiles.addAll([
          for (final record in records)
            if (!known.contains(record.id)) _TeacherProfile.fromRecord(record),
        ]);
      });
      // Demos that were paid before the app was closed stay open.
      for (final teacher in _teacherProfiles) {
        if (!paid.contains(teacher.id)) continue;
        _paidDemoTeachers.add(teacher);
        unawaited(_askForContact(teacher));
      }
    } on Exception catch (error) {
      debugPrint('Loading teachers failed: ${error.runtimeType}');
      if (mounted) setState(() => _couldNotLoadTeachers = true);
    }
  }

  Future<void> _finishRegistration() async {
    if (_isSaving) return;
    final store = widget.profileStore;
    if (_role == _UserRole.student) {
      if (store != null) {
        final position = _studentPosition!;
        final isSaved = await _saveOnline(
          () => store.saveStudent(
            name: _nameController.text.trim(),
            contact: PrivateContact(
              phone: _fullPhone,
              country: _country.isoCode,
            ),
            latitude: position.latitude,
            longitude: position.longitude,
          ),
        );
        if (!isSaved) return;
      }
      setState(() => _step = _FlowStep.dashboard);
      unawaited(_loadTeachers());
      return;
    }
    final record = TeacherRecord(
      area: _areaController.text.trim(),
      name: _nameController.text.trim(),
      subjects: _subjectPreferencesController.text.trim(),
      classes: _classesText,
      languages: _teachingLanguageController.text.trim(),
      teachingPreferences: _teachingPreferenceOptions
          .where(_teacherPreferences.contains)
          .toList(),
      monthlyFee: int.parse(_monthlyFeeController.text.trim()),
      experienceYears: int.parse(_experienceController.text.trim()),
      currency: _country.currency,
      bio: _teacherBioController.text.trim(),
      qualification: _qualificationController.text.trim(),
      achievements: _achievementsController.text.trim(),
      latitude: _teacherPosition!.latitude,
      longitude: _teacherPosition!.longitude,
    );
    String? id;
    if (store != null) {
      final isSaved = await _saveOnline(() async {
        id = await store.saveTeacher(
          record,
          PrivateContact(
            phone: _fullPhone,
            country: _country.isoCode,
          ),
        );
      });
      if (!isSaved) return;
    }
    final newProfile = _TeacherProfile(
      id: id,
      area: record.area,
      name: record.name,
      subjects: record.subjects,
      classes: record.classes,
      language: record.languages,
      teachingPreferences: record.teachingPreferences,
      monthlyFee: record.monthlyFee,
      experienceYears: record.experienceYears,
      currency: record.currency,
      bio: record.bio,
      qualification: record.qualification,
      achievements: record.achievements,
      latitude: record.latitude,
      longitude: record.longitude,
      introVideo: _introVideo,
      profilePhotoBytes: _passportPhoto?.bytes,
      isSample: false,
    );
    setState(() {
      _teacherProfiles.removeWhere(
        (profile) =>
            !profile.isSample &&
            (id == null ? profile.name == newProfile.name : profile.id == id),
      );
      _teacherProfiles.insert(0, newProfile);
      // Without a database, these are known only in this session.
      if (store == null) {
        _teacherContacts[newProfile] = TeacherContact(phone: _fullPhone);
      }
      _loggedInTeacher = null;
      _step = _FlowStep.complete;
    });
  }

  /// Only teachers see this. Students go straight to the teachers.
  Widget _buildCompleteStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE8F0E7),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(Icons.check, color: _green, size: 23),
          ),
        ),
        const SizedBox(height: 17),
        _heading(
          _loggedInTeacher == null
              ? 'You are registered, $_firstName.'
              : 'Welcome back, $_firstName.',
          _loggedInTeacher?.isApproved == true
              ? 'Students can see your profile.'
              : _savesOnline
                  ? 'Your profile is saved. Students can see it once it is approved. Your photo, video, documents, and ID are not uploaded yet.'
                  : 'Students can find you in this preview. Nothing has been uploaded.',
        ),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _line),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              _summaryRow(
                'Subjects',
                _subjectPreferencesController.text.trim(),
              ),
              _summaryRow(
                'Monthly fee',
                _formatMonthlyFee(
                  int.parse(_monthlyFeeController.text.trim()),
                  _country.currency,
                ),
              ),
              _summaryRow('Area', _areaController.text.trim()),
              _summaryRow('Mobile number (after demo fee)', _fullPhone),
              _summaryRow('Registration fee', '₹99 · payment simulated'),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _primaryButton(
          'Preview student dashboard',
          icon: Icons.people_outline,
          onPressed: () => setState(() {
            _studentPosition = _teacherPosition;
            _step = _FlowStep.dashboard;
            unawaited(_loadTeachers());
          }),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => setState(() => _step = _FlowStep.moreDetails),
          style: _uploadButtonStyle(),
          icon: const Icon(Icons.edit_note, size: 18),
          label: const Text('Add more to your profile (optional)'),
        ),
        if (_teacherPreferences.contains('Online classes') ||
            _teacherPreferences.contains(_onlineDemo)) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _tryClassroom,
            style: _uploadButtonStyle(),
            icon: const Icon(Icons.video_camera_front_outlined, size: 18),
            label: const Text('Try the online classroom'),
          ),
        ],
      ],
    );
  }

  /// Extra details that teachers can add once they are registered.
  Widget _buildMoreDetailsStep() {
    String? optionalProblem(String? value) =>
        value == null || value.trim().isEmpty
            ? null
            : _publicTextProblem(value, '');
    return Form(
      key: _moreDetailsFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _heading(
            'Add more to your profile',
            'All of this is optional. It helps students choose you.',
          ),
          TextFormField(
            controller: _teacherBioController,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'A little about you',
              hintText: 'Your teaching style, and what learners can expect',
              alignLabelWithHint: true,
            ),
            validator: optionalProblem,
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _achievementsController,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Achievements',
              hintText: 'Awards, certificates, or notable results',
              alignLabelWithHint: true,
            ),
            validator: optionalProblem,
          ),
          const SizedBox(height: 6),
          ..._chipGroups(
            groups: _teachingPreferenceGroups.skip(_requiredPreferenceGroups),
            chosen: _teacherPreferences,
            onChanged: () {},
          ),
          const SizedBox(height: 19),
          _backAndContinue(
            onBack: () => setState(() => _step = _FlowStep.complete),
            onContinue: () {
              final invalidFields =
                  _moreDetailsFormKey.currentState!.validateGranularly();
              if (invalidFields.isNotEmpty) {
                _goToFirstProblem(
                  [for (final field in invalidFields) field.context],
                );
                return;
              }
              _finishRegistration();
            },
            continueLabel: _isSaving ? 'Saving…' : 'Save',
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: _muted, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: _ink,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _startAgain() {
    setState(() {
      _step = _FlowStep.role;
      _wantsLogin = false;
      _loggedInTeacher = null;
      _restoredStep = null;
      _role = null;
      _selectedTeacher = null;
      _chats.clear();
      _paidDemoTeachers.clear();
      _teacherContacts.clear();
      _failedContactChecks.clear();
      _whiteboards.clear();
      _chosenDemoModes.clear();
      _introVideo = null;
      _passportPhoto = null;
      _idType = null;
      _idFile = null;
      _acceptedIdCheck = false;
      _idTypeError = null;
      _idFileError = null;
      _idConsentError = null;
      _teacherDocuments.clear();
      _teacherClasses.clear();
      _teacherPreferences.clear();
      _openGroups
        ..clear()
        ..add(_teachingClassGroups.first.$1);
      _openSections
        ..clear()
        ..add(_TeachingSection.subjects);
      _teachingAttempted = false;
      _showFilters = false;
      _videoError = null;
      _classesError = null;
      _teachingPreferencesError = null;
      _documentsError = null;
      _photoError = null;
      _locationError = null;
      _locationHelp = null;
      _studentPosition = null;
      _teacherPosition = null;
      _searchRadiusKm = _defaultNearbyRadiusKm;
      _teacherOrder = _TeacherOrder.nearest;
      _categoryFilter = '';
      _subjectFilter = '';
      _maximumMonthlyFee = 0;
      _languageFilter = '';
      _classFilter = '';
      _isFetchingLocation = false;
      _acceptedTerms = false;
      _termsAttempted = false;
      _firstName = '';
      _nameController.clear();
      _teacherBioController.clear();
      _qualificationController.clear();
      _achievementsController.clear();
      _experienceController.clear();
      _phoneController.clear();
      _areaController.clear();
      _areaCity = null;
      _verifiedPhone = null;
      _verificationError = null;
      _isSendingCode = false;
      _monthlyFeeController.clear();
      _subjectPreferencesController.clear();
      _teachingLanguageController.clear();
    });
  }

  Widget _heading(String title, [String? subtitle]) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 21),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: _ink,
              fontFamily: 'Georgia',
              fontSize: 28,
              fontWeight: FontWeight.w500,
              letterSpacing: -0.5,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 7),
            Text(
              subtitle,
              style: const TextStyle(color: _muted, fontSize: 14, height: 1.55),
            ),
          ],
        ],
      ),
    );
  }

  Widget _primaryButton(
    String label, {
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: _green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(7)),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(child: Text(label, textAlign: TextAlign.center)),
            const SizedBox(width: 8),
            Icon(icon, size: 15),
          ],
        ),
      ),
    );
  }

  Widget _backAndContinue({
    required VoidCallback onBack,
    required VoidCallback onContinue,
    required String continueLabel,
  }) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: onBack,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: _green,
              side: const BorderSide(color: Color(0xFFDFE7DF)),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7)),
            ),
            child: const Text('Back', style: TextStyle(fontSize: 15)),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: FilledButton(
              onPressed: onContinue,
              style: FilledButton.styleFrom(
                backgroundColor: _green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                ),
                textStyle:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: Text(
                      continueLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 5),
                  const Icon(Icons.arrow_forward, size: 15),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _textButton(String label, VoidCallback onPressed) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(foregroundColor: _green),
      child: Text(label, style: const TextStyle(fontSize: 14)),
    );
  }

  Widget _notice({
    required String title,
    required String body,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFBF8F1),
        border: Border.all(color: const Color(0xFFEFE6D6)),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: const Color(0xFF9A8056), size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF625642),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    color: Color(0xFF786E5B),
                    fontSize: 13,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Text(
        _savesOnline
            ? 'Preview version: text-message codes and payments are not connected yet.'
            : 'Preview version: accounts, profiles, and payments are not connected yet.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 12, height: 1.5),
      ),
    );
  }
}

/// A list that people narrow by typing. Closes with the option they tap.
class _SearchDialog<T> extends StatefulWidget {
  const _SearchDialog({
    required this.title,
    required this.searchLabel,
    required this.options,
    required this.nameOf,
    this.codeOf,
    this.fromText,
    this.noMatchText = 'No match found.',
  });

  final String title;
  final String searchLabel;
  final List<T> options;
  final String Function(T option) nameOf;

  /// A number that can also be searched, such as a calling code.
  final String Function(T option)? codeOf;

  /// Lets people add what they typed when it is not in the list.
  final T Function(String text)? fromText;
  final String noMatchText;

  @override
  State<_SearchDialog<T>> createState() => _SearchDialogState<T>();
}

class _SearchDialogState<T> extends State<_SearchDialog<T>> {
  String _query = '';

  List<T> get _matches {
    final query = _query.trim().toLowerCase().replaceFirst('+', '');
    if (query.isEmpty) return widget.options;
    final startingWith = <T>[];
    final others = <T>[];
    for (final option in widget.options) {
      final name = widget.nameOf(option).toLowerCase();
      if (name.startsWith(query)) {
        startingWith.add(option);
      } else if (name.contains(query) ||
          (widget.codeOf?.call(option).startsWith(query) ?? false)) {
        others.add(option);
      }
    }
    return [...startingWith, ...others];
  }

  @override
  Widget build(BuildContext context) {
    final matches = _matches;
    final typed = _query.trim();
    final fromText = widget.fromText;
    final canAddTyped = fromText != null &&
        typed.isNotEmpty &&
        !matches.any(
          (option) =>
              widget.nameOf(option).toLowerCase() == typed.toLowerCase(),
        );
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        height: 420,
        child: Column(
          children: [
            TextField(
              key: const ValueKey('search-list'),
              autofocus: true,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: widget.searchLabel,
                prefixIcon: const Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
              onSubmitted: (_) {
                if (matches.length == 1) {
                  Navigator.of(context).pop(matches.single);
                } else if (matches.isEmpty && canAddTyped) {
                  Navigator.of(context).pop(fromText(typed));
                }
              },
            ),
            const SizedBox(height: 8),
            Expanded(
              child: matches.isEmpty && !canAddTyped
                  ? Center(
                      child: Text(
                        widget.noMatchText,
                        textAlign: TextAlign.center,
                      ),
                    )
                  : ListView.builder(
                      itemCount: matches.length + (canAddTyped ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (index == matches.length) {
                          return ListTile(
                            leading: const Icon(Icons.add),
                            title: Text('Add "$typed"'),
                            subtitle: const Text('Not in the list'),
                            onTap: () =>
                                Navigator.of(context).pop(fromText!(typed)),
                          );
                        }
                        final option = matches[index];
                        return ListTile(
                          title: Text(widget.nameOf(option)),
                          trailing: widget.codeOf == null
                              ? null
                              : Text('+${widget.codeOf!(option)}'),
                          onTap: () => Navigator.of(context).pop(option),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _CameraRecordingPage extends StatefulWidget {
  const _CameraRecordingPage({
    required this.camerasProvider,
    required this.openSettings,
    required this.onChooseFile,
  });

  final Future<List<CameraDescription>> Function() camerasProvider;
  final Future<bool> Function() openSettings;
  final VoidCallback onChooseFile;

  @override
  State<_CameraRecordingPage> createState() => _CameraRecordingPageState();
}

class _CameraRecordingPageState extends State<_CameraRecordingPage> {
  CameraController? _controller;
  String? _error;
  Timer? _recordingTimer;
  int _recordedSeconds = 0;
  bool _isPermissionBlocked = false;
  bool _isRecording = false;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  void _retryCamera() {
    setState(() {
      _error = null;
      _isPermissionBlocked = false;
    });
    _initializeCamera();
  }

  Future<void> _openCameraSettings() async {
    var opened = false;
    try {
      opened = await widget.openSettings();
    } on PlatformException {
      // Handled below, the same as settings that could not be opened.
    }
    if (opened || !mounted) return;
    setState(
      () => _error =
          'Could not open settings. Open your device settings yourself and allow the camera and microphone.',
    );
  }

  Future<void> _initializeCamera() async {
    CameraController? pendingController;
    try {
      final cameras = await widget.camerasProvider();
      if (cameras.isEmpty) {
        if (mounted) {
          setState(() => _error = 'No camera was found on this device.');
        }
        return;
      }

      final frontCameras = cameras
          .where((camera) => camera.lensDirection == CameraLensDirection.front)
          .toList();
      final controller = CameraController(
        frontCameras.isEmpty ? cameras.first : frontCameras.first,
        ResolutionPreset.medium,
        enableAudio: true,
      );
      pendingController = controller;
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on CameraException catch (error) {
      if (pendingController != null) unawaited(pendingController.dispose());
      if (!mounted) return;
      setState(() {
        _isPermissionBlocked = error.code.startsWith('CameraAccess') ||
            error.code.startsWith('AudioAccess') ||
            error.code == 'CameraPermissionsError';
        _error = _isPermissionBlocked
            ? 'Camera or microphone access is blocked.'
            : error.description == null
                ? 'Camera unavailable (${error.code}). Check camera and microphone permissions.'
                : 'Camera unavailable: ${error.description}';
      });
    }
  }

  Future<void> _startRecording() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized || _isBusy) {
      return;
    }
    setState(() => _isBusy = true);
    try {
      await controller.startVideoRecording();
      if (mounted) {
        setState(() {
          _isRecording = true;
          _isBusy = false;
          _error = null;
          _recordedSeconds = 0;
        });
        _recordingTimer = Timer.periodic(
          const Duration(seconds: 1),
          (_) {
            setState(() => _recordedSeconds++);
            if (_recordedSeconds >= IntroVideo.maxLength.inSeconds) {
              _stopRecording();
            }
          },
        );
      }
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _isBusy = false;
        _error =
            'Could not start recording: ${error.description ?? error.code}';
      });
    }
  }

  Future<void> _stopRecording() async {
    final controller = _controller;
    if (controller == null || !_isRecording || _isBusy) return;
    _recordingTimer?.cancel();
    setState(() => _isBusy = true);
    try {
      final recordedFile = await controller.stopVideoRecording();
      final size = await recordedFile.length();
      if (!mounted) return;
      if (size > 100 * 1024 * 1024) {
        setState(() {
          _isRecording = false;
          _isBusy = false;
          _error =
              'This recording is over 100 MB. Please record a shorter video.';
        });
        return;
      }
      Navigator.of(context).pop(
        IntroVideo(
          name: 'Recorded introduction',
          size: size,
          location: recordedFile.path,
        ),
      );
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _isRecording = false;
        _isBusy = false;
        _error =
            'Could not finish recording: ${error.description ?? error.code}';
      });
    }
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    final controller = _controller;
    if (controller != null) unawaited(controller.dispose());
    super.dispose();
  }

  Widget _buildCameraError() {
    final steps = [
      if (kIsWeb) ...[
        'Select the icon beside the web address at the top of your browser.',
        'Set Camera and Microphone to Allow for this site.',
      ] else
        'Open settings and allow the camera and microphone for Find My Tutor.',
      'Come back here and tap “Try again”.',
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Text(
            _error!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted),
          ),
          if (_isPermissionBlocked) ...[
            const SizedBox(height: 14),
            const Text(
              'How to allow the camera',
              style: TextStyle(color: _ink, fontWeight: FontWeight.w600),
            ),
            for (final (index, step) in steps.indexed) ...[
              const SizedBox(height: 5),
              Text(
                '${index + 1}. $step',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _ink, fontSize: 14, height: 1.5),
              ),
            ],
            if (!kIsWeb) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _openCameraSettings,
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: const Text('Open settings'),
              ),
            ],
          ],
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: _retryCamera,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Try again'),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () {
              Navigator.of(context).pop();
              widget.onChooseFile();
            },
            icon: const Icon(Icons.upload_file_outlined, size: 18),
            label: const Text('Choose a video file instead'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Scaffold(
      appBar: AppBar(title: const Text('Record introductory video')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: _error != null && controller == null
                    ? _buildCameraError()
                    : controller == null
                        ? const CircularProgressIndicator()
                        : AspectRatio(
                            aspectRatio: controller.value.aspectRatio,
                            child: CameraPreview(controller),
                          ),
              ),
            ),
            if (_error != null && controller != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: _errorColor, fontSize: 14),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Text(
                    _isRecording
                        ? 'Recording ${_recordedSeconds ~/ 60}:${(_recordedSeconds % 60).toString().padLeft(2, '0')} of 1:00 · tap Stop when you are done.'
                        : 'Your front camera will be used. Recording stops by itself after 1 minute.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: _muted, fontSize: 14),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isBusy
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: controller == null || _isBusy
                              ? null
                              : _isRecording
                                  ? _stopRecording
                                  : _startRecording,
                          icon: Icon(
                            _isRecording
                                ? Icons.stop
                                : Icons.fiber_manual_record,
                            size: 18,
                          ),
                          label: Text(
                            _isBusy
                                ? 'Please wait'
                                : _isRecording
                                    ? 'Stop'
                                    : 'Record',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The name in strong capitals, on two lines of the same letter size and
/// the same length.
class _AppName extends StatelessWidget {
  const _AppName();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: _card,
      fontFamily: 'RobotoBlack',
      fontSize: 20,
      height: 1.05,
    );
    return Semantics(
      label: 'Find My Tutor',
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('FIND MY', style: style),
              // Spreads the shorter word out to the length of the line above.
              Row(
                key: const ValueKey('app-name-tutor'),
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final letter in 'TUTOR'.split(''))
                    Text(
                      letter,
                      style: style.copyWith(color: const Color(0xFFFFD98F)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Draws the same design as `branding/logo.svg` and the app icons.
class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100, size.height / 100);
    final green = Paint()..color = _green;
    final cream = Paint()..color = _card;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(0, 0, 100, 100),
        const Radius.circular(24),
      ),
      Paint()..color = _orange,
    );
    // The location sign.
    canvas.drawPath(
      Path()
        ..moveTo(50, 93)
        ..cubicTo(50, 93, 16, 62, 16, 41)
        ..arcToPoint(
          const Offset(84, 41),
          radius: const Radius.circular(34),
        )
        ..cubicTo(84, 62, 50, 93, 50, 93)
        ..close(),
      cream,
    );
    // A person reading an open book.
    canvas.drawCircle(const Offset(50, 27), 10, green);
    canvas.drawPath(
      Path()
        ..moveTo(50, 47)
        ..cubicTo(43, 41, 34, 40, 27, 42)
        ..lineTo(27, 62)
        ..cubicTo(34, 60, 43, 61, 50, 67)
        ..cubicTo(57, 61, 66, 60, 73, 62)
        ..lineTo(73, 42)
        ..cubicTo(66, 40, 57, 41, 50, 47)
        ..close(),
      green,
    );
    canvas.drawRect(const Rect.fromLTRB(48.5, 44, 51.5, 69), cream);
  }

  @override
  bool shouldRepaint(_LogoPainter oldDelegate) => false;
}

class _WelcomePanel extends StatelessWidget {
  const _WelcomePanel({this.compact = false, this.showSubjects = false});

  final bool compact;

  /// Whether the subjects and the steps are shown under the welcome.
  final bool showSubjects;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF3A6F5A), Color(0xFF1F4537)],
              ),
            ),
            child: Stack(
              children: [
                const Positioned(
                  top: -70,
                  right: -60,
                  child: _HeroCircle(size: 210, color: Color(0x1FFFFFFF)),
                ),
                const Positioned(
                  bottom: -80,
                  right: 60,
                  child: _HeroCircle(size: 170, color: Color(0x26E58C5B)),
                ),
                Padding(
                  padding: EdgeInsets.all(compact ? 20 : 40),
                  child: _buildMessage(),
                ),
              ],
            ),
          ),
        ),
        if (!compact && showSubjects) ...[
          const SizedBox(height: 28),
          const _ExploreSubjects(),
          const SizedBox(height: 28),
          const _HowItWorks(),
        ],
      ],
    );
  }

  Widget _buildMessage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Welcome to Find My Tutor',
          style: TextStyle(
            color: Color(0xFFFFD9A8),
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Learn anything, at any age.',
          style: TextStyle(
            color: Colors.white,
            fontFamily: 'Georgia',
            fontSize: compact ? 30 : 54,
            fontWeight: FontWeight.w600,
            height: 1.1,
            letterSpacing: -0.8,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Find a teacher near you or online, or teach what you know.',
          style: TextStyle(
            color: const Color(0xFFE6F0EA),
            fontSize: compact ? 15 : 18,
            height: 1.45,
          ),
        ),
      ],
    );
  }
}

/// Every type of subject as a picture.
class _ExploreSubjects extends StatelessWidget {
  const _ExploreSubjects();

  static const _titleStyle = TextStyle(
    color: _ink,
    fontSize: 19,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('What do you want to learn?', style: _titleStyle),
        const SizedBox(height: 3),
        const Text(
          'School subjects, skills, arts, and sports.',
          style: TextStyle(color: _muted, fontSize: 14),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const gap = 10.0;
            final columns = (constraints.maxWidth / 110).floor().clamp(2, 5);
            final width =
                (constraints.maxWidth - gap * (columns - 1)) / columns;
            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                for (final category in teacherCategories)
                  SizedBox(
                    // Rounded down so that the last tile always fits.
                    width: width.floorToDouble(),
                    // Taller when the phone is set to larger text.
                    height: 70 + MediaQuery.textScalerOf(context).scale(34),
                    child: _buildTile(category),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildTile(TeacherCategory category) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: category.color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(category.icon, color: _ink, size: 30),
            const SizedBox(height: 7),
            Flexible(
              child: Text(
                category.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : _ink;
    return ChoiceChip(
      avatar: Icon(icon, color: color, size: 17),
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: _green,
      labelStyle: TextStyle(color: color, fontSize: 14),
      onSelected: (_) => onSelected(),
    );
  }
}

/// A row that opens and closes a list of choices below it.
class _GroupHeader extends StatelessWidget {
  const _GroupHeader({
    required this.title,
    required this.chosenCount,
    required this.isOpen,
    required this.onTap,
    this.icon,
  });

  final String title;
  final int chosenCount;
  final bool isOpen;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: Semantics(
        button: true,
        expanded: isOpen,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: _line)),
            ),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, color: _green, size: 20),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (chosenCount > 0)
                        Text(
                          '$chosenCount chosen',
                          style: const TextStyle(
                            color: _green,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  isOpen ? Icons.expand_less : Icons.expand_more,
                  color: _muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets people tap subjects, one category at a time, instead of typing them.
/// The text in [controller] stays the only record of what is chosen.
class _SubjectPicker extends StatefulWidget {
  const _SubjectPicker({required this.controller});

  final TextEditingController controller;

  @override
  State<_SubjectPicker> createState() => _SubjectPickerState();
}

class _SubjectPickerState extends State<_SubjectPicker> {
  final Set<TeacherCategory> _open = {};

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final chosen = splitSubjects(widget.controller.text.toLowerCase());
        bool isChosen(String subject) => chosen.contains(subject.toLowerCase());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final category in teacherCategories) ...[
              _GroupHeader(
                title: category.name,
                icon: category.icon,
                chosenCount: category.subjects.where(isChosen).length,
                isOpen: _open.contains(category),
                onTap: () => setState(() {
                  if (!_open.remove(category)) _open.add(category);
                }),
              ),
              if (_open.contains(category))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Wrap(
                    spacing: 6,
                    children: [
                      for (final subject in category.subjects)
                        FilterChip(
                          label: Text(subject),
                          selected: isChosen(subject),
                          selectedColor: _green,
                          checkmarkColor: Colors.white,
                          labelStyle: TextStyle(
                            color: isChosen(subject) ? Colors.white : _ink,
                            fontSize: 14,
                          ),
                          onSelected: (_) {
                            FocusScope.of(context).unfocus();
                            widget.controller.text =
                                toggleSubject(widget.controller.text, subject);
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ],
        );
      },
    );
  }
}

class _HeroCircle extends StatelessWidget {
  const _HeroCircle({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _HowItWorks extends StatelessWidget {
  const _HowItWorks();

  static const _steps = [
    (
      Icons.how_to_reg_outlined,
      'Join',
      'Students fill in one short page. Teachers have 4 steps.',
    ),
    (
      Icons.near_me_outlined,
      'Meet each other',
      'Students search nearby or far away. Teachers show a profile and a video.',
    ),
    (
      Icons.video_camera_front_outlined,
      'Try a demo lesson',
      'Book it for ₹99, online or in person. Then decide.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'How it works',
          style: TextStyle(
            color: _ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        for (final (icon, title, description) in _steps) ...[
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE6F0E8),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: _green, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Asks for the code sent to [phone]. Closes with `true` once it is correct.
class _CodeDialog extends StatefulWidget {
  const _CodeDialog({
    required this.verifier,
    required this.phone,
    required this.demoCode,
  });

  final PhoneVerifier verifier;
  final String phone;
  final String? demoCode;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  late String? _demoCode = widget.demoCode;
  String? _error;
  bool _isBusy = false;

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _showError(String message) {
    if (!mounted) return;
    setState(() {
      _error = message;
      _isBusy = false;
    });
    _controller.selection =
        TextSelection(baseOffset: 0, extentOffset: _controller.text.length);
    _focusNode.requestFocus();
  }

  Future<void> _check() async {
    if (_isBusy) return;
    if (_controller.text.length != 6) {
      _showError('Enter the 6-digit code.');
      return;
    }
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      final result =
          await widget.verifier.checkCode(widget.phone, _controller.text);
      if (!mounted) return;
      switch (result) {
        case CodeCheck.correct:
          Navigator.of(context).pop(true);
        case CodeCheck.wrong:
          _showError('That code is not right. Check it and try again.');
        case CodeCheck.expired:
          _showError('This code can no longer be used. Send a new code.');
      }
    } on Exception {
      _showError('The code could not be checked. Please try again.');
    }
  }

  Future<void> _sendAgain() async {
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      final demoCode = await widget.verifier.sendCode(widget.phone);
      if (!mounted) return;
      setState(() {
        _demoCode = demoCode;
        _isBusy = false;
      });
      _controller.clear();
      _focusNode.requestFocus();
    } on Exception {
      _showError('The code could not be sent. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      scrollable: true,
      title: const Text('Enter your code'),
      content: SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_demoCode != null) ...[
              Text(
                'Demo code: $_demoCode',
                style: const TextStyle(
                  color: _ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                'Preview only. No text message was sent to ${widget.phone}, so enter this code below.',
                style: const TextStyle(color: _muted, fontSize: 14),
              ),
            ] else
              Text(
                'We sent a 6-digit code to ${widget.phone}.',
                style: const TextStyle(color: _muted, fontSize: 14),
              ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('verification-code'),
              controller: _controller,
              focusNode: _focusNode,
              autofocus: true,
              keyboardType: TextInputType.number,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              decoration: InputDecoration(
                labelText: '6-digit code',
                errorText: _error,
              ),
              onSubmitted: (_) => _check(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Change number'),
        ),
        TextButton(
          onPressed: _isBusy ? null : _sendAgain,
          child: const Text('Send a new code'),
        ),
        FilledButton(
          onPressed: _isBusy ? null : _check,
          style: FilledButton.styleFrom(backgroundColor: _green),
          child: const Text('Verify code'),
        ),
      ],
    );
  }
}
