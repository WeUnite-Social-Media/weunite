import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../../auth/presentation/cubit/auth_cubit.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/entities/user_presence.dart';
import '../../domain/message_media.dart';
import '../../domain/repositories/chat_repository.dart';
import '../cubit/conversation_cubit.dart';
import '../cubit/user_presence_cubit.dart';
import '../widgets/audio_message_player.dart';
import '../widgets/file_message_card.dart';
import '../widgets/presence_indicator.dart';
import '../widgets/voice_recorder_button.dart';

class ConversationScreen extends StatelessWidget {
  const ConversationScreen({required this.conversation, super.key});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final peerUserId = conversation.peerUserId;
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => ConversationCubit(
            conversationId: conversation.id,
            repository: context.read<ChatRepository>(),
          )..start(),
        ),
        if (peerUserId != null)
          BlocProvider(
            create: (context) => UserPresenceCubit(
              userId: peerUserId,
              repository: context.read<ChatRepository>(),
            )..start(),
          ),
      ],
      child: _ConversationView(conversation: conversation),
    );
  }
}

class _ConversationView extends StatefulWidget {
  const _ConversationView({required this.conversation});

  final Conversation conversation;

  @override
  State<_ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<_ConversationView> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: _PeerHeader(conversation: widget.conversation)),
      body: MultiBlocListener(
        listeners: [
          BlocListener<ConversationCubit, ConversationState>(
            listenWhen: (previous, current) =>
                current.actionErrorMessage != null,
            listener: (context, state) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(state.actionErrorMessage!)),
              );
              context.read<ConversationCubit>().dismissActionError();
            },
          ),
          BlocListener<ConversationCubit, ConversationState>(
            listenWhen: (previous, current) =>
                previous.messageSentTick != current.messageSentTick,
            listener: (context, state) => _controller.clear(),
          ),
        ],
        child: BlocBuilder<ConversationCubit, ConversationState>(
          builder: (context, state) {
            return Column(
              children: [
                Expanded(
                  child: AsyncStateView(
                    isLoading: state.isLoading,
                    errorMessage: state.loadErrorMessage,
                    onRetry: () =>
                        context.read<ConversationCubit>().loadMessages(),
                    child: ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.all(16),
                      itemCount: state.messages.length,
                      itemBuilder: (context, index) {
                        final message =
                            state.messages[state.messages.length - 1 - index];
                        return _MessageBubble(message: message);
                      },
                    ),
                  ),
                ),
                _Composer(controller: _controller, isSending: state.isSending),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Same limit the API enforces for chat uploads (10 MB).
const kMaxChatImageBytes = 10 * 1024 * 1024;

/// Same 10 MB limit, for document attachments.
const kMaxChatFileBytes = 10 * 1024 * 1024;

/// App bar title: the peer's avatar, name and online status ("Online",
/// "Visto por ultimo ..."). Tapping it opens the peer's profile
/// (`/profile/:userId`) when the peer id is known.
class _PeerHeader extends StatelessWidget {
  const _PeerHeader({required this.conversation});

  final Conversation conversation;

  @override
  Widget build(BuildContext context) {
    final name = conversation.peerName ?? 'Conversa';
    final avatar = conversation.peerAvatar;
    final peerUserId = conversation.peerUserId;
    return Semantics(
      hint: peerUserId == null ? null : 'Abrir perfil',
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: peerUserId == null
            ? null
            : () => context.push('/profile/$peerUserId'),
        // 48dp tall target; the AppBar already centers the 44dp content, so
        // it sits where it was.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _PeerPresence(
                builder: (presence) => OnlineAvatarBadge(
                  isOnline: presence?.isOnline ?? false,
                  size: 11,
                  child: CircleAvatar(
                    radius: 18,
                    backgroundImage: avatar == null
                        ? null
                        : resizedNetworkImage(
                            context,
                            avatar,
                            logicalWidth: 36,
                          ),
                    child: avatar == null ? Text(_initialOf(name)) : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, overflow: TextOverflow.ellipsis),
                    _PeerPresence(
                      builder: (presence) {
                        final label = presenceLabel(presence);
                        if (label.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        final online = presence?.isOnline ?? false;
                        return Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .labelSmall
                              ?.copyWith(
                                color: online
                                    ? AppColors.accentGreenStrong
                                    : AppColors.mutedForeground,
                                fontWeight:
                                    online ? FontWeight.w600 : FontWeight.w400,
                              ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _initialOf(String name) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? '?' : trimmed.characters.first.toUpperCase();
  }
}

/// Rebuilds with the peer's status; `null` when there is no known peer (no
/// [UserPresenceCubit] above) or it hasn't loaded yet.
class _PeerPresence extends StatelessWidget {
  const _PeerPresence({required this.builder});

  final Widget Function(UserPresence? presence) builder;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<UserPresenceCubit?>();
    if (cubit == null) {
      return builder(null);
    }
    return BlocBuilder<UserPresenceCubit, UserPresence?>(
      bloc: cubit,
      builder: (context, presence) => builder(presence),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final myId = context.select((AuthCubit cubit) => cubit.state.user?.id);
    final isMine = message.senderId == myId;
    final time = DateFormat.Hm().format(message.createdAt.toLocal());

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isMine
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            // Detected from the content URL, not from `message.type`: the web
            // sends every attachment as TEXT, so trusting the type showed an
            // image sent from the desktop as a raw link here.
            if (!message.deleted &&
                (message.type == ChatMessageType.image ||
                    detectMessageMediaKind(message.content) ==
                        MessageMediaKind.image))
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxHeight: 260,
                    maxWidth: 240,
                  ),
                  child: Image.network(
                    message.content,
                    fit: BoxFit.cover,
                    loadingBuilder: (context, child, progress) => progress ==
                            null
                        ? child
                        : const SizedBox(
                            height: 160,
                            width: 160,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                    errorBuilder: (context, error, stackTrace) =>
                        const SizedBox(
                      height: 80,
                      width: 160,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              )
            else if (!message.deleted && _isFile(message))
              FileMessageCard(url: message.content)
            else if (!message.deleted &&
                detectMessageMediaKind(message.content) ==
                    MessageMediaKind.audio)
              // The backend has no AUDIO message type (see
              // domain/message_media.dart), so this is detected from the
              // content URL itself, never from `message.type` — mirrors
              // `apps/web`'s `Message.tsx`.
              AudioMessagePlayer(url: message.content)
            else
              Text(
                message.deleted
                    ? 'Mensagem apagada'
                    : message.edited
                        ? '${message.content} (editada)'
                        : message.content,
                style: message.deleted
                    ? const TextStyle(fontStyle: FontStyle.italic)
                    : null,
              ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(time, style: Theme.of(context).textTheme.labelSmall),
                // Same read indicator as the web `Message.tsx`: two ticks on my
                // own messages, green once the other side has read them.
                if (isMine) ...[
                  const SizedBox(width: 4),
                  ReadReceipt(isRead: message.read),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A document attachment: a lone URL to a PDF/DOC/DOCX/TXT, or any
/// `FILE`-typed message whose content is a lone URL that isn't audio (audio
/// is sent as FILE too, see `ChatRepositoryImpl.sendAudio`).
bool _isFile(ChatMessage message) {
  final kind = detectMessageMediaKind(message.content);
  if (kind == MessageMediaKind.file) {
    return true;
  }
  return message.type == ChatMessageType.file &&
      kind == MessageMediaKind.text &&
      isAttachmentUrl(message.content);
}

/// Double tick shown on my own messages: grey when the peer has not read it
/// yet, blue once they have — the same two states the web shows (it has no
/// separate "sent" and "delivered" states, and neither do we). The web tints
/// it with the brand green, which is unreadable here because my own bubble is
/// already light green.
class ReadReceipt extends StatelessWidget {
  const ReadReceipt({required this.isRead, super.key});

  final bool isRead;

  @override
  Widget build(BuildContext context) {
    final color = isRead ? AppColors.readReceipt : AppColors.mutedForeground;
    return Semantics(
      label: isRead ? 'Mensagem visualizada' : 'Mensagem enviada',
      child: SizedBox(
        width: 18,
        height: 12,
        child: Stack(
          children: [
            Icon(Icons.check, size: 12, color: color),
            Positioned(
              left: 5,
              child: Icon(Icons.check, size: 12, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// A few common emoji, so sending one doesn't depend on the system keyboard
/// (emoji typed on the keyboard keep working as before).
const _quickEmojis = [
  '😀', '😂', '😍', '👍', '🙏', '🎉', '🔥', '⚽', '🏆', '💪', //
  '😅', '😉', '😎', '🤝', '👏', '❤️', '✅', '⏰', '📍', '🚀', //
];

class _Composer extends StatelessWidget {
  const _Composer({required this.controller, required this.isSending});

  final TextEditingController controller;
  final bool isSending;

  Future<void> _pickImage(BuildContext context) async {
    final cubit = context.read<ConversationCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85,
      );
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(content: Text('Nao foi possivel abrir a galeria.')),
      );
      return;
    }
    if (file == null) {
      return;
    }
    if (await file.length() > kMaxChatImageBytes) {
      messenger.showSnackBar(
        const SnackBar(content: Text('A imagem deve ter no maximo 10 MB.')),
      );
      return;
    }
    await cubit.sendImage(file.path);
  }

  Future<void> _pickFile(BuildContext context) async {
    final cubit = context.read<ConversationCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final FilePickerResult? result;
    try {
      result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: kChatDocumentExtensions,
      );
    } on PlatformException {
      messenger.showSnackBar(
        const SnackBar(content: Text('Nao foi possivel abrir os arquivos.')),
      );
      return;
    }
    final file = result?.files.singleOrNull;
    if (file == null) {
      return;
    }
    final path = file.path;
    final extension = file.extension?.toLowerCase();
    if (path == null || !kChatDocumentExtensions.contains(extension)) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Envie um arquivo PDF, DOC, DOCX ou TXT.'),
        ),
      );
      return;
    }
    if (file.size > kMaxChatFileBytes) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('O arquivo deve ter no maximo 10 MB.'),
        ),
      );
      return;
    }
    if (!context.mounted) {
      return;
    }
    final confirmed = await confirmSendFile(
      context,
      name: file.name,
      sizeBytes: file.size,
    );
    if (confirmed) {
      await cubit.sendFile(path);
    }
  }

  Future<void> _pickEmoji(BuildContext context) async {
    final emoji = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final emoji in _quickEmojis)
                InkWell(
                  onTap: () => Navigator.of(context).pop(emoji),
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(emoji, style: const TextStyle(fontSize: 28)),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (emoji == null) {
      return;
    }
    final selection = controller.selection;
    final text = controller.text;
    final start = selection.start < 0 ? text.length : selection.start;
    final end = selection.end < 0 ? text.length : selection.end;
    controller
      ..text = text.replaceRange(start, end, emoji)
      ..selection = TextSelection.collapsed(offset: start + emoji.length);
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Enviar imagem',
              onPressed: isSending ? null : () => _pickImage(context),
              icon: const Icon(Icons.image_outlined),
            ),
            IconButton(
              tooltip: 'Enviar arquivo',
              onPressed: isSending ? null : () => _pickFile(context),
              icon: const Icon(Icons.attach_file),
            ),
            IconButton(
              tooltip: 'Emojis',
              onPressed: isSending ? null : () => _pickEmoji(context),
              icon: const Icon(Icons.emoji_emotions_outlined),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                decoration: const InputDecoration(
                  hintText: 'Digite uma mensagem',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller,
              builder: (context, value, _) {
                final hasText = value.text.trim().isNotEmpty;
                // Same rule as the web `MessageInput.tsx`: the recorder only
                // shows while the text field is empty; typing swaps it back
                // to the send button.
                if (!hasText) {
                  return VoiceRecorderButton(
                    enabled: !isSending,
                    onRecorded: (path) =>
                        context.read<ConversationCubit>().sendAudio(path),
                  );
                }
                return IconButton(
                  icon: const Icon(Icons.send),
                  onPressed: isSending
                      ? null
                      : () => context
                          .read<ConversationCubit>()
                          .sendMessage(controller.text),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Preview shown before uploading a picked document (the web lists the
/// selected file with its name and size before sending).
Future<bool> confirmSendFile(
  BuildContext context, {
  required String name,
  required int sizeBytes,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Enviar arquivo'),
      content: Row(
        children: [
          const Icon(Icons.description_outlined, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(formatFileSize(sizeBytes)),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Enviar'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
