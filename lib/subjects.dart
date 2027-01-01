import 'package:material_ui/material_ui.dart';

/// A type of teacher, with common subjects people can pick from.
class TeacherCategory {
  const TeacherCategory(this.name, this.icon, this.color, this.subjects);

  final String name;
  final IconData icon;
  final Color color;
  final List<String> subjects;
}

const teacherCategories = [
  TeacherCategory(
    'School subjects',
    Icons.menu_book_outlined,
    Color(0xFFFFD9A8),
    [
      'Mathematics',
      'Science',
      'Physics',
      'Chemistry',
      'Biology',
      'English',
      'Creative Writing',
      'Social Studies',
      'History',
      'Geography',
      'Economics',
      'Accountancy',
      'Business Studies',
      'Computer Science',
      'All primary subjects',
    ],
  ),
  TeacherCategory(
    'Languages',
    Icons.translate,
    Color(0xFFF9C6B0),
    [
      'English',
      'Spoken English',
      'Hindi',
      'Sanskrit',
      'Urdu',
      'Punjabi',
      'Bengali',
      'Tamil',
      'French',
      'German',
      'Spanish',
      'Arabic',
      'Japanese',
      'Mandarin Chinese',
    ],
  ),
  TeacherCategory(
    'Music',
    Icons.music_note_outlined,
    Color(0xFFD5D3F5),
    [
      'Singing',
      'Guitar',
      'Piano',
      'Keyboard',
      'Violin',
      'Drums',
      'Tabla',
      'Flute',
      'Harmonium',
      'Sitar',
      'Music Theory',
    ],
  ),
  TeacherCategory(
    'Art & design',
    Icons.palette_outlined,
    Color(0xFFF6CBDD),
    [
      'Drawing',
      'Painting',
      'Sketching',
      'Craft',
      'Calligraphy',
      'Pottery',
      'Graphic Design',
      'Fashion Design',
    ],
  ),
  TeacherCategory(
    'Dance & drama',
    Icons.theater_comedy_outlined,
    Color(0xFFFFE08F),
    [
      'Bharatanatyam',
      'Kathak',
      'Bollywood Dance',
      'Hip Hop',
      'Contemporary Dance',
      'Ballet',
      'Acting',
    ],
  ),
  TeacherCategory(
    'Coding',
    Icons.code,
    Color(0xFFBCDDF0),
    [
      'Coding for Kids',
      'Python',
      'Java',
      'C and C++',
      'Web Development',
      'App Development',
      'Data Science',
      'Robotics',
    ],
  ),
  TeacherCategory(
    'Physical education',
    Icons.sports_soccer_outlined,
    Color(0xFFBFE3D0),
    [
      'Physical Education',
      'Fitness',
      'Yoga',
      'Cricket',
      'Football',
      'Badminton',
      'Basketball',
      'Tennis',
      'Swimming',
      'Martial Arts',
    ],
  ),
  TeacherCategory(
    'Education & exams',
    Icons.school_outlined,
    Color(0xFFDDE5B6),
    [
      'Engineering Entrance',
      'Medical Entrance',
      'Government Exams',
      'Banking Exams',
      'IELTS and TOEFL',
      'Teacher Training',
      'Special Education',
      'Early Childhood Education',
      'Career Guidance',
    ],
  ),
  TeacherCategory(
    'More skills',
    Icons.lightbulb_outline,
    Color(0xFFE5D5C5),
    [
      'Public Speaking',
      'Chess',
      'Abacus',
      'Handwriting',
      'Cooking',
      'Photography',
      'Basic Computer Skills',
      'Tailoring',
    ],
  ),
];

/// Splits text such as `Guitar, Piano` into its separate subjects.
List<String> splitSubjects(String text) => text
    .split(',')
    .map((subject) => subject.trim())
    .where((subject) => subject.isNotEmpty)
    .toList();

/// Adds [subject] to comma-separated [text], or removes it if already there.
String toggleSubject(String text, String subject) {
  final subjects = splitSubjects(text);
  final wanted = subject.toLowerCase();
  if (subjects.any((value) => value.toLowerCase() == wanted)) {
    subjects.removeWhere((value) => value.toLowerCase() == wanted);
  } else {
    subjects.add(subject);
  }
  return subjects.join(', ');
}

/// The categories that a teacher's comma-separated [subjects] belong to.
///
/// Subjects a teacher typed that are not listed anywhere count as the last
/// category, "More skills", so that students can still find that teacher.
Set<String> categoriesOf(String subjects) => {
      for (final subject in splitSubjects(subjects)) ..._categoriesOf(subject),
    };

Iterable<String> _categoriesOf(String subject) {
  final wanted = subject.toLowerCase();
  final names = [
    for (final category in teacherCategories)
      if (category.name.toLowerCase() == wanted ||
          category.subjects.any((value) => value.toLowerCase() == wanted))
        category.name,
  ];
  return names.isEmpty ? [teacherCategories.last.name] : names;
}

final _typedSchoolSubject = RegExp(
  r'\b(math|scien|physics|chemis|biolog|account|commerce|econom|histor|'
  r'geograph|civics|social stud|school|primary|cbse|icse|ncert)',
  caseSensitive: false,
);

/// Whether any of a teacher's comma-separated [subjects] is taught at school.
/// Only these teachers need to say which classes they teach.
bool teachesSchool(String subjects) => splitSubjects(subjects).any((subject) {
      final categories = _categoriesOf(subject);
      // A typed subject such as "Maths" is not in any list.
      final isTyped = categories.length == 1 &&
          categories.single == teacherCategories.last.name;
      return categories.contains(teacherCategories.first.name) ||
          (isTyped && _typedSchoolSubject.hasMatch(subject));
    });

/// The classes of a teacher who does not teach school subjects, so that
/// students can still find, for example, all music classes.
Set<String> classesFor(String subjects) => {
      for (final subject in splitSubjects(subjects))
        ...switch (subject.toLowerCase()) {
          'yoga' => const ['Yoga classes'],
          'physical education' => const ['Physical education'],
          'acting' => const ['Drama classes'],
          _ => _categoriesOf(subject).map(
              (category) => switch (category) {
                'Languages' => 'Language classes',
                'Music' => 'Music classes',
                'Art & design' => 'Art and craft classes',
                'Dance & drama' => 'Dance classes',
                'Coding' => 'Coding classes',
                'Physical education' => 'Sports and fitness classes',
                'Education & exams' => 'Exam coaching',
                _ => 'Hobby and skill classes',
              },
            ),
        },
    };
