/// Raw JSON payloads mirroring the API's real DTOs, used across data-source,
/// repository and contract tests instead of ad hoc maps.
library;

/// `UserSummaryDTO` (openapi: components.schemas.UserSummaryDTO).
const Map<String, Object?> userSummaryJson = {
  'id': '7',
  'name': 'Matheus Silva',
  'username': 'matheus',
  'profileImg': 'https://example.com/avatar.png',
};

/// `UserDTO` (openapi: components.schemas.UserDTO).
const Map<String, Object?> userJson = {
  'id': '7',
  'name': 'Matheus Silva',
  'username': 'matheus',
  'role': 'ATHLETE',
  'email': 'matheus@example.com',
  'bio': 'Atleta profissional',
  'isPrivate': false,
  'createdAt': '2026-01-10T09:00:00Z',
  'skills': <Object?>[],
};

/// Wraps [data] as the API's generic `ResponseDTO<T>` envelope.
Map<String, Object?> responseDto(Object? data) => {
      'message': 'ok',
      'data': data,
    };

/// `AuthDTO` (openapi: components.schemas.AuthDTO) as returned by login.
const Map<String, Object?> authJson = {
  'user': userJson,
  'jwt': 'token',
  'expiresIn': 3600000,
};

/// `FeedPostSummaryDTO` (openapi: components.schemas.FeedPostSummaryDTO).
/// No `repostedBy`/`repostedAt`, mirroring `non_null` omission.
const Map<String, Object?> feedPostSummaryJson = {
  'id': '10',
  'text': 'Treino aberto hoje',
  'imageUrl': 'https://example.com/post.png',
  'likesCount': 3,
  'commentsCount': 1,
  'likedByViewer': true,
  'createdAt': '2026-09-15T12:00:00Z',
  'user': userSummaryJson,
};

/// `CommentDTO` (openapi: components.schemas.CommentDTO). No `comments`,
/// which is absent from the spec (see plan D2) but not consumed anyway.
const Map<String, Object?> commentJson = {
  'id': '4',
  'user': userJson,
  'text': 'Boa!',
  'createdAt': '2026-09-15T12:20:00Z',
  'likesCount': 2,
  'likedByViewer': true,
};

/// `MessageDTO` (openapi: components.schemas.MessageDTO).
const Map<String, Object?> messageJson = {
  'id': 55,
  'conversationId': 30,
  'senderId': 9,
  'content': 'Oi!',
  'isRead': true,
  'createdAt': '2026-09-15T12:10:00Z',
  'type': 'TEXT',
  'deleted': false,
  'edited': false,
};

/// `UserStatusDTO` (openapi: components.schemas.UserStatusDTO). The
/// timestamp is a zone-less Java `LocalDateTime`.
const Map<String, Object?> userStatusJson = {
  'userId': 9,
  'status': 'OFFLINE',
  'timestamp': '2026-09-15T12:10:00',
};

/// `NotificationDTO` (openapi: components.schemas.NotificationDTO).
const Map<String, Object?> notificationJson = {
  'id': 1,
  'userId': 7,
  'type': 'POST_LIKE',
  'actorId': 2,
  'actorName': 'Bob',
  'actorUsername': 'bob',
  'actorProfileImg': null,
  'relatedEntityId': 10,
  'message': 'Bob curtiu seu post',
  'isRead': false,
  'createdAt': '2026-09-26T10:00:00Z',
};

/// `NotificationPageDTO` (openapi: components.schemas.NotificationPageDTO),
/// the raw body of `GET /notifications/user/{userId}/page`.
const Map<String, Object?> notificationPageJson = {
  'content': [notificationJson],
  'page': 0,
  'size': 20,
  'totalElements': 57,
  'totalPages': 3,
  'hasNext': true,
};

/// `ConversationDTO` (openapi: components.schemas.ConversationDTO).
const Map<String, Object?> conversationJson = {
  'id': 30,
  'participantIds': [7, 9],
  'lastMessage': messageJson,
  'unreadCount': 2,
};

/// `OpportunityDTO` (openapi: components.schemas.OpportunityDTO).
Map<String, Object?> get opportunityJson => {
      'id': 4,
      'title': 'Peneira sub-20',
      'description': 'Selecao para atletas',
      'location': 'Sao Paulo',
      'dateEnd': '2026-10-01',
      'skills': [
        {'id': 1, 'name': 'Velocidade'},
        {'id': 2, 'name': 'Passe'},
      ],
      'company': {...userJson, 'role': 'COMPANY'},
      'subscribersCount': 12,
      'createdAt': '2026-09-10T12:00:00Z',
      'updatedAt': '2026-09-12T09:30:00Z',
    };
