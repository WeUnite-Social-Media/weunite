import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/json_body.dart';
import '../domain/entities/opportunity.dart';
import '../domain/repositories/opportunity_repository.dart';
import 'opportunity_models.dart';

class OpportunityRemoteDataSource {
  const OpportunityRemoteDataSource(this._dio);

  final Dio _dio;

  Future<List<OpportunityDto>> getOpportunities({
    int page = 0,
    OpportunityType type = OpportunityType.tryout,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/opportunities/get',
        queryParameters: {
          'page': page,
          'size': kOpportunitiesPageSize,
          'type': type.apiValue,
        },
      );
      return decodeJsonList(response.data, OpportunityDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /opportunities/get/company/{companyId}` — what that company has
  /// published (the API already filters out removed ones).
  Future<List<OpportunityDto>> getCompanyOpportunities({
    required int companyId,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/opportunities/get/company/$companyId',
        queryParameters: {'page': page, 'size': kOpportunitiesPageSize},
      );
      return decodeJsonList(response.data, OpportunityDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// Opportunities the athlete bookmarked. The page size is generous on
  /// purpose: the flags are resolved in one request instead of one per card.
  Future<List<SavedOpportunityDto>> getSavedOpportunities({
    required int athleteId,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/saved-opportunities/athlete/$athleteId',
        queryParameters: {'page': 0, 'size': 100},
      );
      return decodeJsonList(response.data, SavedOpportunityDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// Opportunities the athlete applied to.
  Future<List<SubscriberDto>> getSubscriptions({
    required int athleteId,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/subscriber/athlete/$athleteId',
        queryParameters: {'page': 0, 'size': 100},
      );
      return decodeJsonList(response.data, SubscriberDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<bool> isSaved({
    required int athleteId,
    required int opportunityId,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/saved-opportunities/isSaved/$athleteId/$opportunityId',
      );
      return response.data! as bool;
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<bool> isSubscribed({
    required int athleteId,
    required int opportunityId,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/subscriber/isSubscribed/$athleteId/$opportunityId',
      );
      return response.data! as bool;
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<void> toggleSaved({
    required int athleteId,
    required int opportunityId,
  }) async {
    try {
      await _dio
          .post<void>('/saved-opportunities/toggle/$athleteId/$opportunityId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  Future<void> toggleSubscription({
    required int athleteId,
    required int opportunityId,
  }) async {
    try {
      await _dio
          .post<void>('/subscriber/toggleSubscriber/$athleteId/$opportunityId');
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `POST /opportunities/create/{companyId}` is multipart: a single
  /// `opportunity` JSON part, mirroring how the web sends it
  /// (`opportunityService.createOpportunityRequest`).
  Future<void> createOpportunity({
    required int companyId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
    OpportunityType type = OpportunityType.tryout,
  }) async {
    try {
      await _dio.post<void>(
        '/opportunities/create/$companyId',
        data: FormData.fromMap({
          'opportunity': MultipartFile.fromString(
            jsonEncode({
              'title': title,
              'description': description,
              'location': location,
              'dateEnd': _formatDate(dateEnd),
              'skills': skills
                  .where((skill) => skill.trim().isNotEmpty)
                  .map((skill) => {'name': skill.trim()})
                  .toList(),
              'type': type.apiValue,
            }),
            contentType: DioMediaType('application', 'json'),
          ),
        }),
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `PUT /opportunities/update/{companyId}/{opportunityId}` takes the same
  /// body as the create request, as plain JSON (not multipart). The type is
  /// not sent: an opportunity never changes between try-out and job.
  Future<void> updateOpportunity({
    required int companyId,
    required int opportunityId,
    required String title,
    required String description,
    required String location,
    required DateTime dateEnd,
    required List<String> skills,
  }) async {
    try {
      await _dio.put<void>(
        '/opportunities/update/$companyId/$opportunityId',
        data: {
          'title': title,
          'description': description,
          'location': location,
          'dateEnd': _formatDate(dateEnd),
          'skills': skills
              .where((skill) => skill.trim().isNotEmpty)
              .map((skill) => {'name': skill.trim()})
              .toList(),
        },
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `DELETE /opportunities/delete/{companyId}/{opportunityId}`.
  Future<void> deleteOpportunity({
    required int companyId,
    required int opportunityId,
  }) async {
    try {
      await _dio.delete<void>(
        '/opportunities/delete/$companyId/$opportunityId',
      );
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `GET /subscriber/subscribers/{opportunityId}` — who applied; the API
  /// only answers the company that owns the opportunity.
  Future<List<OpportunitySubscriberDto>> getSubscribers({
    required int opportunityId,
    int page = 0,
  }) async {
    try {
      final response = await _dio.get<Object?>(
        '/subscriber/subscribers/$opportunityId',
        queryParameters: {'page': page, 'size': kOpportunitiesPageSize},
      );
      return decodeJsonList(response.data, OpportunitySubscriberDto.fromJson);
    } catch (error, stackTrace) {
      throw mapDioError(error, stackTrace);
    }
  }

  /// `yyyy-MM-dd`, matching `formatOpportunityDateForApi` on the web.
  String _formatDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}
