import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/images/optimized_image.dart';
import '../../domain/entities/post.dart';
import '../../domain/post_events.dart';
import '../../domain/post_media.dart';
import '../../domain/repositories/feed_repository.dart';
import '../cubit/create_post_cubit.dart';

/// The API rejects multipart requests above 10 MB
/// (`spring.servlet.multipart.max-file-size`), images and videos alike.
const kMaxPostMediaBytes = 10 * 1024 * 1024;

/// Longest video the gallery picker offers to return. Only a hint: Android's
/// photo picker ignores it, so [kMaxPostMediaBytes] is the real limit.
const kMaxPostVideoDuration = Duration(minutes: 1);

/// Opens [CreatePostSheet], re-providing what the modal route needs (modal
/// routes are not descendants of the session-scoped providers). Given
/// [editing], the sheet edits that post instead of creating one.
Future<void> showCreatePostSheet(BuildContext context, {Post? editing}) {
  final repository = context.read<FeedRepository>();
  final events = context.read<PostEvents>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => RepositoryProvider.value(
      value: events,
      child: BlocProvider(
        create: (_) => CreatePostCubit(repository, editing: editing),
        child: const CreatePostSheet(),
      ),
    ),
  );
}

class CreatePostSheet extends StatefulWidget {
  const CreatePostSheet({super.key, this.imagePicker});

  /// Injectable for widget tests; defaults to the platform picker.
  final ImagePicker? imagePicker;

  @override
  State<CreatePostSheet> createState() => _CreatePostSheetState();
}

class _CreatePostSheetState extends State<CreatePostSheet> {
  late final _controller = TextEditingController(
    text: context.read<CreatePostCubit>().state.editing?.content ?? '',
  );
  late final ImagePicker _picker = widget.imagePicker ?? ImagePicker();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<CreatePostCubit, CreatePostState>(
      listenWhen: (previous, current) =>
          !previous.isSuccess && current.isSuccess,
      listener: (context, state) {
        final events = context.read<PostEvents>();
        final saved = state.savedPost;
        if (saved != null) {
          events.postUpdated(saved);
        } else {
          events.postCreated();
        }
        Navigator.of(context).pop();
      },
      child: BlocBuilder<CreatePostCubit, CreatePostState>(
        builder: (context, state) {
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    state.isEditing ? 'Editar publicacao' : 'Criar publicacao',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _controller,
                    minLines: 4,
                    maxLines: 8,
                    maxLength: kMaxPostTextLength,
                    enabled: !state.isSubmitting,
                    decoration: const InputDecoration(
                      hintText: 'Escreva uma legenda...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (state.mediaPath != null)
                    _MediaPreview(
                      path: state.mediaPath!,
                      isVideo: state.hasVideo,
                      onRemove: state.isSubmitting
                          ? null
                          : context.read<CreatePostCubit>().removeMedia,
                    ),
                  if (state.mediaPath == null &&
                      state.editing?.mediaUrl != null) ...[
                    _CurrentMediaPreview(post: state.editing!),
                    const SizedBox(height: 8),
                  ],
                  if (state.mediaPath != null) const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: state.isSubmitting
                              ? null
                              : () => _pickImage(context),
                          icon: const Icon(Icons.image_outlined),
                          label: Text(
                            state.mediaPath != null && !state.hasVideo
                                ? 'Trocar imagem'
                                : 'Imagem',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: state.isSubmitting
                              ? null
                              : () => _pickVideo(context),
                          icon: const Icon(Icons.videocam_outlined),
                          label: Text(
                            state.hasVideo ? 'Trocar video' : 'Video',
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (state.errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      state.errorMessage!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  ElevatedButton(
                    onPressed:
                        state.isSubmitting ? null : () => _submit(context),
                    child: state.isSubmitting
                        ? const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(state.isEditing ? 'Salvar' : 'Publicar'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _pickImage(BuildContext context) async {
    final cubit = context.read<CreatePostCubit>();
    final XFile? file;
    try {
      file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
    } on PlatformException {
      cubit.reportError('Nao foi possivel abrir a galeria.');
      return;
    }
    if (file == null) {
      return;
    }
    if (await file.length() > kMaxPostMediaBytes) {
      cubit.reportError('A imagem deve ter no maximo 10 MB.');
      return;
    }
    cubit.selectMedia(file.path);
  }

  Future<void> _pickVideo(BuildContext context) async {
    final cubit = context.read<CreatePostCubit>();
    final XFile? file;
    try {
      file = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: kMaxPostVideoDuration,
      );
    } on PlatformException {
      cubit.reportError('Nao foi possivel abrir a galeria.');
      return;
    }
    if (file == null) {
      return;
    }
    if (!isVideoFile(file.path)) {
      cubit.reportError('Formato de video nao suportado.');
      return;
    }
    if (await file.length() > kMaxPostMediaBytes) {
      cubit.reportError(
        'O video deve ter no maximo 10 MB. Tente um video mais curto.',
      );
      return;
    }
    cubit.selectMedia(file.path);
  }

  void _submit(BuildContext context) {
    final cubit = context.read<CreatePostCubit>();
    cubit.submit(content: _controller.text.trim());
  }
}

class _MediaPreview extends StatelessWidget {
  const _MediaPreview({
    required this.path,
    required this.isVideo,
    required this.onRemove,
  });

  final String path;
  final bool isVideo;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240),
            child: isVideo
                ? _VideoFileTile(path: path)
                : Image.file(
                    File(path),
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
          ),
        ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton.filledTonal(
            tooltip: isVideo ? 'Remover video' : 'Remover imagem',
            onPressed: onRemove,
            icon: const Icon(Icons.close),
          ),
        ),
      ],
    );
  }
}

/// Placeholder for a picked video: no thumbnail is decoded on the device
/// (that would need a native plugin), just the file name.
class _VideoFileTile extends StatelessWidget {
  const _VideoFileTile({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) {
    final name = path.split(RegExp(r'[\\/]')).last;
    return Container(
      width: double.infinity,
      height: 140,
      color: Colors.black87,
      padding: const EdgeInsets.symmetric(horizontal: 56),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.movie_outlined, color: Colors.white, size: 40),
          const SizedBox(height: 8),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white),
          ),
        ],
      ),
    );
  }
}

/// The edited post's current image or video, shown until another file is
/// picked. It has no remove button: the API keeps the current media when
/// none is sent and has no way to drop it.
class _CurrentMediaPreview extends StatelessWidget {
  const _CurrentMediaPreview({required this.post});

  final Post post;

  @override
  Widget build(BuildContext context) {
    final url = post.mediaUrl!;
    final poster = post.hasVideo ? videoPosterUrl(url, width: 480) : url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        width: double.infinity,
        height: 160,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (poster != null)
              LayoutBuilder(
                builder: (context, constraints) => Image(
                  image: resizedNetworkImage(
                    context,
                    poster,
                    logicalWidth: constraints.maxWidth,
                  ),
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Colors.black12),
                ),
              )
            else
              const ColoredBox(color: Colors.black87),
            if (post.hasVideo)
              const Center(
                child: Icon(
                  Icons.play_circle_outline,
                  color: Colors.white,
                  size: 48,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
