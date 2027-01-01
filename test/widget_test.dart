import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:camera_platform_interface/camera_platform_interface.dart'
    show
        CameraErrorEvent,
        CameraInitializedEvent,
        CameraPlatform,
        DeviceOrientationChangedEvent,
        MediaSettings,
        VideoCaptureOptions;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tutor/chat.dart';
import 'package:tutor/classroom.dart';
import 'package:tutor/contact_details.dart';
import 'package:tutor/city_areas.dart';
import 'package:tutor/countries.dart';
import 'package:tutor/draft_store.dart';
import 'package:tutor/intro_video.dart';
import 'package:tutor/languages.dart';
import 'package:tutor/main.dart';
import 'package:tutor/profile_store.dart';
import 'package:tutor/subjects.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  testWidgets('welcome offers a simple student registration', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));

    final logo = find.byKey(const ValueKey('app-logo'));
    expect(logo, findsOneWidget);
    expect(tester.getSize(logo), const Size(44, 44));
    expect(find.bySemanticsLabel('Find My Tutor logo'), findsOneWidget);
    expect(find.textContaining('Welcome to'), findsOneWidget);
    // The name stands beside the logo.
    expect(find.text('FIND MY'), findsOneWidget);
    // The big label is under the choice to learn, not the one to teach.
    final label = tester.getTopLeft(find.text('STUDENT REGISTRATION')).dy;
    expect(label,
        greaterThan(tester.getTopLeft(find.text('I’m here to learn')).dy));
    expect(
        label, lessThan(tester.getTopLeft(find.text('I’m here to teach')).dy));
    expect(
      tester.getTopLeft(find.text('TUTOR REGISTRATION')).dy,
      greaterThan(tester.getTopLeft(find.text('I’m here to teach')).dy),
    );
    // FIND MY and TUTOR have the same length and the same letter size.
    final firstLine = tester.getRect(find.text('FIND MY'));
    final tutor = find.byKey(const ValueKey('app-name-tutor'));
    final letters = find.descendant(of: tutor, matching: find.byType(Text));
    expect(
      tester.widgetList<Text>(letters).map((letter) => letter.data).join(),
      'TUTOR',
    );
    expect(tester.getRect(letters.first).left, closeTo(firstLine.left, 0.1));
    expect(tester.getRect(letters.last).right, closeTo(firstLine.right, 0.1));
    expect(tester.getSize(tutor).height, closeTo(firstLine.height, 0.1));
    expect(find.bySemanticsLabel('Find My Tutor'), findsOneWidget);
    expect(find.text('What would you like to do?'), findsOneWidget);
    await tester.ensureVisible(find.text('I’m here to learn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I’m here to learn'));
    await tester.pumpAndSettle();

    expect(find.text('Student registration'), findsOneWidget);
    expect(find.text('Student name'), findsOneWidget);
    // Only a name and a mobile number are asked for.
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('Mobile number'), findsOneWidget);
    expect(find.text('Use current location'), findsNothing);
    expect(find.text('Where are you?'), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.textContaining('Aadhaar'), findsNothing);
    expect(find.textContaining('Registration fee'), findsNothing);
    expect(
      find.text('I agree to the Student Terms and Conditions.'),
      findsOneWidget,
    );
    expect(find.text('Email address'), findsNothing);
    expect(find.text('Create a password'), findsNothing);
  });

  testWidgets('subjects on the front page are not links', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    // The choices come right after the welcome, before any scrolling.
    final learn = find.text('I’m here to learn');
    expect(tester.getBottomLeft(learn).dy, lessThan(812));
    expect(find.text('For every learner'), findsNothing);
    await _tapText(tester, 'Music');
    expect(find.text('Student registration'), findsNothing);
    await _tapFinder(tester, learn);
    expect(find.text('Student registration'), findsOneWidget);
    await tester.enterText(_field('Student name'), 'Alex Morgan');
    await _tapFinder(tester, find.byType(Checkbox).last);
    await _verifyPhone(tester);
    expect(find.text('Teachers for you'), findsOneWidget);
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Music'));
    expect(find.text('Teachers for Music'), findsOneWidget);
    expect(find.text('Kabir Rao'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsNothing);

    // The booking button is in view as soon as a profile opens.
    await _tapFinder(tester, find.text('View profile').first);
    final book = find.text('Book a demo lesson · ₹99');
    expect(tester.getBottomLeft(book).dy, lessThan(812));
    expect(tester.takeException(), isNull);
  });

  testWidgets('onboarding remains readable on a narrow phone screen',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    expect(find.text('Your learning community'), findsNothing);
    expect(find.textContaining('Step '), findsNothing);
    expect(tester.takeException(), isNull);

    final studentOption = find.text('I’m here to learn');
    await tester.ensureVisible(studentOption);
    await tester.tap(studentOption);
    await tester.pumpAndSettle();
    expect(find.text('Student registration'), findsOneWidget);
    expect(find.textContaining('Step '), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('students can browse sample teachers and simulate demo payment',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);

    expect(find.text('Welcome back, Alex'), findsOneWidget);
    await _tapText(tester, 'Filters');
    expect(find.text('Teachers for you'), findsOneWidget);
    expect(find.text('Within 20 km'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsOneWidget);
    expect(find.text('4.9 / 5 · 12 sample reviews'), findsOneWidget);
    expect(
      find.text('₹8,000 / month'),
      findsWidgets,
    );
    expect(
      find.text('Demo lesson: Online or offline (in person)'),
      findsWidgets,
    );
    expect(find.text('Daniel Carter'), findsOneWidget);
    expect(find.text('Priya Shah'), findsNothing);
    expect(find.textContaining('Phone number'), findsNothing);
    expect(
      find.text('Teaches: Classes 6–8, Classes 9–10'),
      findsOneWidget,
    );
    expect(find.text('Less than 1 km away'), findsOneWidget);

    final expandedRadius = find.widgetWithText(ChoiceChip, '50 km');
    await tester.ensureVisible(expandedRadius);
    await tester.tap(expandedRadius);
    await tester.pumpAndSettle();
    expect(find.text('Priya Shah'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('teacher-search')),
      'Priya',
    );
    await tester.pumpAndSettle();
    expect(find.text('Priya Shah'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('teacher-search')),
      '',
    );
    await tester.pumpAndSettle();

    await _tapFinder(tester, find.text('View profile').first);
    expect(
      find.text('Sample teachers have no video to play.'),
      findsOneWidget,
    );
    expect(find.text('Patient lessons that make tricky ideas feel simple.'),
        findsOneWidget);
    expect(find.text('4.9 / 5 · 12 sample reviews'), findsOneWidget);
    expect(find.text('SAMPLE STUDENT FEEDBACK'), findsOneWidget);
    expect(
      find.textContaining(
        'Patient and encouraging; tricky topics finally made sense.',
      ),
      findsOneWidget,
    );
    expect(
      find.text('Example only · not collected from students'),
      findsOneWidget,
    );
    await _tapText(tester, 'Book a demo lesson · ₹99');
    expect(find.text('Demo fee: ₹99'), findsOneWidget);
    // This teacher gives both kinds of demo.
    expect(find.textContaining('You meet in the online'), findsOneWidget);
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Offline demo'));
    expect(find.textContaining('You meet in person.'), findsOneWidget);
    expect(
        find.textContaining('You pay this to Find My Tutor.'), findsOneWidget);
    expect(
      find.textContaining(
        'At the end of the month you pay ₹7,901 instead of ₹8,000.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Includes a free 2-day demo. The ₹99 fee is refundable after the demo classes.',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) => widget is CircleAvatar && widget.backgroundImage != null,
      ),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Simulate payment · ₹99'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate payment · ₹99'));
    await tester.pumpAndSettle();
    expect(find.text('Payment simulated · ₹99'), findsOneWidget);
    expect(find.text('Offline demo'), findsOneWidget);
    expect(find.textContaining('choose a public place'), findsOneWidget);
    expect(find.textContaining('so the number is not real'), findsOneWidget);
  });

  testWidgets('students only see teachers within 20 km', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _farAwayLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);

    expect(find.text('No nearby teachers yet'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsNothing);
    // Filters stay out of the way until they are needed.
    expect(find.byKey(const ValueKey('filter-subject')), findsNothing);
    await _tapText(tester, 'Show teachers far away too');
    expect(find.text('Asha Mehta'), findsOneWidget);
  });

  testWidgets('students in Gwalior see ten sample teachers', (tester) async {
    await tester.pumpWidget(
      TutorApp(
        locationProvider: () async =>
            throw const PermissionDeniedException('denied'),
      ),
    );
    await _registerStudent(tester);
    await _enterCode(tester);
    await _tapText(tester, 'Choose my city instead');
    await tester.enterText(find.byKey(const ValueKey('search-list')), 'gwa');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Gwalior'));
    await tester.pumpAndSettle();
    expect(find.text('Teacher · Sample profile'), findsNWidgets(10));
    for (final (type, teacher) in [
      ('Dance & drama', 'Harpreet Kaur'),
      ('Education & exams', 'Vikram Nair'),
      ('More skills', 'Neha Kapoor'),
    ]) {
      await _tapFinder(tester, find.widgetWithText(ChoiceChip, type));
      expect(find.text(teacher), findsOneWidget);
      expect(find.text('Sana Qureshi'), findsNothing);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('students can find far-away and experienced teachers',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapText(tester, 'Filters');
    double top(String name) => tester.getTopLeft(find.text(name)).dy;

    expect(find.text('Ananya Iyer'), findsNothing);
    expect(top('Asha Mehta'), lessThan(top('Arjun Singh')));

    await _tapFinder(
      tester,
      find.widgetWithText(ChoiceChip, 'Most experienced'),
    );
    expect(find.textContaining('most experienced first'), findsOneWidget);
    expect(top('Arjun Singh'), lessThan(top('Asha Mehta')));
    expect(top('Asha Mehta'), lessThan(top('Sam Thomas')));

    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Far away too'));
    expect(find.text('Any distance'), findsOneWidget);
    expect(top('Ananya Iyer'), lessThan(top('Priya Shah')));
    expect(top('Priya Shah'), lessThan(top('Arjun Singh')));
    expect(find.text('15 years of teaching experience'), findsOneWidget);
    expect(find.textContaining(' km away · teaches online'), findsWidgets);
    // Every made-up teacher says so.
    expect(find.text('Teacher · Sample profile'), findsNWidgets(19));

    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Nearest'));
    expect(top('Asha Mehta'), lessThan(top('Ananya Iyer')));
  });

  testWidgets(
      'students can filter teachers by subject, monthly fee, language, and class',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapText(tester, 'Filters');

    await _selectTeacherFilter(tester, 'filter-subject', 'Biology');
    expect(find.text('Asha Mehta'), findsNothing);
    expect(find.text('Priya Shah'), findsNothing);

    final expandedRadius = find.widgetWithText(ChoiceChip, '50 km');
    await tester.ensureVisible(expandedRadius);
    await tester.tap(expandedRadius);
    await tester.pumpAndSettle();
    expect(find.text('Priya Shah'), findsOneWidget);

    await _selectTeacherFilter(tester, 'filter-subject', 'Any subject');
    await _selectTeacherFilter(
      tester,
      'filter-monthly-fee',
      'Up to ₹7,500 / month',
    );
    expect(find.text('Daniel Carter'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsNothing);

    await _selectTeacherFilter(tester, 'filter-monthly-fee', 'Any budget');
    await _selectTeacherFilter(tester, 'filter-language', 'Gujarati');
    expect(find.text('Priya Shah'), findsOneWidget);
    expect(find.text('Daniel Carter'), findsNothing);

    await _selectTeacherFilter(tester, 'filter-language', 'Any language');
    await _selectTeacherFilter(tester, 'filter-class', 'Physical education');
    expect(find.text('Arjun Singh'), findsOneWidget);
    expect(find.text('Daniel Carter'), findsNothing);
    await _selectTeacherFilter(tester, 'filter-class', 'Music classes');
    expect(find.text('Kabir Rao'), findsOneWidget);
    expect(find.text('Daniel Carter'), findsNothing);
    await _selectTeacherFilter(tester, 'filter-class', 'Classes 1–5');
    expect(find.text('Daniel Carter'), findsOneWidget);
    expect(find.text('Priya Shah'), findsNothing);

    await tester
        .ensureVisible(find.byKey(const ValueKey('clear-teacher-filters')));
    await tester.tap(find.byKey(const ValueKey('clear-teacher-filters')));
    await tester.pumpAndSettle();
    expect(find.text('Asha Mehta'), findsOneWidget);
    expect(find.text('Daniel Carter'), findsOneWidget);
  });

  test('contact details are recognised in profile text', () {
    for (final text in [
      'Call 9876543210',
      'Call +91 98765-43210',
      'Call ९८७६५४३२१०',
      'Write to me@example.com',
      'Instagram @teacher_asha',
      'See www.example.org',
      'Visit mylessons.com',
      'wa.me/12345',
    ]) {
      expect(hasContactDetails(text), isTrue, reason: text);
    }
    for (final text in [
      'B.Com, M.Com, M.Sc. Mathematics · B.Ed.',
      'School teacher 2015-2019 and 2020 – 2024',
      '8 years teaching · 120+ students mentored',
      'Scored 98.5% in 2019, fee 10,000',
      'Classes 6–8, 9–10, 11–12',
    ]) {
      expect(hasContactDetails(text), isFalse, reason: text);
    }
  });

  testWidgets('students see basic details but no documents or contact details',
      (tester) async {
    final videos = _FakeVideoPlayer();
    VideoPlayerPlatform.instance = videos;
    FilePicker.platform = _FakeFilePicker();
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _openAllSections(tester);

    await tester.enterText(_field('Monthly fee for one student'), '5500');
    await tester.enterText(
        _field('Qualification or training'), 'Call 98765 43210');
    await tester.enterText(_field('Years of teaching experience'), '12');
    await tester.pumpAndSettle();
    await _tapText(tester, 'Next');
    expect(find.text('Allow your location?'), findsNothing);
    await _openAllSections(tester);
    expect(find.textContaining('at least one place where'), findsOneWidget);
    expect(find.textContaining('Choose how you give demo'), findsOneWidget);
    await _tapText(tester, 'Online classes');
    await _tapText(tester, 'Next');
    await _openAllSections(tester);
    expect(find.textContaining('at least one place where'), findsNothing);
    expect(find.textContaining('Choose how you give demo'), findsOneWidget);
    await _tapText(tester, 'Offline demo');
    await _tapText(tester, 'Online demo');
    expect(find.textContaining('Choose how you give demo'), findsNothing);

    // Classes are asked only for school subjects.
    await _tapFinder(tester, find.text('School subjects'));
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Mathematics'));
    await _tapFinder(tester, find.text('School subjects'));
    await _openSection(tester, 'classes');

    // Only the first list of classes is open.
    await _tapText(tester, 'Adult learners');
    expect(find.text('Music classes'), findsNothing);
    await _tapText(tester, 'Music, art, sports and more');
    await _tapText(tester, 'Music classes');
    expect(find.text('Skill level'), findsNothing);
    expect(find.text('More age groups'), findsNothing);
    await _tapFinder(tester, find.text('Music'));
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Guitar'));

    await _tapText(tester, 'Next');
    await _openAllSections(tester);
    expect(find.text(contactDetailsError), findsOneWidget);
    await tester.enterText(_field('Qualification or training'), 'B.Com');
    await _enterArea(tester);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Next');
    const missing = 'Choose at least one language you want to teach in.';
    expect(find.text(missing), findsOneWidget);
    final languageBox = find.byKey(const ValueKey('language-picker'));
    final search = find.byKey(const ValueKey('search-list'));
    Future<void> searchLanguage(String text) async {
      await _tapFinder(tester, languageBox);
      expect(_hasCursor(tester, search), isTrue);
      await tester.enterText(search, text);
      await tester.pumpAndSettle();
    }

    await searchLanguage('hin');
    await tester.tap(find.widgetWithText(ListTile, 'Hindi'));
    await tester.pumpAndSettle();
    expect(find.text(missing), findsNothing);
    expect(find.widgetWithText(InputChip, 'Hindi'), findsOneWidget);

    // A chosen language is not offered twice, and a rare one can be added.
    await searchLanguage('hindi');
    expect(find.widgetWithText(ListTile, 'Hindi'), findsNothing);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await searchLanguage('zzz language');
    await tester.tap(find.text('Add "zzz language"'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, 'Zzz language'), findsOneWidget);
    await _tapFinder(tester, find.byTooltip('Remove Zzz language'));
    expect(find.text('Zzz language'), findsNothing);

    // Contact details are refused here too.
    await searchLanguage('call 9876543210');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text(contactDetailsError), findsOneWidget);
    await _tapFinder(tester, find.byTooltip('Remove Call 9876543210'));
    expect(find.text(contactDetailsError), findsNothing);
    await searchLanguage('tamil');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Allow location');
    expect(find.text('Step 3 of 4'), findsOneWidget);
    await _addTeacherFiles(tester);
    expect(find.text('private-98765.mp4'), findsOneWidget);
    await _addIdProof(tester);
    await _tapText(tester, 'Next');
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(find.text('Registration fee: ₹99'), findsOneWidget);
    await _tapText(tester, 'Back to photo, video and ID');
    expect(_field('Mobile number'), findsNothing);
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Simulate payment · ₹99');
    await _tapText(tester, 'Try the online classroom');
    expect(find.text('Your student'), findsOneWidget);
    await _tapText(tester, 'Leave class');

    // The rest of the profile is optional and comes after registration.
    await _tapText(tester, 'Preview student dashboard');
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.text('About me'), findsNothing);
    expect(find.text('Achievements'), findsNothing);
    for (final private in [
      'certificate.pdf',
      'photo.png',
      'private-98765',
      'Passport',
      '9876543210',
    ]) {
      expect(find.textContaining(private), findsNothing, reason: private);
    }
  });

  testWidgets('teachers can add more to their profile after registering',
      (tester) async {
    final videos = _FakeVideoPlayer();
    VideoPlayerPlatform.instance = videos;
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    await _addTeacherFiles(tester);
    await _addIdProof(tester);
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Simulate payment · ₹99');

    await _tapText(tester, 'Add more to your profile (optional)');
    await tester.enterText(
      _field('A little about you'),
      'Fun lessons. Call 98765 43210',
    );
    await tester.enterText(
      _field('Achievements'),
      'Stage performer 2015-2019',
    );
    await _tapText(tester, 'Save');
    expect(find.text(contactDetailsError), findsOneWidget);
    await tester.enterText(
      _field('A little about you'),
      'Fun lessons for everyone.',
    );
    for (final option in [
      'Big classrooms',
      'Weekend classes',
      'Special needs support',
    ]) {
      await _tapText(tester, option);
    }
    await _tapText(tester, 'Save');
    await _tapText(tester, 'Preview student dashboard');

    void expectNoContactDetails() {
      for (final secret in [
        '98765',
        '43210',
        '.pdf',
        'Test Street',
      ]) {
        expect(find.textContaining(secret), findsNothing, reason: secret);
      }
    }

    expect(find.text('Alex Morgan'), findsWidgets);
    expectNoContactDetails();
    await _tapFinder(tester, find.text('View profile').first);
    for (final text in [
      'Alex Morgan',
      'Fun lessons for everyone.',
      'Guitar',
      'Music classes',
      'Hindi',
      'Online classes, Big classrooms, Weekend classes, Special needs support',
      'Demo lesson: Online or offline (in person)',
      'B.Com',
      'Stage performer 2015-2019',
      '12 years of teaching experience',
      '₹5,500 / month',
      'Private details are hidden',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expectNoContactDetails();

    // The video waits for a tap, then plays inside the app.
    expect(videos.sources.last, endsWith('private-98765.mp4'));
    expect(find.text('0:00 / 0:12'), findsOneWidget);
    expect(videos.calls, isNot(contains('play')));
    final playButton = find.byKey(const ValueKey('intro-video-play'));
    await tester.ensureVisible(playButton);
    await tester.tap(playButton);
    await tester.pump();
    expect(videos.calls, contains('play'));
    await tester.tap(playButton);
    await tester.pumpAndSettle();
    expect(videos.calls.last, 'pause');

    await _tapText(tester, 'Book a demo lesson · ₹99');
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    expect(videos.calls, contains('dispose'));
    expectNoContactDetails();
    await _tapText(tester, 'Simulate payment · ₹99');
    // Paying unlocks the mobile number, and nothing else.
    expect(find.text('Mobile number: +91 9876543210'), findsOneWidget);
    expect(find.textContaining('alex@example.com'), findsNothing);
    expect(find.textContaining('.pdf'), findsNothing);
  });

  test('the whiteboard can undo a line and a cleared board', () {
    final board = Whiteboard()..undo();
    board
      ..start(Colors.black, Offset.zero)
      ..extend(const Offset(0.5, 0.5))
      ..start(Colors.red, Offset.zero);
    expect(board.strokes, hasLength(2));
    board.clear();
    expect(board.strokes, isEmpty);
    board.undo();
    expect(board.strokes, hasLength(2));
    board.undo();
    expect(board.strokes.single.points, hasLength(2));
    board.undo();
    expect(board.canUndo, isFalse);
  });

  testWidgets('online classes have a classroom after the demo fee',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var blocked = true;
    await tester.pumpWidget(
      TutorApp(
        locationProvider: _testLocation,
        camerasProvider: () async {
          if (blocked) throw CameraException('CameraAccessDenied', 'denied');
          return [];
        },
      ),
    );
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.text('Open online classroom'), findsNothing);
    expect(find.text('Chat and online classroom are locked'), findsOneWidget);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    await _tapText(tester, 'Simulate payment · ₹99');
    await _tapText(tester, 'Open online classroom');
    expect(find.textContaining('nobody else is connected'), findsOneWidget);
    expect(find.text('Asha Mehta'), findsOneWidget);
    expect(find.text('Your camera is off'), findsOneWidget);

    await _tapText(tester, 'Turn camera on');
    expect(find.textContaining('Camera access is blocked.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    blocked = false;
    await _tapText(tester, 'Turn camera on');
    expect(find.text('No camera was found on this device.'), findsOneWidget);

    const hint = 'Whiteboard: draw or write here';
    final board = find.byKey(const ValueKey('whiteboard'));
    expect(find.text(hint), findsOneWidget);
    await tester.ensureVisible(board);
    await tester.pumpAndSettle();
    await tester.drag(board, const Offset(40, 60));
    await tester.pumpAndSettle();
    expect(find.text(hint), findsNothing);
    await _tapFinder(tester, find.byTooltip('Clear the whiteboard'));
    expect(find.text(hint), findsOneWidget);
    await _tapFinder(tester, find.byTooltip('Undo'));
    expect(find.text(hint), findsNothing);

    await _tapText(tester, 'Chat');
    expect(find.text('Say hello'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tapText(tester, 'Leave class');

    // The drawing is still there when coming back.
    await _tapText(tester, 'Open online classroom');
    expect(find.text(hint), findsNothing);
    await _tapText(tester, 'Leave class');
    await _tapText(tester, 'Back to teacher list');

    // A teacher with nothing online has a chat but no classroom.
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Art & design'));
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.text('Chat is locked'), findsOneWidget);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    expect(find.widgetWithText(ChoiceChip, 'Online demo'), findsNothing);
    await _tapText(tester, 'Simulate payment · ₹99');
    expect(find.text('Message teacher to agree a time'), findsOneWidget);
    expect(find.text('Open online classroom'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('chat stops contact details, even split over two messages', () {
    final chat = ChatConversation(
      teacherName: 'Asha',
      studentName: 'Alex',
      teacherPhoto: const SizedBox(),
    );
    String? problem(String text, {bool isFromTeacher = false}) =>
        chat.problemWith(text, isFromTeacher: isFromTeacher);

    expect(problem('Call 9876543210'), isNotNull);
    expect(problem('me@example.com'), isNotNull);
    expect(problem('Is 5:30 pm on 12 January okay?'), isNull);
    chat.add('98765', isFromTeacher: false);
    expect(problem('43210'), isNotNull);
    expect(problem('43210', isFromTeacher: true), isNull);
    expect(problem('Lesson at 5 pm'), isNull);
  });

  testWidgets('students and teachers can chat in the app', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);

    await _tapText(tester, 'Messages');
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.textContaining('after you pay the ₹99 demo'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // There is no way into the chat until the demo fee is paid.
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.textContaining('locked'), findsOneWidget);
    expect(find.text('Message teacher'), findsNothing);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    expect(find.textContaining('Message teacher'), findsNothing);
    await _tapText(tester, 'Back to profile');
    expect(find.textContaining('locked'), findsOneWidget);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    await _tapText(tester, 'Simulate payment · ₹99');
    await _tapText(tester, 'Message teacher to agree a time');
    expect(find.text('Asha Mehta'), findsOneWidget);
    expect(find.textContaining('nobody receives them'), findsOneWidget);

    final field = find.byKey(const ValueKey('chat-text'));
    final send = find.byKey(const ValueKey('chat-send'));
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.text('Say hello'), findsOneWidget);

    await tester.enterText(field, 'My number is 98765 43210');
    await tester.tap(send);
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be sent'), findsOneWidget);
    expect(find.text('Say hello'), findsOneWidget);

    await tester.enterText(field, 'Is Saturday at 5 okay?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot be sent'), findsNothing);
    final question = find.text('Is Saturday at 5 okay?');
    expect(question, findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    expect(tester.getCenter(question).dx, greaterThan(180));

    // The teacher sees the student's name, and the message on the other side.
    await _tapText(tester, 'Write as teacher');
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(tester.getCenter(question).dx, lessThan(180));
    await _tapText(tester, 'Which day suits you best?');
    expect(tester.takeException(), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tapText(tester, 'Back to teacher list');
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.textContaining('locked'), findsNothing);
    await _tapText(tester, 'Message teacher');
    expect(question, findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await _tapText(tester, 'Back to teachers');

    // Paying for one teacher does not open the chat with another.
    await _tapFinder(tester, find.text('View profile').at(1));
    expect(find.textContaining('locked'), findsOneWidget);
    expect(find.text('Message teacher'), findsNothing);
    await _tapText(tester, 'Back to teachers');
    await _tapText(tester, 'Messages');
    await tester.tap(find.text('Which day suits you best?'));
    await tester.pumpAndSettle();
    expect(question, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a video that cannot be played shows a message', (tester) async {
    VideoPlayerPlatform.instance = _FakeVideoPlayer(canPlay: false);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: IntroVideoPlayer(
            video: IntroVideo(name: 'a.mov', size: 1, location: '/a.mov'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('This video cannot be played on this device.'),
      findsOneWidget,
    );
  });

  test('the language list is long, tidy, and has no repeats', () {
    expect(worldLanguages.length, greaterThan(350));
    expect(
      worldLanguages.map((name) => name.toLowerCase()).toSet(),
      hasLength(worldLanguages.length),
    );
    expect(worldLanguages.where(hasContactDetails), isEmpty);
    // India's 22 scheduled languages, then other widely spoken ones.
    for (final name in [
      'Assamese', 'Bengali', 'Bodo', 'Dogri', 'Gujarati', 'Hindi', 'Kannada',
      'Kashmiri', 'Konkani', 'Maithili', 'Malayalam', 'Manipuri', 'Marathi',
      'Nepali', 'Odia', 'Punjabi', 'Sanskrit', 'Santali', 'Sindhi', 'Tamil',
      'Telugu', 'Urdu', 'English', 'Mandarin', 'Spanish', 'Arabic', 'French',
      'Portuguese', 'Russian', 'German', 'Japanese', 'Korean', 'Swahili',
      'Indian Sign Language', //
    ]) {
      expect(
        worldLanguages.any((language) => language.startsWith(name)),
        isTrue,
        reason: name,
      );
    }
  });

  test('subjects are matched to types of teachers', () {
    expect(categoriesOf('guitar, Python'), {'Music', 'Coding'});
    expect(categoriesOf('English'), {'School subjects', 'Languages'});
    expect(categoriesOf('Kite flying'), {'More skills'});
    expect(categoriesOf(' , '), isEmpty);
    expect(toggleSubject('', 'Guitar'), 'Guitar');
    expect(toggleSubject('Kite flying, ', 'Guitar'), 'Kite flying, Guitar');
    expect(toggleSubject('guitar, Piano', 'Guitar'), 'Piano');
    for (final category in teacherCategories) {
      expect(category.subjects.toSet().length, category.subjects.length);
      expect(category.subjects.where((s) => s.contains(',')), isEmpty);
    }
  });

  testWidgets('students can browse every type of teacher', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    for (final category in teacherCategories) {
      expect(find.text(category.name), findsOneWidget);
    }
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapText(tester, 'Filters');

    for (final (type, teacher) in [
      ('Music', 'Kabir Rao'),
      ('Art & design', 'Meera Joshi'),
      ('Coding', 'Sam Thomas'),
      ('Physical education', 'Arjun Singh'),
      ('Languages', 'Claire Dubois'),
      ('School subjects', 'Asha Mehta'),
    ]) {
      await _tapFinder(tester, find.widgetWithText(ChoiceChip, type));
      expect(find.text(teacher), findsOneWidget);
      expect(
        find.text('Kabir Rao'),
        type == 'Music' ? findsOneWidget : findsNothing,
      );
    }

    // A subject from one type must not stay chosen for another type.
    await _selectTeacherFilter(tester, 'filter-subject', 'Physics');
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Music'));
    expect(find.text('Kabir Rao'), findsOneWidget);

    final search = find.byKey(const ValueKey('teacher-search'));
    await tester.enterText(search, 'no such teacher');
    await tester.pumpAndSettle();
    expect(find.text('No matching teachers found'), findsOneWidget);
    await tester.enterText(search, '');
    await tester.pumpAndSettle();
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'All teachers'));
    expect(find.text('Asha Mehta'), findsOneWidget);
    expect(find.text('Kabir Rao'), findsOneWidget);
  });

  testWidgets('subjects can be tapped or typed', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    final goals = _field('Your subjects');
    String typed() => tester.widget<TextFormField>(goals).controller!.text;

    await tester.enterText(goals, 'Kite flying');
    await tester.pumpAndSettle();
    await _tapFinder(tester, find.text('Music'));
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Guitar'));
    await _tapFinder(tester, find.text('Coding'));
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Python'));
    expect(typed(), 'Kite flying, Guitar, Python');

    expect(find.text('1 chosen'), findsNWidgets(2));
    final guitar = find.widgetWithText(FilterChip, 'Guitar');
    expect(tester.widget<FilterChip>(guitar).selected, isTrue);
    await _tapFinder(tester, guitar);
    expect(typed(), 'Kite flying, Python');
  });

  testWidgets('classes are asked only for school subjects', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    final classes = find.byKey(const ValueKey('section-classes'));
    expect(classes, findsNothing);
    await _tapText(tester, 'Music');
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Guitar'));
    expect(classes, findsNothing);
    expect(find.text('1 of 5 parts done'), findsOneWidget);

    await _tapText(tester, 'School subjects');
    final science = find.widgetWithText(FilterChip, 'Science');
    await _tapFinder(tester, science);
    expect(classes, findsOneWidget);
    expect(find.text('1 of 6 parts done'), findsOneWidget);
    await _tapText(tester, 'Next');
    await _openSection(tester, 'classes');
    expect(find.text('Select at least one class.'), findsOneWidget);

    await _openSection(tester, 'subjects');
    await _tapFinder(tester, science);
    expect(classes, findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('a teacher gets classes that match the subjects', () {
    for (final subject in [
      'Mathematics',
      'maths',
      'Guitar, Class 10 Science'
    ]) {
      expect(teachesSchool(subject), isTrue, reason: subject);
    }
    for (final subject in [
      '',
      'Guitar',
      'Data Science',
      'Yoga',
      'Kite flying'
    ]) {
      expect(teachesSchool(subject), isFalse, reason: subject);
    }
    expect(
        classesFor('Guitar, Piano, Yoga'), {'Music classes', 'Yoga classes'});
    expect(classesFor('Kite flying'), {'Hobby and skill classes'});
    expect(classesFor('Acting, Kathak'), {'Drama classes', 'Dance classes'});
  });

  testWidgets('parts of the teaching page open one after the other',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    Iterable<String> open() => _sectionNames.where(_isSectionOpen);
    expect(open(), ['subjects']);
    expect(find.text('0 of 5 parts done'), findsOneWidget);
    expect(find.text('Not added yet'), findsNWidgets(4));
    expect(find.byType(FilterChip), findsNothing);

    await _tapText(tester, 'Music');
    await _tapFinder(tester, find.widgetWithText(FilterChip, 'Guitar'));
    await _tapText(tester, 'Continue');
    expect(open(), ['languages']);
    expect(find.text('1 of 5 parts done'), findsOneWidget);
    // A closed part still says what was chosen.
    expect(find.text('Guitar'), findsOneWidget);
    final header = find.byKey(const ValueKey('section-languages'));
    expect(tester.getTopLeft(header).dy, inInclusiveRange(72, 400));

    await _tapFinder(tester, header);
    expect(open(), isEmpty);
    await _openSection(tester, 'subjects');
    expect(
      tester.widget<TextFormField>(_field('Your subjects')).controller!.text,
      'Guitar',
    );
  });

  testWidgets('a chosen introductory video can be up to one minute',
      (tester) async {
    final videos = _FakeVideoPlayer(length: const Duration(seconds: 75));
    VideoPlayerPlatform.instance = videos;
    FilePicker.platform = _FakeFilePicker();
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);

    const tooLong = 'This video is longer than 1 minute. Choose a shorter one.';
    await _tapText(tester, 'Choose an introductory video');
    expect(find.text(tooLong), findsOneWidget);
    expect(find.text('private-98765.mp4'), findsNothing);

    // Some files do not say how long they are.
    videos.length = Duration.zero;
    await _tapText(tester, 'Choose an introductory video');
    expect(find.textContaining('could not be checked'), findsOneWidget);
    expect(find.text('private-98765.mp4'), findsNothing);

    videos.length = const Duration(minutes: 1);
    await _tapText(tester, 'Choose an introductory video');
    expect(find.textContaining('could not be checked'), findsNothing);
    expect(find.text('private-98765.mp4'), findsOneWidget);
  });

  testWidgets('recording stops by itself after one minute', (tester) async {
    final camera = _FakeCamera();
    CameraPlatform.instance = camera;
    await tester.pumpWidget(
      TutorApp(
        locationProvider: _testLocation,
        camerasProvider: () async => const [
          CameraDescription(
            name: 'front',
            lensDirection: CameraLensDirection.front,
            sensorOrientation: 0,
          ),
        ],
      ),
    );
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    await _tapText(tester, 'Record a video with camera');
    await tester.tap(find.text('Record'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Recording 0:01 of 1:00'), findsOneWidget);
    for (var second = 2; second < 60; second++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(camera.stops, 0);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(camera.stops, 1);
    expect(find.text('Recorded introduction'), findsOneWidget);
  });

  testWidgets('teachers can choose a video or record one with the camera',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _openAllSections(tester);

    expect(find.text('Classes you can teach'), findsNothing);
    await tester.enterText(_field('Your subjects'), 'Maths');
    await _openSection(tester, 'classes');
    expect(find.text('Classes you can teach'), findsOneWidget);
    expect(find.text('Monthly fee for one student'), findsOneWidget);
    expect(find.text('Home tuition'), findsOneWidget);
    expect(find.text('Online classes'), findsOneWidget);
    expect(find.text('Coaching institute'), findsOneWidget);
    expect(find.text('Own tuition'), findsOneWidget);
    // Less important choices wait until after registration.
    expect(find.text('Big classrooms'), findsNothing);
    expect(find.text('Use current location'), findsNothing);

    final classChip = find.widgetWithText(FilterChip, 'Classes 6–8');
    await tester.ensureVisible(classChip);
    await tester.tap(classChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(classChip).selected, isTrue);

    final preferenceChip = find.widgetWithText(FilterChip, 'Online classes');
    await tester.ensureVisible(preferenceChip);
    await tester.tap(preferenceChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(preferenceChip).selected, isTrue);

    final ownTuitionChip = find.widgetWithText(FilterChip, 'Own tuition');
    await tester.ensureVisible(ownTuitionChip);
    await tester.tap(ownTuitionChip);
    await tester.pumpAndSettle();
    expect(tester.widget<FilterChip>(ownTuitionChip).selected, isTrue);
    await _tapFinder(tester, ownTuitionChip);
    await _tapFinder(tester, preferenceChip);
    await _tapFinder(tester, classChip);

    await _fillTeacherProfile(tester);
    expect(find.text('Choose an introductory video'), findsOneWidget);
    expect(find.text('Record a video with camera'), findsOneWidget);
    await _tapText(tester, 'Next');
    for (final message in [
      'Choose one clear photo of yourself.',
      'Choose or record an introductory video to continue.',
      'Upload at least one PDF document.',
      'Choose the ID you want to use.',
    ]) {
      expect(find.text(message), findsOneWidget, reason: message);
    }
  });

  for (final (failure, title, expectedHelp) in [
    (
      const PermissionDeniedException('denied'),
      'How to allow location',
      LocationHelp.appPermission,
    ),
    (
      const LocationServiceDisabledException(),
      'How to turn on location',
      LocationHelp.locationServices,
    ),
  ]) {
    testWidgets('location help opens settings for ${expectedHelp.name}',
        (tester) async {
      var blocked = true;
      final opened = <LocationHelp>[];
      await tester.pumpWidget(
        TutorApp(
          locationProvider: () async {
            if (blocked) throw failure;
            return _testLocation();
          },
          settingsOpener: (help) async {
            opened.add(help);
            return opened.length == 1;
          },
        ),
      );
      await _registerStudent(tester);
      await _enterCode(tester);
      expect(find.text(title), findsNothing);

      Future<void> tapText(String text) async {
        await tester.ensureVisible(find.text(text));
        await tester.pumpAndSettle();
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      await tapText('Allow location');
      expect(find.text(title), findsOneWidget);

      await tapText('Open settings');
      expect(opened, [expectedHelp]);
      expect(find.textContaining('Could not open settings.'), findsNothing);

      await tapText('Open settings');
      expect(find.textContaining('Could not open settings.'), findsOneWidget);

      blocked = false;
      await tapText('Allow location');
      expect(find.text(title), findsNothing);
      expect(find.text('Teachers for you'), findsOneWidget);
    });
  }

  testWidgets('blocked camera shows help and can be retried', (tester) async {
    var blocked = true;
    final opened = <LocationHelp>[];
    await tester.pumpWidget(
      TutorApp(
        locationProvider: _testLocation,
        camerasProvider: () async {
          if (blocked) throw CameraException('CameraAccessDenied', 'denied');
          return [];
        },
        settingsOpener: (help) async {
          opened.add(help);
          return true;
        },
      ),
    );
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    await tester.ensureVisible(find.text('Record a video with camera'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Record a video with camera'));
    await tester.pumpAndSettle();
    expect(find.text('How to allow the camera'), findsOneWidget);
    expect(find.text('Choose a video file instead'), findsOneWidget);

    await tester.tap(find.text('Open settings'));
    await tester.pumpAndSettle();
    expect(opened, [LocationHelp.appPermission]);

    blocked = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('How to allow the camera'), findsNothing);
    expect(find.text('No camera was found on this device.'), findsOneWidget);
  });

  testWidgets('students can choose a city when location is blocked',
      (tester) async {
    await tester.pumpWidget(
      TutorApp(
        locationProvider: () async =>
            throw const PermissionDeniedException('denied'),
      ),
    );
    await _registerStudent(tester);
    await _enterCode(tester);
    await _tapText(tester, 'Allow location');
    expect(find.text('How to allow location'), findsOneWidget);
    expect(find.text('Teachers for you'), findsNothing);

    // Closing the city list goes back to the window.
    await _tapText(tester, 'Choose my city instead');
    await _tapText(tester, 'Cancel');
    expect(find.text('Allow your location?'), findsOneWidget);

    // The city alone is enough to see teachers.
    await _tapText(tester, 'Choose my city instead');
    await _tapFinder(tester, find.text('Agra').last);
    expect(find.text('Allow your location?'), findsNothing);
    expect(find.text('No nearby teachers yet'), findsOneWidget);
  });

  testWidgets('a closed location window opens again', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _enterCode(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Allow your location?'), findsNothing);
    expect(find.text('Teachers for you'), findsNothing);

    // The number is not checked twice.
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Allow location');
    expect(find.text('Teachers for you'), findsOneWidget);
  });
  testWidgets('teachers add an ID proof, and Aadhaar is not the only choice',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    FilePicker.platform = _FakeFilePicker();
    await _tapText(tester, 'Next');
    expect(find.text('Choose a photo or PDF of your ID.'), findsOneWidget);
    expect(find.text('Tick this box to continue.'), findsOneWidget);

    const mask = 'Hide the first 8 digits';
    expect(find.text(mask), findsNothing);
    for (final type in ['Voter ID', 'Driving licence', 'Passport']) {
      expect(find.widgetWithText(ChoiceChip, type), findsOneWidget);
    }
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Aadhaar card'));
    expect(find.text(mask), findsOneWidget);
    await _tapText(tester, 'Choose ID photo or PDF');
    expect(find.text('certificate.pdf'), findsOneWidget);

    // A different ID needs its own file.
    await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Voter ID'));
    expect(find.text(mask), findsNothing);
    expect(find.text('certificate.pdf'), findsNothing);
    await _tapText(tester, 'Choose ID photo or PDF');
    await _tapFinder(tester, find.byType(CheckboxListTile));
    await _addTeacherFiles(tester);
    await _tapText(tester, 'Next');
    expect(find.text('Pay the registration fee'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cities can be searched by typing', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      TutorApp(
        locationProvider: () async =>
            throw const PermissionDeniedException('denied'),
      ),
    );
    await _registerStudent(tester);
    await _enterCode(tester);
    final search = find.byKey(const ValueKey('search-list'));
    final cities = find.descendant(
        of: find.byType(Dialog), matching: find.byType(ListTile));

    await _tapText(tester, 'Choose my city instead');
    expect(_hasCursor(tester, search), isTrue);
    await tester.enterText(search, 'xyz');
    await tester.pumpAndSettle();
    expect(find.textContaining('No match found.'), findsOneWidget);

    // Cities that start with the letters come first.
    await tester.enterText(search, 'a');
    await tester.pumpAndSettle();
    final first = tester.widget<ListTile>(cities.first);
    expect((first.title! as Text).data, startsWith('A'));
    await tester.enterText(search, 'noi');
    await tester.pumpAndSettle();
    expect(cities, findsOneWidget);
    expect(tester.takeException(), isNull);

    // With one city left, the keyboard's Done key chooses it.
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Allow your location?'), findsNothing);
    expect(find.text('Teachers for you'), findsOneWidget);
  });

  testWidgets('teachers allow their location in a window', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var blocked = true;
    await tester.pumpWidget(
      TutorApp(
        locationProvider: () async => blocked
            ? throw const PermissionDeniedException('denied')
            : await _testLocation(),
      ),
    );
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);

    // Blocked: the window stays, explains, and offers the city they chose.
    expect(find.text('Allow your location?'), findsOneWidget);
    expect(find.text('How to allow location'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await _tapText(tester, 'Next');
    expect(find.text('How to allow location'), findsNothing);
    await _tapText(tester, 'Use Gwalior instead');
    expect(find.text('Step 3 of 4'), findsOneWidget);

    // It can be changed later, and a failed change keeps the last one.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await _openSection(tester, 'area');
    expect(
        find.textContaining('Using Gwalior as your location.'), findsOneWidget);
    await _tapText(tester, 'Change location');
    await _tapText(tester, 'Allow location');
    expect(find.text('How to allow location'), findsOneWidget);
    blocked = false;
    await _tapText(tester, 'Allow location');
    expect(find.text('Allow your location?'), findsNothing);
    expect(find.textContaining('Location ready.'), findsOneWidget);
    await _tapText(tester, 'Next');
    expect(find.text('Allow your location?'), findsNothing);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('teacher form shows every problem and scrolls to the first',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    expect(find.textContaining('Welcome to'), findsNothing);
    await tester.ensureVisible(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();

    // Only the first part to fix opens, and the others are marked.
    expect(_sectionNames.where(_isSectionOpen), ['subjects']);
    expect(find.text('Needs your attention'), findsNWidgets(4));
    final top = tester.getTopLeft(find.byType(TextFormField).first).dy;
    expect(top, inInclusiveRange(72, 400));
    await _openAllSections(tester);
    for (final message in [
      'Enter a monthly fee greater than zero.',
      'Choose at least one place where you teach.\nChoose how you give demo lessons: online, offline, or both.',
      'Enter your qualification or training.',
      'Choose your city and your area.',
    ]) {
      expect(find.text(message), findsOneWidget);
    }
  });

  testWidgets('next moves the cursor to the first student field to fix',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _tapText(tester, 'I’m here to learn');

    await _tapText(tester, 'Send code');
    expect(_hasCursor(tester, _field('Student name')), isTrue);
    await tester.enterText(_field('Student name'), 'Alex Morgan');
    await _tapText(tester, 'Send code');
    expect(find.text('Enter your mobile number.'), findsOneWidget);
    expect(_hasCursor(tester, _field('Mobile number')), isTrue);
    await tester.enterText(_field('Mobile number'), '98765');
    await _tapText(tester, 'Send code');
    expect(find.text('Enter the 10-digit number without +91.'), findsOneWidget);
    expect(_hasCursor(tester, _field('Mobile number')), isTrue);
    await tester.enterText(_field('Mobile number'), '9876543210');
    await _tapText(tester, 'Send code');
    expect(_isInside(find.byType(Checkbox).last), isTrue);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('next moves the cursor to the first teacher field to fix',
      (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _tapText(tester, 'I’m here to teach');

    await tester.enterText(_field('Your name'), 'Maya Kapoor');
    expect(_field('Email address'), findsNothing);
    await tester.enterText(_field('Mobile number'), '98765');
    await _tapText(tester, 'Send code');
    expect(find.text('Enter the 10-digit number without +91.'), findsOneWidget);
    expect(_hasCursor(tester, _field('Mobile number')), isTrue);
    await tester.enterText(_field('Create a password'), 'secret-password');
    await _tapFinder(tester, find.byType(Checkbox).last);

    // The number is verified here, before the next page opens.
    await tester.enterText(_field('Mobile number'), '9876543210');
    await _tapText(tester, 'Send code');
    await _tapText(tester, 'Change number');
    expect(find.text('Verify your mobile number to finish registration.'),
        findsOneWidget);
    expect(find.text('Create your teacher account'), findsOneWidget);
    await _enterCode(tester);
    expect(find.text('Your teaching'), findsWidgets);

    await _tapText(tester, 'Next');
    final subjects = _field('Your subjects');
    expect(_hasCursor(tester, subjects), isTrue);
    expect(tester.getTopLeft(subjects).dy, inInclusiveRange(0, 740));
    await tester.enterText(subjects, 'Guitar');
    await _openSection(tester, 'languages');
    await _tapFinder(tester, find.byKey(const ValueKey('language-picker')));
    await tester.enterText(find.byKey(const ValueKey('search-list')), 'hin');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Hindi'));
    await tester.pumpAndSettle();
    await tester.enterText(subjects, 'Guitar, Physics');
    await _openSection(tester, 'classes');
    await _tapText(tester, 'Classes 6–8');
    await _openSection(tester, 'places');
    await _tapText(tester, 'Own tuition');
    await _tapText(tester, 'Offline demo');

    await _tapText(tester, 'Next');
    final fee = _field('Monthly fee for one student');
    expect(_hasCursor(tester, fee), isTrue);
    expect(tester.getTopLeft(fee).dy, inInclusiveRange(0, 740));
  });

  testWidgets('password can be shown and the terms label can be tapped',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await tester.ensureVisible(find.text('I’m here to teach'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('I’m here to teach'));
    await tester.pumpAndSettle();

    bool isHidden() => tester
        .widget<EditableText>(find.byType(EditableText).at(2))
        .obscureText;
    expect(isHidden(), isTrue);
    await _tapFinder(tester, find.byTooltip('Show password'));
    expect(isHidden(), isFalse);

    final label = find.text('I agree to the Teacher Terms and Conditions.');
    await tester.ensureVisible(label);
    await tester.pumpAndSettle();
    await tester.tap(label);
    await tester.pumpAndSettle();
    expect(tester.widget<Checkbox>(find.byType(Checkbox).last).value, isTrue);
  });

  testWidgets('teacher form fits a narrow phone screen', (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    expect(find.text('Step 2 of 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _fillTeacherProfile(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    await _addTeacherFiles(tester);
    await _addIdProof(tester);
    await _tapText(tester, 'Next');
    await _tapText(tester, 'Simulate payment · ₹99');
    await _tapText(tester, 'Add more to your profile (optional)');
    expect(tester.takeException(), isNull);
  });

  testWidgets('teachers pick their area from the list of their city',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _openSection(tester, 'area');
    final cityBox = find.byKey(const ValueKey('area-city'));
    final areaBox = find.byKey(const ValueKey('area'));
    Finder inBox(Finder box, String text) =>
        find.descendant(of: box, matching: find.text(text));

    // The area needs a city first, so its box asks for that.
    await _tapFinder(tester, areaBox);
    expect(find.text('Choose your city'), findsOneWidget);
    await _searchAndTap(tester, 'bho', 'Bhopal');
    expect(find.text('Choose your area in Bhopal'), findsOneWidget);
    expect(find.text('Lashkar'), findsNothing);
    await _searchAndTap(tester, 'aler', 'Add "aler"');
    expect(inBox(areaBox, 'Aler'), findsOneWidget);
    expect(inBox(cityBox, 'Bhopal'), findsOneWidget);

    // An area belongs to its city, so a new city needs a new area.
    await _tapFinder(tester, cityBox);
    await _searchAndTap(tester, 'gwal', 'Gwalior');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(inBox(cityBox, 'Gwalior'), findsOneWidget);
    expect(inBox(areaBox, 'Aler'), findsNothing);
    await _tapFinder(tester, areaBox);
    await _searchAndTap(tester, 'mor', 'Morar');
    expect(inBox(areaBox, 'Morar'), findsOneWidget);

    // A town that is not in the list can be typed, and so can its area.
    await _tapFinder(tester, cityBox);
    await _searchAndTap(tester, 'dabra', 'Add "dabra"');
    expect(find.textContaining('Type the name of your area'), findsOneWidget);
    await _searchAndTap(
        tester, 'station road, ward', 'Add "station road, ward"');
    expect(inBox(cityBox, 'Dabra'), findsOneWidget);
    expect(inBox(areaBox, 'Station road ward'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('every city in India has a list of areas', () {
    final cities = defaultCountry.cities.map((city) => city.name);
    expect(indianCitiesWithAreas.toSet(), cities.toSet());
    for (final city in cities) {
      final areas = areasOf('IN', city);
      expect(areas.length, greaterThanOrEqualTo(15), reason: city);
      expect(areas.toSet().length, areas.length, reason: city);
      for (final area in areas) {
        expect(area, matches(r'^[A-Z0-9][A-Za-z0-9 ]+$'), reason: city);
        expect(hasContactDetails('$area, $city'), isFalse, reason: area);
      }
    }
    final sectors = areasOf('IN', 'Chandigarh');
    expect(sectors.indexOf('Sector 7'), lessThan(sectors.indexOf('Sector 10')));
    expect(areasOf('NP', 'Kathmandu'), isEmpty);
  });

  test('country data is complete and consistent', () {
    expect(countries.length, greaterThanOrEqualTo(195));
    expect(countries.map((c) => c.isoCode).toSet().length, countries.length);
    expect(countries.map((c) => c.name).toSet().length, countries.length);
    for (final country in countries) {
      expect(country.isoCode, matches(r'^[A-Z]{2}$'));
      expect(country.dialCode, matches(r'^[1-9]\d{0,3}$'));
      expect(country.currency, matches(r'^[A-Z]{3}$'));
      expect(country.cities, isNotEmpty, reason: country.name);
      expect(
        country.cities.map((city) => city.name).toSet().length,
        country.cities.length,
        reason: country.name,
      );
      for (final city in country.cities) {
        expect(city.latitude.abs(), lessThanOrEqualTo(90));
        expect(city.longitude.abs(), lessThanOrEqualTo(180));
      }
    }
  });

  testWidgets('students verify their number in a window on the last page',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    expect(find.text('Verify your mobile number'), findsOneWidget);
    expect(find.text('e.g. 98765 43210'), findsOneWidget);

    await tester.enterText(_field('Mobile number'), '9876543210');
    await _tapText(tester, 'Send code');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
    final codeField = find.byKey(const ValueKey('verification-code'));
    expect(_hasCursor(tester, codeField), isTrue);

    // Closing the window does not finish the registration.
    await _tapText(tester, 'Change number');
    expect(find.text('Verify your mobile number to finish registration.'),
        findsOneWidget);
    expect(find.textContaining('Welcome back'), findsNothing);

    await _tapText(tester, 'Send code');
    final code = _shownDemoCode(tester);
    await tester.enterText(codeField, code == '000000' ? '111111' : '000000');
    await _tapText(tester, 'Verify code');
    expect(find.textContaining('That code is not right.'), findsOneWidget);
    expect(_hasCursor(tester, codeField), isTrue);
    await tester.enterText(codeField, code);
    await _tapText(tester, 'Verify code');
    // No fee: only the location is asked for before the teachers appear.
    expect(find.text('Allow your location?'), findsOneWidget);
    expect(find.text('Teachers for you'), findsNothing);
    expect(tester.takeException(), isNull);
    await _tapText(tester, 'Allow location');
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.textContaining('Simulate payment'), findsNothing);
    expect(find.text('Teachers for you'), findsOneWidget);
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a code stops working after five wrong attempts', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await tester.enterText(_field('Mobile number'), '9876543210');
    await _tapText(tester, 'Send code');
    final code = _shownDemoCode(tester);
    final codeField = find.byKey(const ValueKey('verification-code'));
    for (var attempt = 0; attempt < 5; attempt++) {
      await tester.enterText(codeField, code == '000000' ? '111111' : '000000');
      await _tapText(tester, 'Verify code');
    }
    await tester.enterText(codeField, code);
    await _tapText(tester, 'Verify code');
    expect(find.textContaining('can no longer be used'), findsOneWidget);

    await _tapText(tester, 'Send a new code');
    await tester.enterText(codeField, _shownDemoCode(tester));
    await _tapText(tester, 'Verify code');
    await _tapText(tester, 'Allow location');
    expect(find.text('Welcome back, Alex'), findsOneWidget);
  });

  testWidgets('the country of the first page sets the currency and cities',
      (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _openAllSections(tester);
    expect(find.byKey(const ValueKey('country-picker')), findsNothing);
    expect(find.textContaining('(+91)'), findsNothing);
    await _enterArea(tester);

    // Another country drops the city and the area.
    await _changeCountry(tester, 'Kenya');
    await _openAllSections(tester);
    expect(find.byKey(const ValueKey('country-picker')), findsNothing);
    expect(find.text('KES '), findsOneWidget);
    expect(find.text('Gwalior'), findsNothing);
    expect(find.text('Lashkar'), findsNothing);
    await _tapFinder(tester, find.byKey(const ValueKey('area-city')));
    expect(find.text('Delhi'), findsNothing);
    await _searchAndTap(tester, 'nairo', 'Nairobi');
    await _searchAndTap(tester, 'westlands', 'Add "westlands"');
    expect(find.text('Westlands'), findsOneWidget);
  });

  testWidgets('a mobile number can be from another country', (tester) async {
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _chooseCountry(tester, 'Kenya');
    expect(find.text('Kenya (+254)'), findsOneWidget);
    await tester.enterText(_field('Mobile number'), '712345678');
    await _tapText(tester, 'Send code');
    expect(find.textContaining('+254 712345678'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('verification-code')),
      _shownDemoCode(tester),
    );
    await _tapText(tester, 'Verify code');
    await _tapText(tester, 'Allow location');
    expect(find.text('Welcome back, Alex'), findsOneWidget);
  });
  testWidgets('a student form comes back after a reload', (tester) async {
    final store = _MemoryDraftStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, draftStore: store),
    );
    await _registerStudent(tester);
    await tester.enterText(_field('Mobile number'), '9876543210');
    await tester.pump(const Duration(seconds: 1));

    await _reload(tester, store);
    expect(find.text('What would you like to do?'), findsOneWidget);
    expect(find.text('Your saved details are back'), findsNothing);
    await _tapText(tester, 'I’m here to learn');
    expect(find.text('Your saved details are back'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.text('9876543210'), findsOneWidget);

    await _tapText(tester, 'Clear saved details and start again');
    await tester.pump(const Duration(seconds: 1));
    expect(store.draft, isNull);
    expect(find.text('What would you like to do?'), findsOneWidget);
  });

  test('closing the phone app empties the form', () async {
    final store = _MemoryDraftStore();
    final form = {'role': 'teacher', 'name': 'Asha'};
    RestorationBucket session() =>
        RestorationBucket.empty(restorationId: 'session', debugOwner: null);

    // Closed by the person: the phone has nothing to give back.
    final first = session();
    await store.save(form);
    expect(await loadDraftOnPhone(store, Future.value(first)), isNull);
    expect(await store.load(), isNull);

    // Closed by the phone itself: the same session comes back.
    await store.save(form);
    expect(await loadDraftOnPhone(store, Future.value(first)), form);

    // Then closed by the person.
    expect(await loadDraftOnPhone(store, Future.value(session())), isNull);
    expect(await store.load(), isNull);

    // A phone that never answers must not stop the app from opening.
    await store.save(form);
    final silent = Completer<RestorationBucket?>();
    expect(
      await loadDraftOnPhone(store, silent.future, wait: Duration.zero),
      isNull,
    );
    expect(await store.load(), isNull);
  });

  testWidgets('a teacher form comes back without the password', (tester) async {
    final store = _MemoryDraftStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, draftStore: store),
    );
    await _registerAccount(tester);
    await _changeCountry(tester, 'Kenya');
    await _openAllSections(tester);
    await _tapText(tester, 'Own tuition');
    await tester.pump(const Duration(seconds: 1));
    expect(store.draft.toString(), isNot(contains('safe-password-123')));

    await _reload(tester, store);
    expect(find.text('What would you like to do?'), findsOneWidget);
    await _tapText(tester, 'I’m here to teach');
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await _openSection(tester, 'fee');
    expect(find.text('KES '), findsOneWidget);
    await _openSection(tester, 'places');
    final chip = find.widgetWithText(FilterChip, 'Own tuition');
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
  });

  testWidgets('choosing the other role does not use the saved details',
      (tester) async {
    final store = _MemoryDraftStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, draftStore: store),
    );
    await _registerStudent(tester);
    await tester.pump(const Duration(seconds: 1));

    await _reload(tester, store);
    await _tapText(tester, 'I’m here to teach');
    expect(find.text('Create your teacher account'), findsOneWidget);
    expect(find.textContaining('Registration fee'), findsNothing);
    expect(find.text('Your saved details are back'), findsNothing);
    expect(find.text('Alex Morgan'), findsNothing);
    expect(tester.widget<Checkbox>(find.byType(Checkbox)).value, isFalse);
  });

  testWidgets('the back button of a phone goes back one page', (tester) async {
    var leftApp = false;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'SystemNavigator.pop') leftApp = true;
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );
    Future<void> goBack() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await goBack();
    expect(find.text('Create your teacher account'), findsOneWidget);
    await goBack();
    expect(find.text('What would you like to do?'), findsOneWidget);

    await _registerStudent(tester);
    await goBack();
    expect(find.text('What would you like to do?'), findsOneWidget);
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapFinder(tester, find.text('View profile').first);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    await goBack();
    expect(find.text('Book a demo lesson · ₹99'), findsOneWidget);
    await goBack();
    expect(find.text('Teachers for you'), findsOneWidget);
    expect(leftApp, isFalse);
    await goBack();
    expect(leftApp, isTrue);
  });

  testWidgets('everything fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await _tapFinder(tester, find.text('View profile').first);
    await _tapText(tester, 'Book a demo lesson · ₹99');
    await _tapText(tester, 'Simulate payment · ₹99');
    expect(find.text('Message teacher to agree a time'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    expect(find.text('Step 3 of 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved form cannot skip number verification', (tester) async {
    await tester.pumpWidget(
      const TutorApp(
        locationProvider: _testLocation,
        initialDraft: {
          'role': 'student',
          'name': 'Alex Morgan',
          'phone': '9876543210',
          'country': 'IN',
          'acceptedTerms': true,
          'isPastFirstForm': true,
          // Saved by an older version of the app.
          'studentLevel': 'Adult learner',
          'classes': 'not a list',
        },
      ),
    );
    await tester.pumpAndSettle();
    await _tapText(tester, 'I’m here to learn');
    expect(find.text('Verify your mobile number'), findsOneWidget);
    expect(find.text('Mobile number verified'), findsNothing);
    expect(find.text('Send code'), findsOneWidget);
  });

  testWidgets('a student is saved and sees the approved teachers',
      (tester) async {
    final store = _FakeProfileStore()..failures = 1;
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, profileStore: store),
    );
    await _registerStudent(tester);
    await _enterCode(tester);
    await _tapText(tester, 'Allow location');

    // Without internet the form stays, and nobody is told it was saved.
    expect(find.text('Your details were not saved'), findsOneWidget);
    expect(find.text('Welcome back, Alex'), findsNothing);
    store.canLoad = false;
    await _tapText(tester, 'Try again');
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(store.student, ('Alex Morgan', '+91 9876543210'));

    expect(find.text('Saved Teacher'), findsNothing);
    store.canLoad = true;
    await _tapText(tester, 'Load teachers again');
    expect(find.text('Some teachers could not be loaded'), findsNothing);
    expect(find.text('Saved Teacher'), findsOneWidget);

    // Logging in opens the saved account, but not with another number.
    await _logOut(tester);
    await _tapText(tester, 'I’m here to learn');
    await _tapText(tester, 'Log in');
    expect(_field('Student name'), findsNothing);
    await _enterCode(tester, '9000000009');
    expect(find.textContaining('No account with this number'), findsOneWidget);
    store.canLoad = false;
    await _enterCode(tester);
    expect(find.textContaining('Could not log in.'), findsOneWidget);
    store.canLoad = true;
    await _enterCode(tester);
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(find.text('Teachers for you'), findsOneWidget);
    expect(find.text('Allow your location?'), findsNothing);
  });

  testWidgets('the front page logs in students and teachers', (tester) async {
    final store = _FakeProfileStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, profileStore: store),
    );
    const login = 'Already a user? Log in';
    await _tapText(tester, login);
    expect(find.text('Sign up'), findsNothing);
    expect(find.text('Never shown to teachers.'), findsNothing);
    await _enterCode(tester);
    expect(find.textContaining('or go back and register.'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('What would you like to do?'), findsOneWidget);

    store.student = ('Alex Morgan', '+91 9876543210');
    await _tapText(tester, login);
    expect(find.textContaining('No account'), findsNothing);
    await _enterCode(tester);
    expect(find.text('Welcome back, Alex'), findsOneWidget);
    expect(find.text('Teachers for you'), findsOneWidget);
    await _logOut(tester);

    // One number can have both kinds of account.
    final [record] = await store.loadTeachers();
    store.teachers.add((
      record,
      const PrivateContact(phone: '+91 9876543210', country: 'IN'),
    ));
    await _tapText(tester, login);
    await _enterCode(tester);
    await _tapText(tester, 'Teacher account');
    expect(find.text('Welcome back, Saved.'), findsOneWidget);
    await _logOut(tester);

    store.student = null;
    await _tapText(tester, login);
    await _enterCode(tester);
    expect(find.text('Welcome back, Saved.'), findsOneWidget);
  });

  testWidgets('log out fits at the top of a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    expect(find.text('Log out'), findsNothing);
    await _registerStudent(tester);
    expect(find.text('Log out'), findsNothing);
    await _finishStudentProfile(tester);
    expect(tester.getBottomRight(find.text('Log out')).dy, lessThan(72));
    await _logOut(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('looking at login keeps an unfinished form', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final store = _MemoryDraftStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, draftStore: store),
    );
    await _registerAccount(tester);
    await tester.pump(const Duration(seconds: 1));
    await _reload(tester, store);
    await _tapText(tester, 'Already a user? Log in');
    await tester.enterText(_field('Mobile number'), '9000000009');
    await _tapText(tester, 'Back to front page');
    await _tapText(tester, 'I’m here to teach');

    // The number changed, so it has to be verified before going on.
    expect(find.text('Create your teacher account'), findsOneWidget);
    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.text('Mobile number verified'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('logging in needs a code and an account', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(TutorApp(locationProvider: _testLocation));
    await _tapText(tester, 'I’m here to teach');
    await _tapText(tester, 'Log in');
    expect(find.text('Teacher login'), findsOneWidget);
    expect(find.textContaining('Step '), findsNothing);
    await _tapText(tester, 'Send code');
    expect(find.text('Enter your mobile number.'), findsOneWidget);
    await tester.enterText(_field('Mobile number'), '9876543210');
    await _tapText(tester, 'Send code');
    await _tapText(tester, 'Change number');
    expect(find.text('Verify your mobile number to log in.'), findsOneWidget);
    await _enterCode(tester);
    expect(find.textContaining('No account with this number'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await _tapText(tester, 'Sign up');
    expect(find.text('Create your teacher account'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a mobile number shows only once the payment is confirmed',
      (tester) async {
    const number = 'Mobile number: +91 9000000001';
    final store = _FakeProfileStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, profileStore: store),
    );
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await tester.enterText(
      find.byKey(const ValueKey('teacher-search')),
      'Saved Teacher',
    );
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.text('Lashkar, Gwalior'), findsOneWidget);
    expect(find.textContaining('9000000001'), findsNothing);
    expect(store.demos, isEmpty);
    expect(store.choices, isEmpty);

    // The payment in the app is only simulated, so it unlocks nothing yet.
    await _tapText(tester, 'Book a demo lesson · ₹99');
    expect(store.choices, [('other', 'Online demo')]);
    expect(store.demos, isEmpty);
    await _tapText(tester, 'Simulate payment · ₹99');
    expect(store.demos, ['other']);
    expect(
      find.text('Mobile number is still locked'),
      findsOneWidget,
    );
    expect(find.textContaining('9000000001'), findsNothing);

    store.canLoad = false;
    await _tapText(tester, 'Check again');
    expect(find.textContaining('It could not be checked.'), findsOneWidget);

    store
      ..canLoad = true
      ..isPaid = true;
    await _tapText(tester, 'Check again');
    expect(find.text(number), findsOneWidget);
    expect(find.textContaining('still locked'), findsNothing);
  });

  testWidgets('a paid demo is still open after the app restarts',
      (tester) async {
    final store = _FakeProfileStore()..isPaid = true;
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, profileStore: store),
    );
    await _registerStudent(tester);
    await _finishStudentProfile(tester);
    await tester.enterText(
      find.byKey(const ValueKey('teacher-search')),
      'Saved Teacher',
    );
    await _tapFinder(tester, find.text('View profile').first);
    expect(find.text('Mobile number: +91 9000000001'), findsOneWidget);
    expect(find.text('Book a demo lesson · ₹99'), findsNothing);
  });

  testWidgets('a teacher is saved without the password', (tester) async {
    final store = _FakeProfileStore();
    await tester.pumpWidget(
      TutorApp(locationProvider: _testLocation, profileStore: store),
    );
    await _registerAccount(tester);
    await _fillTeacherProfile(tester);
    await _addTeacherFiles(tester);
    await _addIdProof(tester);
    await _tapText(tester, 'Next');
    expect(store.teachers, isEmpty);
    await _tapText(tester, 'Simulate payment · ₹99');

    expect(find.text('You are registered, Alex.'), findsOneWidget);
    expect(find.textContaining('once it is approved'), findsOneWidget);
    final (teacher, contact) = store.teachers.single;
    expect(teacher.subjects, 'Guitar');
    expect(teacher.classes, 'Music classes');
    expect(teacher.monthlyFee, 5500);
    expect(teacher.toRow().toString(), isNot(contains('safe-password-123')));
    expect(teacher.area, 'Lashkar, Gwalior');
    expect(contact.phone, '+91 9876543210');

    await _logOut(tester);
    await _tapText(tester, 'I’m here to teach');
    await _tapText(tester, 'Log in');
    await _enterCode(tester);
    expect(find.text('Welcome back, Alex.'), findsOneWidget);
    expect(find.text('Students can see your profile.'), findsOneWidget);
    expect(find.text('Guitar'), findsOneWidget);
    expect(find.textContaining(RegExp('home address', caseSensitive: false)),
        findsNothing);

    // A change keeps everything else, and has to be approved again.
    await _tapText(tester, 'Add more to your profile (optional)');
    await tester.enterText(_field('A little about you'), 'Fun lessons.');
    await _tapText(tester, 'Save');
    final (changed, sameContact) = store.teachers.last;
    expect(changed.toRow(), {...teacher.toRow(), 'bio': 'Fun lessons.'});
    expect(sameContact.phone, contact.phone);
    expect(find.textContaining('once it is approved'), findsOneWidget);
  });
}

class _FakeProfileStore implements ProfileStore {
  int failures = 0;
  bool canLoad = true;
  (String, String)? student;
  final teachers = <(TeacherRecord, PrivateContact)>[];
  bool isPaid = false;
  final choices = <(String, String)>[];
  final demos = <String>[];

  @override
  Future<void> chooseTeacher(String teacherId, String demoMode) async {
    if (!canLoad) throw Exception('offline');
    choices.add((teacherId, demoMode));
  }

  @override
  Future<TeacherContact?> requestDemo(String teacherId, String demoMode) async {
    if (!canLoad) throw Exception('offline');
    demos.add(teacherId);
    return isPaid
        ? const TeacherContact(
            phone: '+91 9000000001',
          )
        : null;
  }

  @override
  Future<Set<String>> loadPaidDemos() async => {if (isPaid) 'other'};

  @override
  Future<String> saveTeacher(
    TeacherRecord teacher,
    PrivateContact contact,
  ) async {
    teachers.add((teacher, contact));
    return 'me';
  }

  @override
  Future<void> saveStudent({
    required String name,
    required PrivateContact contact,
    required double latitude,
    required double longitude,
  }) async {
    if (failures-- > 0) throw Exception('offline');
    student = (name, contact.phone);
  }

  @override
  Future<List<TeacherRecord>> loadTeachers() async {
    if (!canLoad) throw Exception('offline');
    return const [
      TeacherRecord(
        id: 'other',
        name: 'Saved Teacher',
        area: 'Lashkar, Gwalior',
        subjects: 'Guitar',
        classes: 'Adult learners',
        languages: 'Hindi',
        teachingPreferences: ['Online demo'],
        monthlyFee: 900,
        currency: 'INR',
        experienceYears: 3,
        bio: '',
        qualification: 'B.Com',
        achievements: '',
        latitude: 28.61,
        longitude: 77.21,
      ),
    ];
  }

  @override
  Future<SavedTeacher?> findTeacher(String phone) async {
    if (!canLoad) throw Exception('offline');
    if (teachers.isEmpty || teachers.last.$2.phone != phone) return null;
    final (profile, contact) = teachers.last;
    return SavedTeacher(profile: profile, contact: contact, isApproved: true);
  }

  @override
  Future<SavedStudent?> findStudent(String phone) async {
    if (!canLoad) throw Exception('offline');
    if (student?.$2 != phone) return null;
    return SavedStudent(
      name: student!.$1,
      country: 'IN',
      latitude: 28.61,
      longitude: 77.21,
    );
  }
}

class _FakeFilePicker extends FilePicker {
  @override
  Future<FilePickerResult?> pickFiles({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    bool allowCompression = true,
    int compressionQuality = 30,
    bool allowMultiple = false,
    bool withData = false,
    bool withReadStream = false,
    bool lockParentWindow = false,
    bool readSequential = false,
  }) async {
    final name = switch (type) {
      FileType.video => 'private-98765.mp4',
      FileType.image => 'photo.png',
      _ => 'certificate.pdf',
    };
    return FilePickerResult([
      PlatformFile(
        name: name,
        size: 1024,
        path: '/files/$name',
        bytes: type == FileType.image
            ? File('sample_data/demo_teacher_photo.png').readAsBytesSync()
            : null,
      ),
    ]);
  }
}

class _FakeCamera extends CameraPlatform {
  int stops = 0;

  @override
  Future<int> createCameraWithSettings(
    CameraDescription cameraDescription,
    MediaSettings mediaSettings,
  ) async =>
      1;

  @override
  Future<void> initializeCamera(
    int cameraId, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {}

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int cameraId) =>
      Stream.value(
        CameraInitializedEvent(
          cameraId,
          640,
          480,
          ExposureMode.auto,
          false,
          FocusMode.auto,
          false,
        ),
      );

  @override
  Stream<CameraErrorEvent> onCameraError(int cameraId) =>
      StreamController<CameraErrorEvent>().stream;

  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      const Stream.empty();

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async {}

  @override
  Future<XFile> stopVideoRecording(int cameraId) async {
    stops++;
    return XFile.fromData(Uint8List(8), path: '/recorded.mp4', length: 8);
  }

  @override
  Widget buildPreview(int cameraId) => const SizedBox.expand();

  @override
  Future<void> dispose(int cameraId) async {}
}

class _FakeVideoPlayer extends VideoPlayerPlatform {
  _FakeVideoPlayer({
    this.canPlay = true,
    this.length = const Duration(seconds: 12),
  });

  final bool canPlay;
  Duration length;
  final sources = <String?>[];
  final calls = <String>[];

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    sources.add(options.dataSource.uri);
    return 1;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => canPlay
      ? Stream.value(
          VideoEvent(
            eventType: VideoEventType.initialized,
            duration: length,
            size: const Size(640, 360),
          ),
        )
      : Stream.error(PlatformException(code: 'format', message: 'No decoder'));

  @override
  Future<void> play(int playerId) async => calls.add('play');

  @override
  Future<void> pause(int playerId) async => calls.add('pause');

  @override
  Future<void> dispose(int playerId) async => calls.add('dispose');

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}

  @override
  Future<void> seekTo(int playerId, Duration position) async {}

  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;

  @override
  Widget buildView(int playerId) => const SizedBox.expand();
}

class _MemoryDraftStore implements DraftStore {
  Map<String, Object?>? draft;

  @override
  Future<Map<String, Object?>?> load() async => draft;

  @override
  Future<void> save(Map<String, Object?> draft) async => this.draft = draft;

  @override
  Future<void> clear() async => draft = null;
}

Future<void> _reload(WidgetTester tester, _MemoryDraftStore store) async {
  final draft = await store.load();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    TutorApp(
      locationProvider: _testLocation,
      draftStore: store,
      initialDraft: draft,
    ),
  );
  await tester.pumpAndSettle();
}

Future<Position> _testLocation() async {
  return Position(
    timestamp: DateTime(2026),
    latitude: 28.6139,
    longitude: 77.2090,
    altitude: 0,
    accuracy: 5,
    altitudeAccuracy: 5,
    heading: 0,
    headingAccuracy: 5,
    speed: 0,
    speedAccuracy: 0,
    isMocked: true,
  );
}

Future<Position> _farAwayLocation() async {
  return Position(
    timestamp: DateTime(2026),
    latitude: 0,
    longitude: 0,
    altitude: 0,
    accuracy: 5,
    altitudeAccuracy: 5,
    heading: 0,
    headingAccuracy: 5,
    speed: 0,
    speedAccuracy: 0,
    isMocked: true,
  );
}

Future<void> _finishStudentProfile(WidgetTester tester) async {
  await _verifyPhone(tester);
}

Future<void> _selectTeacherFilter(
  WidgetTester tester,
  String key,
  String option,
) async {
  final filter = find.byKey(ValueKey(key));
  await tester.ensureVisible(filter);
  await tester.pumpAndSettle();
  await tester.tap(filter);
  await tester.pumpAndSettle();
  // Look only inside the menu, as the page behind can show the same words.
  final menu = find.byType(Scrollable).last;
  final item = find.descendant(of: menu, matching: find.text(option));
  // A long menu opens at the chosen option, so start again from the top.
  await tester.drag(menu, const Offset(0, 2000));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(item, 60, scrollable: menu);
  await tester.pumpAndSettle();
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _registerAccount(WidgetTester tester) async {
  await tester.ensureVisible(find.text('I’m here to teach'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('I’m here to teach'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Alex Morgan');
  await tester.enterText(fields.at(1), '9876543210');
  await tester.enterText(fields.at(2), 'safe-password-123');
  await tester.ensureVisible(find.text('Read Teacher Terms and Conditions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Read Teacher Terms and Conditions'));
  await tester.pumpAndSettle();
  expect(find.text('Teacher Terms and Conditions'), findsOneWidget);
  expect(
    find.textContaining('The preview does not verify credentials'),
    findsOneWidget,
  );
  await tester.tap(find.text('Close'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byType(Checkbox).last);
  await tester.pumpAndSettle();
  await tester.tap(find.byType(Checkbox).last);
  await tester.pump();
  await _enterCode(tester);
}

Finder _field(String label) => find.widgetWithText(TextFormField, label);

bool _hasCursor(WidgetTester tester, Finder field) => tester
    .state<EditableTextState>(
      find.descendant(of: field, matching: find.byType(EditableText)),
    )
    .widget
    .focusNode
    .hasFocus;

/// Whether the focused control is somewhere inside [parent].
bool _isInside(Finder parent) {
  final target = parent.evaluate().single;
  var inside = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((element) {
    inside = element == target;
    return !inside;
  });
  return inside;
}

Future<void> _tapFinder(WidgetTester tester, Finder finder) async {
  // Typing scrolls to the field, so let that finish first.
  await tester.pumpAndSettle();
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapText(WidgetTester tester, String text) async {
  // Typing scrolls to the field, so let that finish first.
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text(text));
  await tester.pumpAndSettle();
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

String _shownDemoCode(WidgetTester tester) => tester
    .widget<Text>(find.textContaining('Demo code: '))
    .data!
    .replaceFirst('Demo code: ', '');

bool _isSectionOpen(String name) =>
    find.byKey(ValueKey('section-$name-content')).evaluate().isNotEmpty;

/// Opens one collapsible part of the "Your teaching" page.
Future<void> _openSection(WidgetTester tester, String name) async {
  if (_isSectionOpen(name)) return;
  await _tapFinder(tester, find.byKey(ValueKey('section-$name')));
}

const _sectionNames = [
  'subjects',
  'languages',
  'classes',
  'places',
  'fee',
  'area',
];

Future<void> _openAllSections(WidgetTester tester) async {
  for (final name in _sectionNames) {
    // The classes are there only for school subjects.
    if (find.byKey(ValueKey('section-$name')).evaluate().isEmpty) continue;
    await _openSection(tester, name);
  }
}

/// Fills the shortest valid teacher form and goes on to the files and ID.
Future<void> _fillTeacherProfile(WidgetTester tester) async {
  await _openAllSections(tester);
  await tester.enterText(_field('Your subjects'), 'Guitar');
  await _tapFinder(tester, find.byKey(const ValueKey('language-picker')));
  await tester.enterText(find.byKey(const ValueKey('search-list')), 'hin');
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, 'Hindi'));
  await tester.pumpAndSettle();
  for (final option in [
    'Online classes',
    'Offline demo',
    'Online demo',
  ]) {
    await _tapText(tester, option);
  }
  await tester.enterText(_field('Monthly fee for one student'), '5500');
  await tester.enterText(_field('Years of teaching experience'), '12');
  await tester.enterText(_field('Qualification or training'), 'B.Com');
  await _enterArea(tester);
  await _tapText(tester, 'Next');
  // The window opens only while there is no location yet.
  if (find.text('Allow your location?').evaluate().isNotEmpty) {
    await _tapText(tester, 'Allow location');
  }
}

Future<void> _enterArea(WidgetTester tester) async {
  await _tapFinder(tester, find.byKey(const ValueKey('area-city')));
  await _searchAndTap(tester, 'gwal', 'Gwalior');
  await _searchAndTap(tester, 'lash', 'Lashkar');
}

Future<void> _searchAndTap(
  WidgetTester tester,
  String letters,
  String name,
) async {
  await tester.enterText(find.byKey(const ValueKey('search-list')), letters);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
}

Future<void> _addTeacherFiles(WidgetTester tester) async {
  FilePicker.platform = _FakeFilePicker();
  final player = VideoPlayerPlatform.instance;
  if (player is! _FakeVideoPlayer || !player.canPlay) {
    VideoPlayerPlatform.instance = _FakeVideoPlayer();
  }
  await _tapText(tester, 'Choose one photo');
  await _tapText(tester, 'Choose an introductory video');
  await _tapText(tester, 'Choose PDF documents');
}

/// Fills the ID part.
Future<void> _addIdProof(WidgetTester tester) async {
  FilePicker.platform = _FakeFilePicker();
  await _tapFinder(tester, find.widgetWithText(ChoiceChip, 'Passport'));
  await _tapText(tester, 'Choose ID photo or PDF');
  await _tapFinder(tester, find.byType(CheckboxListTile));
}

Future<void> _verifyPhone(WidgetTester tester) async {
  await _enterCode(tester);
  // Students are asked for their location in a window.
  if (find.text('Allow your location?').evaluate().isNotEmpty) {
    await _tapText(tester, 'Allow location');
  }
  expect(find.byType(AlertDialog), findsNothing);
}

Future<void> _enterCode(
  WidgetTester tester, [
  String number = '9876543210',
]) async {
  await tester.enterText(_field('Mobile number'), number);
  await _tapText(tester, 'Send code');
  await tester.enterText(
    find.byKey(const ValueKey('verification-code')),
    _shownDemoCode(tester),
  );
  await _tapText(tester, 'Verify code');
}

Future<void> _logOut(WidgetTester tester) async {
  // A tap by mistake can be undone.
  await _tapText(tester, 'Log out');
  await _tapText(tester, 'Cancel');
  expect(find.text('Log out'), findsOneWidget);
  await _tapText(tester, 'Log out');
  await _tapText(tester, 'Yes, log out');
  expect(find.text('What would you like to do?'), findsOneWidget);
  expect(find.text('Log out'), findsNothing);
}

/// Goes back to a teacher's first page, where the new number is checked again.
Future<void> _changeCountry(WidgetTester tester, String name) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
  expect(find.text('India (+91)'), findsOneWidget);
  await _chooseCountry(tester, name);
  expect(find.text('Mobile number verified'), findsNothing);
  await tester.enterText(_field('Create a password'), 'safe-password-123');
  await _enterCode(tester);
}

Future<void> _chooseCountry(WidgetTester tester, String name) async {
  final picker = find.byKey(const ValueKey('country-picker'));
  await tester.ensureVisible(picker);
  await tester.pumpAndSettle();
  await tester.tap(picker);
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const ValueKey('search-list')), name);
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(ListTile, name));
  await tester.pumpAndSettle();
}

Future<void> _registerStudent(WidgetTester tester) async {
  await tester.ensureVisible(find.text('I’m here to learn'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('I’m here to learn'));
  await tester.pumpAndSettle();

  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), 'Alex Morgan');
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Read Student Terms and Conditions'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Read Student Terms and Conditions'));
  await tester.pumpAndSettle();
  expect(find.text('Student Terms and Conditions'), findsOneWidget);
  expect(
    find.textContaining('no refund is processed in this preview'),
    findsOneWidget,
  );
  await tester.tap(find.text('Close'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byType(Checkbox).last);
  await tester.pumpAndSettle();
  await tester.tap(find.byType(Checkbox).last);
  await tester.pumpAndSettle();
}
