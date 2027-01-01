import 'package:material_ui/material_ui.dart';

import 'contact_details.dart';

const _ink = Color(0xFF262C2B);
const _muted = Color(0xFF5C645F);
const _green = Color(0xFF315D4C);
const _line = Color(0xFFE9E7E0);
const _paper = Color(0xFFF8F7F4);

class ChatMessage {
  const ChatMessage({
    required this.text,
    required this.isFromTeacher,
    required this.sentAt,
  });

  final String text;
  final bool isFromTeacher;
  final DateTime sentAt;
}

/// The messages between the student and one teacher.
///
/// This demo keeps them in memory only: nothing is sent to anyone, and they are
/// gone when the app closes. A real chat needs a server that also repeats the
/// checks in [problemWith], because an app on a phone can be changed.
class ChatConversation {
  ChatConversation({
    required this.teacherName,
    required this.studentName,
    required this.teacherPhoto,
  });

  static const maxLength = 500;

  final String teacherName;
  final String studentName;
  final Widget teacherPhoto;
  final List<ChatMessage> messages = [];

  /// Why [text] cannot be sent, or null if it can.
  String? problemWith(String text, {required bool isFromTeacher}) {
    // A number can also be split over two messages in a row.
    final previous = messages.lastOrNull;
    final withPrevious =
        previous != null && previous.isFromTeacher == isFromTeacher
            ? '${previous.text} $text'
            : text;
    return hasContactDetails(text) || hasContactDetails(withPrevious)
        ? 'Phone numbers, emails, and links cannot be sent. Please arrange everything in the app.'
        : null;
  }

  void add(String text, {required bool isFromTeacher}) => messages.add(
        ChatMessage(
          text: text,
          isFromTeacher: isFromTeacher,
          sentAt: DateTime.now(),
        ),
      );
}

/// Lists the student's conversations, newest first.
class ChatListPage extends StatefulWidget {
  const ChatListPage({required this.conversations, super.key});

  final List<ChatConversation> conversations;

  @override
  State<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends State<ChatListPage> {
  @override
  Widget build(BuildContext context) {
    final conversations = [
      for (final conversation in widget.conversations)
        if (conversation.messages.isNotEmpty) conversation,
    ]..sort(
        (first, second) =>
            second.messages.last.sentAt.compareTo(first.messages.last.sentAt),
      );
    return _ChatScaffold(
      title: const Text('Messages'),
      body: conversations.isEmpty
          ? const _EmptyChat(
              title: 'No messages yet',
              body:
                  'Chat opens after you pay the ₹99 demo fee for a teacher. Then open the teacher profile and tap Message teacher.',
            )
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: conversations.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final conversation = conversations[index];
                final last = conversation.messages.last;
                return ListTile(
                  tileColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    side: const BorderSide(color: _line),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  leading: conversation.teacherPhoto,
                  title: Text(
                    conversation.teacherName,
                    style: const TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    last.isFromTeacher ? last.text : 'You: ${last.text}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted),
                  ),
                  trailing: const Icon(Icons.chevron_right, color: _muted),
                  onTap: () async {
                    await Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => ChatPage(conversation: conversation),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                );
              },
            ),
    );
  }
}

/// One conversation. In this demo the same person can write for both sides.
class ChatPage extends StatefulWidget {
  const ChatPage({required this.conversation, super.key});

  final ChatConversation conversation;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  static const _studentSuggestions = [
    'Which days are you free?',
    'Can we start with a demo lesson?',
    'What should I bring to the first lesson?',
  ];
  static const _teacherSuggestions = [
    'Which day suits you best?',
    'What would you like to learn first?',
    'Yes, that time works for me.',
  ];

  final _textController = TextEditingController();
  final _textFocus = FocusNode();
  bool _isTeacher = false;
  String? _error;

  ChatConversation get _conversation => widget.conversation;

  @override
  void dispose() {
    _textController.dispose();
    _textFocus.dispose();
    super.dispose();
  }

  void _send(String value) {
    final text = value.trim();
    if (text.isEmpty) return;
    final problem = _conversation.problemWith(text, isFromTeacher: _isTeacher);
    setState(() {
      _error = problem;
      if (problem != null) return;
      _conversation.add(text, isFromTeacher: _isTeacher);
      _textController.clear();
    });
    _textFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final messages = _conversation.messages;
    return _ChatScaffold(
      title: Row(
        children: [
          if (!_isTeacher) ...[
            _conversation.teacherPhoto,
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Text(
              _isTeacher
                  ? _conversation.studentName
                  : _conversation.teacherName,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildDemoNotice(),
          Expanded(
            child: messages.isEmpty
                ? const _EmptyChat(
                    title: 'Say hello',
                    body:
                        'Ask about lessons and agree on a day and time. If you are under 18, ask a parent or guardian to join you.',
                  )
                : ListView.builder(
                    // Reversed, so the newest message is always in view.
                    reverse: true,
                    padding: const EdgeInsets.all(16),
                    itemCount: messages.length,
                    itemBuilder: (context, index) => _buildMessage(
                      messages[messages.length - 1 - index],
                    ),
                  ),
          ),
          _buildComposer(),
        ],
      ),
    );
  }

  Widget _buildDemoNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      color: const Color(0xFFFBF4E8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Demo chat: messages stay on this device and nobody receives them. Switch sides to try both.',
            style: TextStyle(color: _ink, fontSize: 12, height: 1.45),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final isTeacher in [false, true])
                ChoiceChip(
                  label:
                      Text(isTeacher ? 'Write as teacher' : 'Write as student'),
                  selected: _isTeacher == isTeacher,
                  showCheckmark: false,
                  selectedColor: _green,
                  labelStyle: TextStyle(
                    color: _isTeacher == isTeacher ? Colors.white : _ink,
                    fontSize: 13,
                  ),
                  onSelected: (_) => setState(() {
                    _isTeacher = isTeacher;
                    _error = null;
                  }),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMessage(ChatMessage message) {
    final isMine = message.isFromTeacher == _isTeacher;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        margin: EdgeInsets.only(
          bottom: 10,
          left: isMine ? 40 : 0,
          right: isMine ? 0 : 40,
        ),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
        decoration: BoxDecoration(
          color: isMine ? _green : Colors.white,
          border: isMine ? null : Border.all(color: _line),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              message.text,
              style: TextStyle(
                color: isMine ? Colors.white : _ink,
                fontSize: 15,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              TimeOfDay.fromDateTime(message.sentAt).format(context),
              style: TextStyle(
                color: isMine ? const Color(0xFFDCEAE2) : _muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildComposer() {
    final suggestions = _isTeacher ? _teacherSuggestions : _studentSuggestions;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final suggestion in suggestions)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(suggestion),
                      labelStyle: const TextStyle(color: _green, fontSize: 13),
                      onPressed: () => _send(suggestion),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  key: const ValueKey('chat-text'),
                  controller: _textController,
                  focusNode: _textFocus,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: ChatConversation.maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.send,
                  keyboardType: TextInputType.text,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  // Keeps the keyboard open after sending.
                  onEditingComplete: () {},
                  onSubmitted: _send,
                  decoration: InputDecoration(
                    hintText: 'Write a message',
                    counterText: '',
                    errorText: _error,
                    errorMaxLines: 3,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                key: const ValueKey('chat-send'),
                tooltip: 'Send message',
                style: IconButton.styleFrom(
                  backgroundColor: _green,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.square(48),
                ),
                onPressed: () => _send(_textController.text),
                icon: const Icon(Icons.send, size: 20),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ChatScaffold extends StatelessWidget {
  const _ChatScaffold({required this.title, required this.body});

  final Widget title;
  final Widget body;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _paper,
        appBar: AppBar(
          backgroundColor: Colors.white,
          foregroundColor: _ink,
          titleTextStyle: const TextStyle(
            color: _ink,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
          title: title,
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: body,
            ),
          ),
        ),
      );
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              const Icon(Icons.forum_outlined, color: _green, size: 38),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(color: _muted, fontSize: 14, height: 1.5),
              ),
            ],
          ),
        ),
      );
}
