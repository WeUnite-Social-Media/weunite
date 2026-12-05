import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/images/optimized_image.dart';

/// Builds the player for a video URL. Injectable so widget tests don't need
/// the platform video plugin.
typedef VideoControllerFactory = VideoPlayerController Function(Uri url);

VideoPlayerController _networkController(Uri url) =>
    VideoPlayerController.networkUrl(url);

/// A post's video inside a fixed [width] x [height] box, like the image
/// media, so the feed never jumps.
///
/// Nothing is downloaded until the user taps play: the box shows the
/// Cloudinary poster frame (see [videoPosterUrl]) until then, so a feed full
/// of videos costs as much as a feed of images. The first tap creates the
/// player (`chewie` on top of `video_player`, the mobile counterpart of the
/// web's native `<video controls>`): a centered play/pause button, a seek
/// bar, mute, playback speed and full screen. Tapping the video shows or
/// hides those controls instead of pausing it. The player is disposed with
/// the widget (when the card scrolls away) and pauses when the tab is hidden
/// (`TickerMode` off in the shell's `IndexedStack`), but not while it is
/// itself in full screen, which also hides the feed below it.
class PostVideo extends StatefulWidget {
  const PostVideo({
    required this.url,
    required this.width,
    required this.height,
    VideoControllerFactory? controllerFactory,
    super.key,
  }) : controllerFactory = controllerFactory ?? _networkController;

  final String url;
  final double width;
  final double height;
  final VideoControllerFactory controllerFactory;

  @override
  State<PostVideo> createState() => _PostVideoState();
}

/// Speeds offered in the player's options menu.
const kVideoPlaybackSpeeds = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? _controller;
  ChewieController? _chewie;
  bool _isStarting = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final chewie = _chewie;
    if (!TickerMode.valuesOf(context).enabled &&
        chewie != null &&
        !chewie.isFullScreen) {
      chewie.pause();
    }
  }

  @override
  void dispose() {
    _chewie?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (_isStarting) {
      return;
    }
    setState(() {
      _isStarting = true;
      _failed = false;
    });
    final created = widget.controllerFactory(Uri.parse(widget.url));
    try {
      await created.initialize();
    } catch (_) {
      await created.dispose();
      if (mounted) {
        setState(() {
          _isStarting = false;
          _failed = true;
        });
      }
      return;
    }
    if (!mounted) {
      await created.dispose();
      return;
    }
    setState(() {
      _controller = created;
      _chewie = _buildChewie(created);
      _isStarting = false;
    });
  }

  ChewieController _buildChewie(VideoPlayerController controller) {
    final colors = Theme.of(context).colorScheme;
    return ChewieController(
      videoPlayerController: controller,
      autoPlay: true,
      aspectRatio: controller.value.aspectRatio,
      allowFullScreen: true,
      allowMuting: true,
      allowPlaybackSpeedChanging: true,
      playbackSpeeds: kVideoPlaybackSpeeds,
      // Back to the app's portrait layout after leaving full screen.
      deviceOrientationsAfterFullScreen: const [DeviceOrientation.portraitUp],
      optionsTranslation: OptionsTranslation(
        playbackSpeedButtonText: 'Velocidade',
        subtitlesButtonText: 'Legendas',
        cancelButtonText: 'Cancelar',
      ),
      materialProgressColors: ChewieProgressColors(
        playedColor: colors.primary,
        handleColor: colors.primary,
        bufferedColor: Colors.white38,
        backgroundColor: Colors.white24,
      ),
      errorBuilder: (context, _) => const _Message(
        icon: Icons.error_outline,
        text: 'Nao foi possivel reproduzir o video.',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chewie = _chewie;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ColoredBox(
        color: Colors.black,
        child: chewie == null
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _start,
                child: _Poster(
                  url: widget.url,
                  width: widget.width,
                  isStarting: _isStarting,
                  failed: _failed,
                ),
              )
            : Chewie(controller: chewie),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({
    required this.url,
    required this.width,
    required this.isStarting,
    required this.failed,
  });

  final String url;
  final double width;
  final bool isStarting;
  final bool failed;

  @override
  Widget build(BuildContext context) {
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final poster = videoPosterUrl(url, width: pixels);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (poster != null)
          Image(
            image: resizedNetworkImage(context, poster, logicalWidth: width),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        Center(
          child: isStarting
              ? const CircularProgressIndicator(color: Colors.white)
              : failed
                  ? const _Message(
                      icon: Icons.error_outline,
                      text: 'Nao foi possivel carregar o video. Toque para '
                          'tentar de novo.',
                    )
                  : const _PlayButton(),
        ),
      ],
    );
  }
}

class _PlayButton extends StatelessWidget {
  const _PlayButton();

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Icon(
          Icons.play_arrow_rounded,
          color: Colors.white,
          size: 40,
          semanticLabel: 'Reproduzir video',
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Colors.white, size: 36),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }
}
