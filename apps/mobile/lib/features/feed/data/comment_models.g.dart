// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'comment_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

CommentDto _$CommentDtoFromJson(Map<String, dynamic> json) => CommentDto(
      id: const StringIdConverter().fromJson(json['id'] as String),
      user: UserDto.fromJson(json['user'] as Map<String, dynamic>),
      text: json['text'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );

Map<String, dynamic> _$CommentRequestDtoToJson(CommentRequestDto instance) =>
    <String, dynamic>{
      'text': instance.text,
      'image': instance.image,
    };

CommentPostRefDto _$CommentPostRefDtoFromJson(Map<String, dynamic> json) =>
    CommentPostRefDto(
      id: const StringIdConverter().fromJson(json['id'] as String),
    );

CommentDetailDto _$CommentDetailDtoFromJson(Map<String, dynamic> json) =>
    CommentDetailDto(
      id: const StringIdConverter().fromJson(json['id'] as String),
      post: json['post'] == null
          ? null
          : CommentPostRefDto.fromJson(json['post'] as Map<String, dynamic>),
    );
