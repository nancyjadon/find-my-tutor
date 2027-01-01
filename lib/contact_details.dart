/// The message shown when profile text contains a way to contact someone.
const contactDetailsError =
    'Remove phone numbers, emails, and links. Students book you in the app.';

final _emailOrHandle = RegExp(r'\S+@\S+|@\w{2,}');

// Short names such as "B.Com" are degrees, not websites.
final _link = RegExp(
  r'https?://|\bwww\.|\b(wa|t)\.me/|\b[\w-]{3,}\.(com|net|org|co\.in)\b',
  caseSensitive: false,
);

final _yearRange = RegExp(r'\b(19|20)\d{2}\s*(-|–|—|to)\s*(19|20)\d{2}\b');

// Eight or more digits in any script, with the usual phone separators.
final _phoneNumber = RegExp(r'\p{Nd}([\s().-]*\p{Nd}){7,}', unicode: true);

/// Whether [text] seems to contain a phone number, email, link, or handle.
///
/// This catches the usual ways of writing them. It cannot catch numbers that
/// are spelled out in words, or shown in a photo or video.
bool hasContactDetails(String text) =>
    _emailOrHandle.hasMatch(text) ||
    _link.hasMatch(text) ||
    _phoneNumber.hasMatch(text.replaceAll(_yearRange, '|'));
