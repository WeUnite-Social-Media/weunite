// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'notification_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

NotificationDto _$NotificationDtoFromJson(Map<String, dynamic> json) =>
    NotificationDto(
      id: (json['id'] as num).toInt(),
      userId: (json['userId'] as num).toInt(),
      type: $enumDecode(_$NotificationTypeDtoEnumMap, json['type'],
          unknownValue: NotificationTypeDto.unknown),
      actorId: (json['actorId'] as num).toInt(),
      actorName: json['actorName'] as String,
      actorUsername: json['actorUsername'] as String,
      actorProfileImg: json['actorProfileImg'] as String?,
      relatedEntityId: (json['relatedEntityId'] as num).toInt(),
      message: json['message'] as String,
      isRead: json['isRead'] as bool,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

const _$NotificationTypeDtoEnumMap = {
  NotificationTypeDto.postLike: 'POST_LIKE',
  NotificationTypeDto.postComment: 'POST_COMMENT',
  NotificationTypeDto.commentLike: 'COMMENT_LIKE',
  NotificationTypeDto.commentReply: 'COMMENT_REPLY',
  NotificationTypeDto.newFollower: 'NEW_FOLLOWER',
  NotificationTypeDto.newMessage: 'NEW_MESSAGE',
  NotificationTypeDto.postRepost: 'POST_REPOST',
  NotificationTypeDto.opportunitySubscription: 'OPPORTUNITY_SUBSCRIPTION',
  NotificationTypeDto.unknown: 'unknown',
};

NotificationPageDto _$NotificationPageDtoFromJson(Map<String, dynamic> json) =>
    NotificationPageDto(
      content: (json['content'] as List<dynamic>)
          .map((e) => NotificationDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      page: (json['page'] as num).toInt(),
      size: (json['size'] as num).toInt(),
      totalElements: (json['totalElements'] as num).toInt(),
      totalPages: (json['totalPages'] as num).toInt(),
      hasNext: json['hasNext'] as bool,
    );

UnreadCountDto _$UnreadCountDtoFromJson(Map<String, dynamic> json) =>
    UnreadCountDto(
      unreadCount: (json['unreadCount'] as num).toInt(),
    );
