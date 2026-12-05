import 'package:flutter/material.dart';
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
/// of videos costs as much as a feed of images. The player is created on the
/// first tap and disposed with the widget (when the card scrolls away), and
/// it pauses when the tab is hidden (`TickerMode` off in the shell's
/// `IndexedStack`).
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

class _PostVideoState extends State<PostVideo> {
  VideoPlayerController? _controller;
  bool _isStarting = false;
  bool _failed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!TickerMode.valuesOf(context).enabled) {
      _controller?.pause();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    final controller = _controller;
    if (controller != null) {
      final value = controller.value;
      if (value.isPlaying) {
        await controller.pause();
      } else {
        if (value.position >= value.duration) {
          await controller.seekTo(Duration.zero);
        }
        await controller.play();
      }
      return;
    }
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
      _isStarting = false;
    });
    await created.play();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: ColoredBox(
        color: Colors.black,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _onTap,
          child: controller == null
              ? _Poster(
                  url: widget.url,
                  width: widget.width,
                  isStarting: _isStarting,
                  failed: _failed,
                )
              : _Player(controller: controller),
        ),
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

class _Player extends StatelessWidget {
  const _Player({required this.controller});

  final VideoPlayerController controller;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: value.aspectRatio,
                child: VideoPlayer(controller),
              ),
            ),
            if (!value.isPlaying) const Center(child: _PlayButton()),
            Align(
              alignment: Alignment.bottomCenter,
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                padding: const EdgeInsets.only(top: 8),
              ),
            ),
          ],
        );
      },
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
