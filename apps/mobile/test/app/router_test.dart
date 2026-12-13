import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/session/current_user_provider.dart';
import 'package:weunite_mobile/app/app.dart';
import 'package:weunite_mobile/app/bootstrap.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/core/session/session_events.dart';
import 'package:weunite_mobile/features/auth/domain/entities/app_user.dart';
import 'package:weunite_mobile/features/auth/domain/repositories/auth_repository.dart';
import 'package:weunite_mobile/features/auth/presentation/screens/login_screen.dart';
import 'package:weunite_mobile/features/chat/domain/entities/chat_realtime_event.dart';
import 'package:weunite_mobile/features/chat/domain/entities/conversation.dart';
import 'package:weunite_mobile/features/chat/domain/repositories/chat_repository.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment.dart';
import 'package:weunite_mobile/features/feed/domain/entities/comment_liker.dart';
import 'package:weunite_mobile/features/feed/domain/entities/post.dart';
import 'package:weunite_mobile/features/feed/domain/repositories/feed_repository.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/app_notification.dart';
import 'package:weunite_mobile/features/notifications/domain/entities/notification_page.dart';
import 'package:weunite_mobile/features/notifications/domain/repositories/notification_repository.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity_candidate.dart';
import 'package:weunite_mobile/features/opportunities/domain/repositories/opportunity_repository.dart';
import 'package:weunite_mobile/features/profile/domain/entities/mutual_followers.dart';
import 'package:weunite_mobile/features/profile/domain/entities/follow_list_kind.dart';
import 'package:weunite_mobile/features/profile/domain/entities/profile.dart';
import 'package:weunite_mobile/features/profile/domain/repositories/profile_repository.dart';
import 'package:weunite_mobile/features/reporting/domain/entities/report_entity_type.dart';
import 'package:weunite_mobile/features/reporting/domain/repositories/report_repository.dart';
import 'package:weunite_mobile/features/chat/domain/entities/user_presence.dart';

const _alice = AppUser(
  id: 1,
  name: 'Alice',
  username: 'alice',
  email: 'alice@weunite.com',
  role: 'ATHLETE',
);

class _FakeAuthRepository implements AuthRepository {
  @override
  Future<AppUser> verifyEmail({
    required String email,
    required String verificationToken,
  }) async =>
      throw UnimplementedError();

  @override
  AppUser? currentUser;

  @override
  Future<AppUser?> restoreSession() async => null;

  @override
  Future<AppUser> login({
    required String username,
    required String password,
  }) async {
    currentUser = _alice;
    return _alice;
  }

  @override
  Future<String?> signUpAthlete({
    required String name,
    required String username,
    required String email,
    required String password,
  }) async =>
      null;

  @override
  Future<String?> signUpCompany({
    required String name,
    required String username,
    required String email,
    required String cnpj,
    required String password,
  }) async =>
      null;

  @override
  Future<String?> sendResetPassword({required String email}) async => null;

  @override
  Future<String?> verifyResetToken({
    required String email,
    required String verificationToken,
  }) async =>
      null;

  @override
  Future<String?> resetPassword({
    required String verificationToken,
    required String newPassword,
  }) async =>
      null;

  @override
  Future<void> logout() async {
    currentUser = null;
  }
}

class _EmptyFeedRepository implements FeedRepository {
  @override
  Future<List<Post>> getTimeline({int page = 0}) async => const [];

  @override
  Future<List<Comment>> getMyComments({int page = 0}) async => const [];

  @override
  Future<List<Comment>> getUserComments({
    required int userId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<void> toggleCommentLike({required int commentId}) async {}

  @override
  Future<List<CommentLiker>> getCommentLikes({required int commentId}) async =>
      const [];

  @override
  Future<void> updateComment({
    required int commentId,
    required String content,
  }) async {}

  @override
  Future<void> deleteComment({required int commentId}) async {}

  @override
  Future<Post> getPost({required int postId}) async =>
      throw UnimplementedError();

  @override
  Future<Post> updatePost({
    required int postId,
    required String content,
    String? mediaPath,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deletePost({required int postId}) async =>
      throw UnimplementedError();

  @override
  Future<List<Post>> getMyPosts({int page = 0}) async => const [];

  @override
  Future<List<Post>> getUserPosts({required int userId, int page = 0}) async =>
      const [];

  @override
  Future<List<Post>> searchPosts({required String query, int page = 0}) async =>
      const [];

  @override
  Future<void> createPost({
    required String content,
    String? mediaPath,
  }) async {}

  @override
  Future<void> toggleLike({required int postId}) async {}

  @override
  Future<List<Comment>> getComments({
    required int postId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<int> getCommentPostId({required int commentId}) async => 1;

  @override
  Future<void> createComment({
    required int postId,
    required String content,
  }) async {}
}

class _EmptyOpportunityRepository implements OpportunityRepository {
  @override
  Future<List<Opportunity>> getSavedOpportunities() async => const [];

  @override
  Future<List<Opportunity>> getMySubscriptions() async => const [];

  @override
  Future<List<Opportunity>> getOpportunities({int page = 0}) async => const [];

  @override
  Future<List<Opportunity>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async =>
      const [];

  @override
  Future<bool> toggleSaved({required int opportunityId}) async => true;

  @override
  Future<bool> toggleSubscription({required int opportunityId}) async => true;

  @override
  Future<void> createOpportunity({
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {}

  @override
  Future<Opportunity> updateOpportunity({
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteOpportunity({required int opportunityId}) async {}

  @override
  Future<List<OpportunityCandidate>> getOpportunitySubscribers({
    required int opportunityId,
    int page = 0,
    int size = 20,
  }) async =>
      const [];
}

class _FakeChatRepository implements ChatRepository {
  @override
  Future<void> sendFile({
    required int conversationId,
    required String filePath,
  }) async {}

  @override
  Future<List<ChatMessage>> searchMessages(String query) async => const [];

  @override
  Future<UserPresence> getUserPresence(int userId) async =>
      UserPresence(userId: userId, isOnline: false);

  @override
  Stream<UserPresence> watchUserPresence(int userId) => const Stream.empty();

  final _conversations = const [
    Conversation(id: 7, peerName: 'Bob', peerUsername: 'bob'),
  ];

  @override
  Future<List<Conversation>> getConversations() async => _conversations;

  @override
  Future<Conversation> getConversation(int conversationId) async {
    return _conversations.firstWhere(
      (conversation) => conversation.id == conversationId,
      orElse: () => throw const AppException('Conversa nao encontrada.'),
    );
  }

  @override
  Future<List<ChatMessage>> getMessages({required int conversationId}) async =>
      const [];

  @override
  Stream<ChatRealtimeEvent> watchConversationRead(int conversationId) =>
      const Stream.empty();

  @override
  Stream<ChatRealtimeEvent> watchConversation(int conversationId) =>
      const Stream.empty();

  @override
  Future<void> sendMessage({
    required int conversationId,
    required String content,
  }) async {}

  @override
  Future<void> sendImage({
    required int conversationId,
    required String imagePath,
  }) async {}

  @override
  Future<void> sendAudio({
    required int conversationId,
    required String audioPath,
  }) async {}

  @override
  Future<Conversation> startConversationWith(int userId) async =>
      throw UnimplementedError();

  @override
  Future<void> markConversationAsRead(int conversationId) async {}

  @override
  Future<void> disconnectRealtime() async {}
}

class _EmptyProfileRepository implements ProfileRepository {
  @override
  Future<MutualFollowers> getMutualFollowers(int userId) async =>
      const MutualFollowers();

  @override
  Future<List<Profile>> getFollowList(
    int userId, {
    required FollowListKind kind,
    required int page,
  }) async =>
      const [];

  @override
  Future<Profile> getProfileByUsername(String username) async {
    throw const AppException('Nao implementado.');
  }

  @override
  Future<Profile> getProfile(int userId) async {
    throw const AppException('Nao implementado.');
  }

  @override
  Future<Profile> getMyProfile() async {
    return const Profile(
      id: 1,
      name: 'Alice',
      username: 'alice',
      role: 'ATHLETE',
    );
  }

  @override
  Future<List<Profile>> searchUsers(String query) async => const [];

  @override
  Future<Profile> updateMyProfile({
    String? name,
    String? username,
    String? bio,
    bool? isPrivate,
    double? height,
    double? weight,
    String? footDomain,
    String? position,
    DateTime? birthDate,
    List<String>? skills,
    String? profileImagePath,
    String? bannerImagePath,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Profile> deleteMyBanner() async => throw UnimplementedError();

  @override
  Future<List<String>> getAvailableSkills() async => const [];

  @override
  Future<bool> toggleFollow({required int followedId}) async => false;
}

class _EmptyNotificationRepository implements NotificationRepository {
  @override
  Future<NotificationPage> getNotificationsPage({required int page}) async =>
      const NotificationPage(items: [], hasNext: false);

  @override
  Future<int> getUnreadCount() async => 0;

  @override
  Future<void> markAsRead(int notificationId) async {}

  @override
  Future<void> markAllAsRead() async {}

  @override
  Future<void> delete(int notificationId) async {}

  @override
  Stream<AppNotification> watchNewNotifications() => const Stream.empty();
}

class _EmptyReportRepository implements ReportRepository {
  @override
  Future<String?> submitReport({
    required ReportEntityType type,
    required int entityId,
    required String reason,
  }) async =>
      null;
}

AppDependencies _dependencies() {
  final authRepository = _FakeAuthRepository();
  return AppDependencies(
    authRepository: authRepository,
    feedRepository: _EmptyFeedRepository(),
    opportunityRepository: _EmptyOpportunityRepository(),
    chatRepository: _FakeChatRepository(),
    profileRepository: _EmptyProfileRepository(),
    notificationRepository: _EmptyNotificationRepository(),
    reportRepository: _EmptyReportRepository(),
    currentUserProvider: AuthCurrentUserProvider(authRepository),
    sessionEvents: SessionEvents(),
  );
}

Future<void> _login(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).first, 'alice');
  await tester.enterText(find.byType(TextFormField).last, 'password123');
  await tester.tap(find.text('Entrar'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('redirects an unauthenticated user to /login', (tester) async {
    await tester.pumpWidget(WeUniteMobileApp(dependencies: _dependencies()));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
    'navigating to /chat/:id opens the matching conversation',
    (tester) async {
      await tester.pumpWidget(WeUniteMobileApp(dependencies: _dependencies()));
      await tester.pumpAndSettle();

      await _login(tester);

      await tester.tap(find.byIcon(Icons.chat_bubble_outline));
      await tester.pumpAndSettle();
      expect(find.text('Bob'), findsWidgets);

      await tester.tap(find.text('Bob').first);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(AppBar, 'Bob'), findsOneWidget);
    },
  );
}
