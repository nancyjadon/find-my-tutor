import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

const _ink = Color(0xFF262C2B);
const _muted = Color(0xFF5C645F);
const _green = Color(0xFF315D4C);
const _line = Color(0xFFE9E7E0);
const _paper = Color(0xFFF8F7F4);

class BoardStroke {
  BoardStroke(this.color, Offset start) : points = [start];

  final Color color;

  /// Positions from 0 to 1, so a drawing still fits when the screen turns.
  final List<Offset> points;
}

/// The drawing in one classroom. It is kept in memory until the app closes.
class Whiteboard {
  final List<List<BoardStroke>> _history = [];
  List<BoardStroke> strokes = [];

  bool get canUndo => _history.isNotEmpty;

  void start(Color color, Offset point) {
    _history.add(strokes);
    strokes = [...strokes, BoardStroke(color, point)];
  }

  void extend(Offset point) => strokes.last.points.add(point);

  void clear() {
    if (strokes.isEmpty) return;
    _history.add(strokes);
    strokes = [];
  }

  /// Takes back the last line, or brings back a cleared board.
  void undo() {
    if (canUndo) strokes = _history.removeLast();
  }
}

/// A demo of an online lesson: the person's own camera and a whiteboard.
///
/// Nothing leaves the device and nobody else is connected. A real lesson needs
/// a live video service, and a server that lets in only the right two people.
class ClassroomPage extends StatefulWidget {
  const ClassroomPage({
    required this.otherName,
    required this.otherPhoto,
    required this.whiteboard,
    required this.camerasProvider,
    this.onOpenChat,
    super.key,
  });

  final String otherName;
  final Widget otherPhoto;
  final Whiteboard whiteboard;
  final Future<List<CameraDescription>> Function() camerasProvider;
  final VoidCallback? onOpenChat;

  @override
  State<ClassroomPage> createState() => _ClassroomPageState();
}

class _ClassroomPageState extends State<ClassroomPage> {
  static const _colors = [
    ('Black', _ink),
    ('Blue', Color(0xFF1F5FBF)),
    ('Red', Color(0xFFC0392B)),
    ('Green', Color(0xFF2E8B57)),
  ];

  CameraController? _camera;
  bool _isStartingCamera = false;
  String? _cameraError;
  Color _color = _ink;

  Whiteboard get _board => widget.whiteboard;

  @override
  void dispose() {
    final camera = _camera;
    if (camera != null) unawaited(camera.dispose());
    super.dispose();
  }

  Future<void> _toggleCamera() async {
    final current = _camera;
    if (current != null) {
      setState(() => _camera = null);
      await current.dispose();
      return;
    }
    setState(() {
      _isStartingCamera = true;
      _cameraError = null;
    });
    CameraController? camera;
    String? error;
    try {
      final cameras = await widget.camerasProvider();
      if (cameras.isEmpty) {
        error = 'No camera was found on this device.';
      } else {
        camera = CameraController(
          cameras.firstWhere(
            (value) => value.lensDirection == CameraLensDirection.front,
            orElse: () => cameras.first,
          ),
          ResolutionPreset.medium,
          // The demo sends no sound, so it does not ask for the microphone.
          enableAudio: false,
        );
        await camera.initialize();
      }
    } on CameraException catch (exception) {
      error = exception.code.startsWith('CameraAccess') ||
              exception.code == 'CameraPermissionsError'
          ? 'Camera access is blocked. Allow the camera for Find My Tutor in your browser or device settings, then try again.'
          : 'The camera could not start. Close other apps that use it, then try again.';
      if (camera != null) unawaited(camera.dispose());
      camera = null;
    }
    if (!mounted) {
      if (camera != null) unawaited(camera.dispose());
      return;
    }
    setState(() {
      _camera = camera;
      _cameraError = error;
      _isStartingCamera = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _ink,
        titleTextStyle: const TextStyle(
          color: _ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
        title: const Text('Online classroom'),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildNotice(),
                          _buildPeople(),
                          if (_cameraError case final String error)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                              child: Text(
                                error,
                                style: const TextStyle(
                                  color: Color(0xFFB0462F),
                                  fontSize: 13,
                                  height: 1.4,
                                ),
                              ),
                            ),
                          _buildBoardTools(),
                          SizedBox(
                            // Fills the screen, but stays usable on a small one.
                            height: math.max(260, constraints.maxHeight - 290),
                            child: _buildBoard(),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                _buildControls(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNotice() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      color: const Color(0xFFFBF4E8),
      child: const Text(
        'Demo classroom: nobody else is connected and nothing is recorded or sent. If you are under 18, keep a parent or guardian nearby during lessons.',
        style: TextStyle(color: _ink, fontSize: 12, height: 1.45),
      ),
    );
  }

  Widget _buildPeople() {
    final camera = _camera;
    return Padding(
      padding: const EdgeInsets.all(12),
      child: SizedBox(
        height: 140,
        child: Row(
          children: [
            Expanded(
              child: _personTile(
                label: widget.otherName,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    widget.otherPhoto,
                    const SizedBox(height: 8),
                    const Text(
                      'Not connected',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _personTile(
                label: 'You',
                isVideo: camera != null,
                child: camera != null
                    ? Center(
                        child: AspectRatio(
                          aspectRatio: camera.value.aspectRatio,
                          child: CameraPreview(camera),
                        ),
                      )
                    : Center(
                        child: _isStartingCamera
                            ? const CircularProgressIndicator()
                            : const Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.videocam_off_outlined,
                                    color: _muted,
                                  ),
                                  SizedBox(height: 8),
                                  Text(
                                    'Your camera is off',
                                    textAlign: TextAlign.center,
                                    style:
                                        TextStyle(color: _muted, fontSize: 12),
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

  Widget _personTile({
    required String label,
    required Widget child,
    bool isVideo = false,
  }) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: const Color(0xFFEAF1E9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: isVideo
                  ? child
                  : FittedBox(fit: BoxFit.scaleDown, child: child),
            ),
          ),
          Container(
            color: Colors.white70,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: _ink,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoardTools() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          for (final (name, color) in _colors)
            IconButton(
              tooltip: '$name pen',
              isSelected: _color == color,
              constraints: const BoxConstraints(minWidth: 42, minHeight: 42),
              padding: EdgeInsets.zero,
              onPressed: () => setState(() => _color = color),
              icon: CircleAvatar(radius: 10, backgroundColor: color),
              selectedIcon: CircleAvatar(
                radius: 14,
                backgroundColor: color,
                child: const Icon(Icons.edit, color: Colors.white, size: 15),
              ),
            ),
          const Spacer(),
          IconButton(
            tooltip: 'Undo',
            onPressed: _board.canUndo ? () => setState(_board.undo) : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: 'Clear the whiteboard',
            onPressed:
                _board.strokes.isEmpty ? null : () => setState(_board.clear),
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard() {
    return Container(
      key: const ValueKey('whiteboard'),
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _line),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          Offset scaled(Offset position) =>
              Offset(position.dx / size.width, position.dy / size.height);
          return Semantics(
            label: 'Whiteboard. Draw with a finger or the mouse.',
            child: RawGestureDetector(
              behavior: HitTestBehavior.opaque,
              gestures: {
                _DrawRecognizer:
                    GestureRecognizerFactoryWithHandlers<_DrawRecognizer>(
                  _DrawRecognizer.new,
                  (recognizer) => recognizer
                    ..onStart = (details) {
                      setState(
                        () => _board.start(
                          _color,
                          scaled(details.localPosition),
                        ),
                      );
                    }
                    ..onUpdate = (details) {
                      setState(
                        () => _board.extend(scaled(details.localPosition)),
                      );
                    },
                ),
              },
              child: CustomPaint(
                size: size,
                painter: _BoardPainter(_board.strokes),
                child: _board.strokes.isEmpty
                    ? const Center(
                        child: Text(
                          'Whiteboard: draw or write here',
                          style: TextStyle(color: _muted, fontSize: 14),
                        ),
                      )
                    : null,
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildControls() {
    final isCameraOn = _camera != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: _line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            onPressed: _isStartingCamera ? null : _toggleCamera,
            icon: Icon(
              isCameraOn ? Icons.videocam_off_outlined : Icons.videocam,
              size: 18,
            ),
            label: Text(isCameraOn ? 'Turn camera off' : 'Turn camera on'),
          ),
          if (widget.onOpenChat != null)
            OutlinedButton.icon(
              onPressed: widget.onOpenChat,
              icon: const Icon(Icons.forum_outlined, size: 18),
              label: const Text('Chat'),
            ),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: _green),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Leave class'),
          ),
        ],
      ),
    );
  }
}

/// Takes a touch on the board at once, so that drawing never scrolls the page.
class _DrawRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter(this.strokes);

  final List<BoardStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final stroke in strokes) {
      final paint = Paint()
        ..color = stroke.color
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      final points = [
        for (final point in stroke.points)
          Offset(point.dx * size.width, point.dy * size.height),
      ];
      if (points.length == 1) points.add(points.single);
      canvas.drawPath(Path()..addPolygon(points, false), paint);
    }
  }

  // Lines grow in place while drawing, so there is no cheap way to compare.
  @override
  bool shouldRepaint(_BoardPainter oldDelegate) => true;
}
