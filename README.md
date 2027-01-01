# Find My Tutor

Flutter/Dart app targeting Android, iOS, and web.

## Run the live web preview

The Flutter SDK is installed at `C:\src\flutter` in this environment. From
PowerShell:

```powershell
Set-Location C:\Users\Nancy\Desktop\Totor
& 'C:\src\flutter\bin\flutter.bat' pub get
& 'C:\src\flutter\bin\flutter.bat' run -d web-server --web-hostname 127.0.0.1 --web-port 8766 --dart-define-from-file=supabase_config.json
```

Open `http://127.0.0.1:8766`. Saving Dart files while the run command is active
triggers Flutter hot reload.

## Save profiles in Supabase

1. Create a free project at supabase.com. Choose the Mumbai region; it cannot be
   changed later.
2. In the SQL Editor, run all of `supabase/schema.sql`.
3. In the Authentication settings, turn on anonymous sign-ins.
4. Put the project URL and the **publishable** key in `supabase_config.json`.
   Never put a secret or service_role key there: the app refuses to start with one.
5. Run or build with `--dart-define-from-file=supabase_config.json`.

While both values are empty, nothing is saved online and the app works as a
preview. With them, registering saves:

- Teachers: the profile with area and city in `teachers`, and mobile
  number apart in
  `teacher_contacts`, which only that teacher and the project's owner can read.
  A student gets the mobile number after the demo fee is paid (see
  below). Teachers must give an area and a location. The areas to
  choose from are in `lib/city_areas.dart`; people can type one that is missing.
- Students: name, mobile number, country, and approximate location in `students`,
  which only that student and the project's owner can read.

Locations are rounded to about 1 km. New and changed teacher profiles are
`pending`. Students see a teacher only after the owner sets `status` to
`approved` in the Table Editor.

When a student taps Book on a real teacher, `demo_payments` gets a `selected` row with the
student, the teacher, and online or offline. Paying makes it `pending`. Sample teachers
are not in the database, so choosing them saves nothing. The payment in the app is
simulated, so it does not unlock a real number. Set the row's `status` to `paid`
in the Table Editor once the money has arrived; the student then sees that
teacher's mobile number. Later the payment provider should do this from a server,
never the app. `refunded` locks the number again.

Not saved yet: passwords, photos, videos, documents, IDs, and chats.
Each device has its own user without a password. Log in opens the last account
saved on that device, after a code to its number, and never one from another
device. A new number on a device gets a new account. Mobile numbers are not verified until real text messages are
connected. Free projects pause after a week without use.

## Current preview

The app is for every kind of teacher and learner, from young children to senior
citizens. On the front page, people choose to learn or teach, and see the types of
subjects. Registration is short. Students fill in one page with their name
and mobile number, pay no registration fee, allow their location in a window,
and then see the teachers. Teachers have four: account with the
mobile number, teaching, photo, video and ID, and payment. Teachers can add a text about themselves,
achievements, and more preferences after registering. A password is
collected only for teacher accounts, and is not used yet. The first page of both
roles has Sign up and Log in. Log in on the front page finds either kind of account.
People can register from any country or region in `lib/countries.dart`, which
sets the calling code, the nearest-city list, and the currency of a teacher's
monthly fee. On the first page, students and teachers must verify
their mobile number with a 6-digit code, which they enter in a pop-up window.
On their third page, teachers add an ID proof: Aadhaar with the first 8 digits hidden, or
another government ID. Students are not asked for one. The preview does not
upload, save, or check it. After it, teachers see the registration payment, which is simulated. The preview sends no text messages: it shows a
demo code on screen, which does not prove that the number belongs to the user.
Before launch, replace `DemoPhoneVerifier` in `lib/phone_verifier.dart` with one
that sends and checks codes on a server through an SMS provider.
The registration form is saved on the user's device as they type. In a browser it comes back
after a reload, once they choose the same role on the front page, for up to 30 days or until they clear it.
The phone app starts with an empty form after the user closes it, and restores the
form only if the phone closed the app by itself to free memory. Passwords,
verification codes, exact coordinates, and uploaded files are never saved.
Role-specific preview terms are presented for acceptance; they are draft text
and should be reviewed and replaced with official terms before public launch.

Teachers of any kind can join: school subjects, languages, music, art, dance,
coding, physical education, exams, and more. The types and their subjects are
listed in `lib/subjects.dart`. People tap subjects or type their own, and
students can browse teachers by type. Typed subjects that are not in the list
appear under "More skills".

Teacher onboarding includes a video of up to 1 minute, selected from the device or recorded with
the camera, PDF documents, a passport-size photo, subject preferences, preferred
teaching languages (a searchable list), teaching preferences (place, class size, times, extra help), selectable classes for school subjects (other teachers get classes that match their subjects), an
expected monthly fee, and current location. Students can select a nearby search
radius (20 km by default) or include teachers at any distance. Results show the nearest or the most
experienced teachers first. Experience is what teachers enter themselves. Exact
coordinates are not displayed to other users. Sample profiles and teachers
registered in the current preview session appear on the student dashboard.

Use `sample_data\demo_teacher_verification.pdf` and
`sample_data\demo_teacher_photo.png` to test the upload fields. Both are
fictional demo assets; the PDF is not a real identity or teaching credential.

Students can open a teacher's basic profile and play the introductory video
inside the app. Emails, documents, and the video's file name are never part of
what students see. They see the area and city, but the mobile number
appears only after the demo fee is paid; sample teachers have none. `lib/contact_details.dart` stops teachers from
typing phone numbers, emails, or links into their profile text. It cannot check
photos or videos, or numbers written in words, so those need review before a
profile goes public.

Chat with a teacher opens only after the student pays the ₹99 demo fee for that
teacher (simulated here). Students then use the teacher's profile, or Messages on
the dashboard. This chat (`lib/chat.dart`) is a demo: messages stay
in memory, nobody receives them, and the same person can write for both sides.
Phone numbers, emails, and links are blocked. Before launch it needs a server,
the same checks on that server, and a way to report or block someone.

Teachers give demo lessons online, offline (in person), or both, and students pick
one when they book. Teachers who choose Online classes or an online demo get a classroom
(`lib/classroom.dart`), which opens with the chat after the demo fee. It is a
demo: it shows only your own camera and a whiteboard, and sends nothing. Real
lessons need a live video service and a server.

Students can choose a teacher and simulate the ₹99 demo fee. It is paid to the
app, and counts towards the first monthly fee. This is a
prototype only: no real payment is processed. Teachers enter an expected
monthly fee, which students can see on their profiles; the monthly fee is
informational and is not collected by this preview. Selected files
are not uploaded to a server. Without Supabase, teacher profiles are shared only
within the current app session and reset when the app reloads. Location access is requested only when the user taps Allow location
in a window. If it is blocked or unavailable, users can choose their nearest city from a
list instead, and distances are then measured from that city's centre. Students
are asked in a window after their mobile number is verified; teachers are asked
after their teaching page. People can type to search the city list. The planned registration fee, for teachers only, is ₹99 for the first 999
teachers, and ₹199 after that; a backend must track eligibility and a
payment provider must be connected before any fee can be collected.

Sample teacher profiles display clearly labeled example ratings and feedback.
New teacher profiles start unrated; student reviews are not collected or saved
by this prototype.

## Store builds

Android builds require the Android SDK and store signing setup:

```powershell
& 'C:\src\flutter\bin\flutter.bat' build appbundle
```

Build the hosted web app with `flutter build web`. Run `flutter build ipa` on
macOS with Xcode for an App Store build. Store submissions require developer
accounts and must pass the store review process.
