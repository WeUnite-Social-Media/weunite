import 'package:flutter/material.dart';

import '../../../../core/images/optimized_image.dart';

/// Most a profile photo or banner can be zoomed in the viewer.
const kProfileImageMaxZoom = 4.0;

/// Zoom applied by a double tap on the viewer.
const _kDoubleTapZoom = 2.5;

/// Opens a profile's photo or banner full screen: black backdrop, pinch or
/// double-tap zoom, the kind of image on top ([title]) and whose it is
/// ([name], [username]) at the bottom. Closes with the X, the back button or
/// a tap outside the image.
Future<void> showProfileImageViewer(
  BuildContext context, {
  required String imageUrl,
  required String title,
  required String name,
  required String username,
}) {
  return showGeneralDialog<void>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Fechar',
    barrierColor: Colors.black,
    transitionDuration: const Duration(milliseconds: 200),
    transitionBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
    pageBuilder: (context, _, __) => ProfileImageViewer(
      imageUrl: imageUrl,
      title: title,
      name: name,
      username: username,
    ),
  );
}

class ProfileImageViewer extends StatefulWidget {
  const ProfileImageViewer({
    required this.imageUrl,
    required this.title,
    required this.name,
    required this.username,
    super.key,
  });

  final String imageUrl;
  final String title;
  final String name;
  final String username;

  @override
  State<ProfileImageViewer> createState() => _ProfileImageViewerState();
}

class _ProfileImageViewerState extends State<ProfileImageViewer>
    with SingleTickerProviderStateMixin {
  final _transform = TransformationController();
  late final AnimationController _zoomAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  )..addListener(
      () => _transform.value = _zoomTween!.evaluate(_zoomAnimation),
    );
  Matrix4Tween? _zoomTween;
  TapDownDetails? _doubleTapDown;

  @override
  void dispose() {
    _zoomAnimation.dispose();
    _transform.dispose();
    super.dispose();
  }

  /// Double tap zooms into the tapped point, or back out when zoomed.
  void _onDoubleTap() {
    final zoomedIn = _transform.value.getMaxScaleOnAxis() > 1.01;
    final Matrix4 target;
    if (zoomedIn) {
      target = Matrix4.identity();
    } else {
      final point = _doubleTapDown?.localPosition ?? Offset.zero;
      target = Matrix4.identity()
        ..translateByDouble(
          -point.dx * (_kDoubleTapZoom - 1),
          -point.dy * (_kDoubleTapZoom - 1),
          0,
          1,
        )
        ..scaleByDouble(_kDoubleTapZoom, _kDoubleTapZoom, 1, 1);
    }
    _zoomTween = Matrix4Tween(begin: _transform.value, end: target);
    _zoomAnimation.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: Colors.black,
      child: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onDoubleTapDown: (details) => _doubleTapDown = details,
                onDoubleTap: _onDoubleTap,
                child: InteractiveViewer(
                  transformationController: _transform,
                  maxScale: kProfileImageMaxZoom,
                  child: Center(
                    child: Image(
                      // Decoded at twice the screen width so zooming in stays
                      // sharp without loading the full upload.
                      image: resizedNetworkImage(
                        context,
                        widget.imageUrl,
                        logicalWidth: size.width * 2,
                      ),
                      fit: BoxFit.contain,
                      loadingBuilder: (context, child, progress) =>
                          progress == null
                              ? child
                              : const CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                      errorBuilder: (context, _, __) => const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.broken_image_outlined,
                            color: Colors.white70,
                            size: 48,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Nao foi possivel carregar a imagem.',
                            style: TextStyle(color: Colors.white70),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _Scrim(
                begin: Alignment.topCenter,
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Fechar',
                      color: Colors.white,
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      widget.title,
                      style:
                          textTheme.titleMedium?.copyWith(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _Scrim(
                begin: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.name,
                        style: textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '@${widget.username}',
                        style: textTheme.bodyMedium?.copyWith(
                          color: Colors.white70,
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
}

/// Gradient behind the overlay text so it stays readable over any image.
class _Scrim extends StatelessWidget {
  const _Scrim({required this.begin, required this.child});

  final Alignment begin;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: begin,
          end: -begin,
          colors: const [Colors.black54, Colors.transparent],
        ),
      ),
      child: child,
    );
  }
}
