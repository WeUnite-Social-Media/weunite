// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'opportunity_models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

OpportunityDto _$OpportunityDtoFromJson(Map<String, dynamic> json) =>
    OpportunityDto(
      id: (json['id'] as num).toInt(),
      title: json['title'] as String,
      description: json['description'] as String?,
      location: json['location'] as String?,
      dateEnd: DateTime.parse(json['dateEnd'] as String),
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: json['updatedAt'] == null
          ? null
          : DateTime.parse(json['updatedAt'] as String),
      skills: (json['skills'] as List<dynamic>?)
          ?.map((e) => SkillDto.fromJson(e as Map<String, dynamic>))
          .toList(),
      company: UserDto.fromJson(json['company'] as Map<String, dynamic>),
      subscribersCount: (json['subscribersCount'] as num).toInt(),
      type: json['type'] as String?,
    );

SavedOpportunityDto _$SavedOpportunityDtoFromJson(Map<String, dynamic> json) =>
    SavedOpportunityDto(
      opportunity:
          OpportunityDto.fromJson(json['opportunity'] as Map<String, dynamic>),
    );

SubscriberDto _$SubscriberDtoFromJson(Map<String, dynamic> json) =>
    SubscriberDto(
      opportunity:
          OpportunityDto.fromJson(json['opportunity'] as Map<String, dynamic>),
    );

OpportunitySubscriberDto _$OpportunitySubscriberDtoFromJson(
        Map<String, dynamic> json) =>
    OpportunitySubscriberDto(
      id: (json['id'] as num).toInt(),
      athlete: UserDto.fromJson(json['athlete'] as Map<String, dynamic>),
    );
