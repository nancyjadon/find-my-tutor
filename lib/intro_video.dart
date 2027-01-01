import 'dart:async';
import 'dart:io' show File;

import 'package:camera/camera.dart' show XFile;
import 'package:file_picker/file_picker.dart' show PlatformFile;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

/// A teacher's introductory video, chosen or recorded on this device.
class IntroVideo {
  const IntroVideo({
    required this.name,
    required this.size,
    required this.location,
  });

  factory IntroVideo.fromPicked(PlatformFile file) => IntroVideo(
        name: file.name,
        size: file.size,
        // Browsers give the file's content instead of a path.
        location: kIsWeb
            ? XFile.fromData(
                file.bytes!,
                name: file.name,
                mimeType: _mimeTypes[file.extension?.toLowerCase()],
              ).path
            : file.path!,
      );

  static const _mimeTypes = {
    'mp4': 'video/mp4',
    'm4v': 'video/mp4',
    'mov': 'video/quicktime',
    'webm': 'video/webm',
  };

  /// The file name. It is never shown to students, as it could be personal.
  final String name;
  final int size;

  /// A file path, or a temporary browser address on the web.
  final String location;

  /// The longest introductory video a teacher can use.
  static const maxLength = Duration(minutes: 1);

  /// Why this video cannot be used, or null if it is short enough.
  Future<String?> findLengthProblem() async {
    final controller = _controllerFor(this);
    var length = Duration.zero;
    try {
      await controller.initialize().timeout(const Duration(seconds: 20));
      length = controller.value.duration;
    } catch (_) {
      // Devices fail in different ways for a video they cannot read.
    } finally {
      unawaited(controller.dispose());
    }
    if (length <= Duration.zero) {
      return 'The length of this video could not be checked. Choose an MP4 video, or record one here.';
    }
    // Cameras often save a fraction of a second more than they show.
    return length > maxLength + const Duration(seconds: 1)
        ? 'This video is longer than 1 minute. Choose a shorter one.'
        : null;
  }
}

VideoPlayerController _controllerFor(IntroVideo video) => kIsWeb
    ? VideoPlayerController.networkUrl(Uri.parse(video.location))
    : VideoPlayerController.file(File(video.location));

/// Plays [video] inside the app. It starts only when the user taps play.
class IntroVideoPlayer extends StatefulWidget {
  const IntroVideoPlayer({required this.video, super.key});

  final IntroVideo video;

  @override
  State<IntroVideoPlayer> createState() => _IntroVideoPlayerState();
}

class _IntroVideoPlayerState extends State<IntroVideoPlayer> {
  late final VideoPlayerController _controller = _controllerFor(widget.video);
  bool _hasFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _controller.initialize();
      if (mounted) setState(() {});
    } catch (_) {
      // Devices fail in different ways for a video they cannot read.
      if (mounted) setState(() => _hasFailed = true);
    }
  }

  @override
  void dispose() {
    unawaited(_controller.dispose());
    super.dispose();
  }

  static String _clock(Duration time) =>
      '${time.inMinutes}:${(time.inSeconds % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: const Color(0xFF16241E),
        child: ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) {
            if (_hasFailed || value.hasError) {
              return const _VideoMessage(
                'This video cannot be played on this device.',
              );
            }
            if (!value.isInitialized) {
              return const SizedBox(
                height: 200,
                child: Center(
                  child: CircularProgressIndicator(color: Colors.white),
                ),
              );
            }
            return _buildPlayer(value);
          },
        ),
      ),
    );
  }

  Widget _buildPlayer(VideoPlayerValue value) {
    // Videos recorded in some browsers do not say how long they are.
    final hasLength = value.duration > Duration.zero;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 380),
          child: Center(
            heightFactor: 1,
            child: AspectRatio(
              aspectRatio: value.aspectRatio,
              child: VideoPlayer(_controller),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 14, 4),
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('intro-video-play'),
                tooltip: value.isPlaying ? 'Pause video' : 'Play video',
                color: Colors.white,
                iconSize: 30,
                onPressed:
                    value.isPlaying ? _controller.pause : _controller.play,
                icon: Icon(
                  value.isPlaying
                      ? Icons.pause_circle_filled
                      : Icons.play_circle_fill,
                ),
              ),
              Expanded(
                child: hasLength
                    ? VideoProgressIndicator(
                        _controller,
                        allowScrubbing: true,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        colors: const VideoProgressColors(
                          playedColor: Color(0xFFE58C5B),
                          bufferedColor: Color(0x66FFFFFF),
                          backgroundColor: Color(0x33FFFFFF),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              const SizedBox(width: 10),
              Text(
                hasLength
                    ? '${_clock(value.position)} / ${_clock(value.duration)}'
                    : _clock(value.position),
                style: const TextStyle(color: Colors.white, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Shown in place of the player when there is nothing to play.
class IntroVideoPlaceholder extends StatelessWidget {
  const IntroVideoPlaceholder({super.key});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: const ColoredBox(
          color: Color(0xFF16241E),
          child: _VideoMessage('Sample teachers have no video to play.'),
        ),
      );
}

class _VideoMessage extends StatelessWidget {
  const _VideoMessage(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 160),
        child: Center(
          heightFactor: 1,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.videocam_off_outlined,
                  color: Colors.white70,
                  size: 30,
                ),
                const SizedBox(height: 10),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
}
