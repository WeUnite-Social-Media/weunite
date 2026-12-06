import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/images/optimized_image.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/async_state_view.dart';
import '../../domain/entities/conversation.dart';
import '../../domain/message_media.dart';
import '../../domain/repositories/chat_repository.dart';
import '../cubit/chat_cubit.dart';
import '../cubit/message_search_cubit.dart';
import '../widgets/presence_indicator.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  final _searchController = TextEditingController();
  late final MessageSearchCubit _searchCubit;

  @override
  void initState() {
    super.initState();
    _searchCubit = MessageSearchCubit(context.read<ChatRepository>());
    if (!context.read<ChatCubit>().state.hasLoaded) {
      context.read<ChatCubit>().loadConversations();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchCubit.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _searchCubit,
      child: BlocBuilder<MessageSearchCubit, MessageSearchState>(
        buildWhen: (previous, current) => previous.isActive != current.isActive,
        builder: (context, search) => _buildList(context, search.isActive),
      ),
    );
  }

  Widget _buildList(BuildContext context, bool searching) {
    return BlocConsumer<ChatCubit, ChatState>(
      listener: (context, state) {
        if (state.actionErrorMessage != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.actionErrorMessage!)),
          );
          context.read<ChatCubit>().dismissActionError();
        }
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          floatingActionButton: state.conversations.isEmpty || searching
              ? null
              : FloatingActionButton(
                  // The feed tab keeps its own FAB alive in the IndexedStack,
                  // so this one needs a distinct hero tag.
                  heroTag: 'new-conversation-fab',
                  tooltip: 'Nova conversa',
                  onPressed: () => _openNewConversation(context),
                  child: const Icon(Icons.edit_square),
                ),
          body: Column(
            children: [
              _MessageSearchField(controller: _searchController),
              if (searching)
                const Expanded(child: _MessageSearchResults())
              else
                Expanded(
                  child: AsyncStateView(
                    isLoading: state.isLoading,
                    errorMessage: state.loadErrorMessage,
                    onRetry: context.read<ChatCubit>().loadConversations,
                    child: RefreshIndicator(
                      onRefresh: context.read<ChatCubit>().loadConversations,
                      child: state.conversations.isEmpty
                          ? const _EmptyConversations()
                          : ListView.separated(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding:
                                  const EdgeInsets.fromLTRB(16, 12, 16, 88),
                              itemCount: state.conversations.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final conversation = state.conversations[index];
                                return _ConversationTile(
                                  conversation: conversation,
                                  isOnline: state.isPeerOnline(conversation),
                                  onTap: () => _openConversation(
                                    context,
                                    conversation.id,
                                  ),
                                );
                              },
                            ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Opening a conversation marks it as read on the API; clear the badge here
/// too and refresh the list on the way back.
Future<void> _openConversation(BuildContext context, int conversationId) async {
  FocusScope.of(context).unfocus();
  context.read<ChatCubit>().markAsRead(conversationId);
  await context.push<void>('/chat/$conversationId');
  if (context.mounted) {
    await context.read<ChatCubit>().loadConversations();
  }
}

/// Entry point for item 19: a people search that belongs to the Chat tab.
Future<void> _openNewConversation(BuildContext context) async {
  // The search pops with the conversation it opened (or created), so the list
  // — which owns ChatCubit — pushes the conversation and reloads afterwards.
  final conversationId = await context.push<int>('/chat/new');
  if (conversationId != null && context.mounted) {
    await context.push<void>('/chat/$conversationId');
  }
  if (context.mounted) {
    await context.read<ChatCubit>().loadConversations();
  }
}

/// Message search over every conversation (`apps/web`'s
/// `ConversationList` search). The trailing button opens the people search to
/// start a new conversation, which this bar used to do on its own.
class _MessageSearchField extends StatelessWidget {
  const _MessageSearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          return TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onChanged: context.read<MessageSearchCubit>().queryChanged,
            decoration: InputDecoration(
              hintText: 'Buscar mensagens',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: AppColors.card,
              contentPadding: const EdgeInsets.symmetric(horizontal: 12),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              suffixIcon: value.text.isEmpty
                  ? IconButton(
                      tooltip: 'Nova conversa',
                      icon: const Icon(Icons.person_add_alt_1_outlined),
                      onPressed: () => _openNewConversation(context),
                    )
                  : IconButton(
                      tooltip: 'Limpar busca',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        context.read<MessageSearchCubit>().clear();
                      },
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Results of the message search: each row shows the conversation (peer
/// name/avatar, when it is in the loaded list), an excerpt of the message
/// around the match and its time; tapping opens that conversation.
class _MessageSearchResults extends StatelessWidget {
  const _MessageSearchResults();

  @override
  Widget build(BuildContext context) {
    final list = context.select((ChatCubit cubit) => cubit.state.conversations);
    final conversations = {
      for (final conversation in list) conversation.id: conversation,
    };
    final currentUserId = context.read<ChatCubit>().currentUserId;
    return BlocBuilder<MessageSearchCubit, MessageSearchState>(
      builder: (context, state) {
        if (state.results.isEmpty && state.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        if (state.errorMessage != null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(state.errorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: context.read<MessageSearchCubit>().retry,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ),
          );
        }
        if (state.results.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nenhuma mensagem encontrada.'),
            ),
          );
        }
        return Column(
          children: [
            if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount: state.results.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final message = state.results[index];
                  return _MessageSearchTile(
                    message: message,
                    query: state.query.trim(),
                    conversation: conversations[message.conversationId],
                    isMine: message.senderId == currentUserId,
                    onTap: () =>
                        _openConversation(context, message.conversationId),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MessageSearchTile extends StatelessWidget {
  const _MessageSearchTile({
    required this.message,
    required this.query,
    required this.conversation,
    required this.isMine,
    required this.onTap,
  });

  final ChatMessage message;
  final String query;
  final Conversation? conversation;
  final bool isMine;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final avatar = conversation?.peerAvatar;
    final excerpt = messageSearchExcerpt(message.content, query);
    final muted =
        theme.textTheme.bodyMedium?.copyWith(color: AppColors.mutedForeground);
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundImage: avatar == null
                    ? null
                    : resizedNetworkImage(context, avatar, logicalWidth: 40),
                child: avatar == null
                    ? const Icon(Icons.chat_bubble_outline, size: 18)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            conversation?.peerName ?? 'Conversa',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          formatConversationTime(message.createdAt),
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: AppColors.mutedForeground),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text.rich(
                      TextSpan(
                        style: muted,
                        children: [
                          if (isMine) const TextSpan(text: 'Voce: '),
                          ..._highlight(excerpt, query, muted),
                        ],
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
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

  /// Splits [text] so every case-insensitive occurrence of [query] is bold.
  static List<TextSpan> _highlight(String text, String query, TextStyle? base) {
    if (query.isEmpty) {
      return [TextSpan(text: text)];
    }
    final lowerText = text.toLowerCase();
    final lowerQuery = query.toLowerCase();
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final index = lowerText.indexOf(lowerQuery, start);
      if (index < 0) {
        spans.add(TextSpan(text: text.substring(start)));
        return spans;
      }
      if (index > start) {
        spans.add(TextSpan(text: text.substring(start, index)));
      }
      spans.add(
        TextSpan(
          text: text.substring(index, index + query.length),
          style: base?.copyWith(
            color: AppColors.foreground,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
      start = index + query.length;
    }
  }
}

/// Excerpt of a found message for the search results: attachments are named
/// by kind ("Imagem", "Audio", "Arquivo: nome.pdf"); long text is cut to
/// about [radius] characters around the first match, with ellipses.
String messageSearchExcerpt(String content, String query, {int radius = 40}) {
  switch (detectMessageMediaKind(content)) {
    case MessageMediaKind.image:
      return 'Imagem';
    case MessageMediaKind.audio:
      return 'Audio';
    case MessageMediaKind.file:
      return 'Arquivo: ${attachmentFileName(content)}';
    case MessageMediaKind.text:
      break;
  }
  final text = content.replaceAll(RegExp(r'\s+'), ' ').trim();
  final index =
      query.isEmpty ? -1 : text.toLowerCase().indexOf(query.toLowerCase());
  if (index < 0 || text.length <= radius * 2 + query.length) {
    return text;
  }
  final start = (index - radius).clamp(0, text.length);
  final end = (index + query.length + radius).clamp(0, text.length);
  final prefix = start > 0 ? '...' : '';
  final suffix = end < text.length ? '...' : '';
  return '$prefix${text.substring(start, end).trim()}$suffix';
}

/// Conversation row: a card, so it stands out from the page background the
/// way the web list does.
class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.isOnline,
    required this.onTap,
  });

  final Conversation conversation;
  final bool isOnline;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final unread = conversation.unreadCount > 0;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: unread ? AppColors.accentGreen : AppColors.border,
              width: unread ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              OnlineAvatarBadge(
                isOnline: isOnline,
                child: CircleAvatar(
                  radius: 24,
                  backgroundImage: conversation.peerAvatar == null
                      ? null
                      : resizedNetworkImage(
                          context,
                          conversation.peerAvatar!,
                          logicalWidth: 48,
                        ),
                  child: conversation.peerAvatar == null
                      ? Text(_initials(conversation.peerName ?? '?'))
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      conversation.peerName ?? 'Conversa',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight:
                                unread ? FontWeight.w700 : FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _preview(conversation),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: unread
                                ? AppColors.foreground
                                : AppColors.mutedForeground,
                            fontWeight:
                                unread ? FontWeight.w600 : FontWeight.w400,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatConversationTime(conversation.lastMessageAt),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: unread
                              ? AppColors.accentGreenStrong
                              : AppColors.mutedForeground,
                        ),
                  ),
                  const SizedBox(height: 6),
                  if (unread)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.destructive,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${conversation.unreadCount}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    )
                  else
                    const SizedBox(height: 18),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _preview(Conversation conversation) {
    return switch (conversation.lastMessageType) {
      ChatMessageType.image => 'Imagem',
      ChatMessageType.file => 'Arquivo',
      ChatMessageType.text => (conversation.lastMessage?.isNotEmpty ?? false)
          ? conversation.lastMessage!
          : conversation.peerUsername == null
              ? 'Sem mensagens ainda'
              : '@${conversation.peerUsername}',
    };
  }

  String _initials(String value) {
    final words = value.trim().split(RegExp(r'\s+'));
    if (words.isEmpty || words.first.isEmpty) {
      return '?';
    }
    return words.take(2).map((word) => word[0].toUpperCase()).join();
  }
}

/// Today shows the time, this year day/month, older the full date.
String formatConversationTime(DateTime? date, {DateTime? now}) {
  if (date == null) {
    return '';
  }
  final local = date.toLocal();
  final today = now ?? DateTime.now();
  final sameDay = local.year == today.year &&
      local.month == today.month &&
      local.day == today.day;
  if (sameDay) {
    return DateFormat('HH:mm').format(local);
  }
  if (local.year == today.year) {
    return DateFormat('dd/MM').format(local);
  }
  return DateFormat('dd/MM/yyyy').format(local);
}

class _EmptyConversations extends StatelessWidget {
  const _EmptyConversations();

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        const SizedBox(height: 80),
        Icon(
          Icons.forum_outlined,
          size: 48,
          color: Theme.of(context).disabledColor,
        ),
        const SizedBox(height: 16),
        const Center(child: Text('Voce ainda nao possui conversas.')),
        const SizedBox(height: 8),
        const Center(
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              'Encontre pessoas na busca para iniciar uma conversa.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton.icon(
            onPressed: () => _openNewConversation(context),
            icon: const Icon(Icons.edit_square),
            label: const Text('Nova conversa'),
          ),
        ),
      ],
    );
  }
}
