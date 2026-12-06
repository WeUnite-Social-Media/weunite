import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../fixtures/api_payloads.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_remote_data_source.dart';

void main() {
  group('OpportunityRemoteDataSource.createOpportunity', () {
    test(
        'POSTs a multipart "opportunity" JSON part to '
        '/opportunities/create/{companyId}', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.createOpportunity(
        companyId: 7,
        title: 'Peneira sub-20',
        description: 'Vaga para lateral esquerdo',
        location: 'Sao Paulo, SP',
        dateEnd: DateTime(2026, 12, 1),
        skills: ['Velocidade', 'Passe'],
      );

      final request = adapter.requests.single;
      expect(request.method, 'POST');
      expect(request.path, '/api/opportunities/create/7');
      expect(request.body, contains('name="opportunity"'));
      expect(request.body, contains('content-type: application/json'));
      expect(
        request.body,
        contains(
          '{"title":"Peneira sub-20","description":"Vaga para lateral '
          'esquerdo","location":"Sao Paulo, SP","dateEnd":"2026-12-01",'
          '"skills":[{"name":"Velocidade"},{"name":"Passe"}]}',
        ),
      );
    });

    test('formats dateEnd as yyyy-MM-dd, zero-padded', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.createOpportunity(
        companyId: 1,
        title: 'T',
        description: 'D',
        location: 'L',
        dateEnd: DateTime(2027, 1, 5),
        skills: const [],
      );

      expect(adapter.requests.single.body, contains('"dateEnd":"2027-01-05"'));
    });

    test('drops blank skills instead of sending empty names', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.createOpportunity(
        companyId: 1,
        title: 'T',
        description: 'D',
        location: 'L',
        dateEnd: DateTime(2027, 1, 5),
        skills: ['Velocidade', '   ', ''],
      );

      expect(
        adapter.requests.single.body,
        contains('"skills":[{"name":"Velocidade"}]'),
      );
    });

    test('maps a server error to a friendly AppException', () async {
      final adapter = _CapturingAdapter(statusCode: 500);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.createOpportunity(
          companyId: 7,
          title: 'T',
          description: 'D',
          location: 'L',
          dateEnd: DateTime(2027, 1, 5),
          skills: const [],
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('OpportunityRemoteDataSource.updateOpportunity', () {
    test(
        'PUTs a JSON body to /opportunities/update/{companyId}/{opportunityId} '
        'and decodes ResponseDTO<OpportunityDTO>', () async {
      final adapter = _CapturingAdapter(
        responseBody: responseDto({
          ...opportunityJson,
          'id': 42,
          'title': 'Peneira atualizada',
        }),
      );
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      final dto = await dataSource.updateOpportunity(
        companyId: 7,
        opportunityId: 42,
        title: 'Peneira atualizada',
        description: 'Nova descricao',
        location: 'Santos, SP',
        dateEnd: DateTime(2027, 2, 9),
        skills: ['Velocidade', '  ', 'Passe'],
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/opportunities/update/7/42');
      expect(
        jsonDecode(request.body),
        {
          'title': 'Peneira atualizada',
          'description': 'Nova descricao',
          'location': 'Santos, SP',
          'dateEnd': '2027-02-09',
          'skills': [
            {'name': 'Velocidade'},
            {'name': 'Passe'},
          ],
        },
      );
      expect(dto.id, 42);
      expect(dto.title, 'Peneira atualizada');
    });

    test('maps a server error to a friendly AppException', () async {
      final adapter = _CapturingAdapter(statusCode: 500);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.updateOpportunity(
          companyId: 7,
          opportunityId: 42,
          title: 'T',
          description: 'D',
          location: 'L',
          dateEnd: DateTime(2027, 1, 5),
          skills: const [],
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('OpportunityRemoteDataSource.deleteOpportunity', () {
    test('DELETEs /opportunities/delete/{companyId}/{opportunityId}', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.deleteOpportunity(companyId: 7, opportunityId: 42);

      final request = adapter.requests.single;
      expect(request.method, 'DELETE');
      expect(request.path, '/api/opportunities/delete/7/42');
    });

    test('maps a server error to a friendly AppException', () async {
      final adapter = _CapturingAdapter(statusCode: 403);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.deleteOpportunity(companyId: 7, opportunityId: 42),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('OpportunityRemoteDataSource.getOpportunitySubscribers', () {
    test(
        'GETs /subscriber/subscribers/{opportunityId} and parses athlete '
        'entries', () async {
      final adapter = _CapturingAdapter(
        responseBody: [
          {
            'id': 11,
            'athlete': {
              ...userJson,
              'id': '7',
              'name': 'Matheus Silva',
              'username': 'matheus',
              'profileImg': 'https://example.com/avatar.png',
            },
            'opportunity': opportunityJson,
          },
        ],
      );
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      final result = await dataSource.getOpportunitySubscribers(
        opportunityId: 4,
        page: 1,
        size: 10,
      );

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/api/subscriber/subscribers/4');
      expect(request.queryParameters, {'page': 1, 'size': 10});
      expect(result, hasLength(1));
      final candidate = result.single.toEntity();
      expect(candidate.subscriptionId, 11);
      expect(candidate.athleteId, 7);
      expect(candidate.name, 'Matheus Silva');
      expect(candidate.username, 'matheus');
      expect(candidate.avatarUrl, 'https://example.com/avatar.png');
    });

    test('maps a server error to a friendly AppException', () async {
      final adapter = _CapturingAdapter(statusCode: 401);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.getOpportunitySubscribers(opportunityId: 4),
        throwsA(isA<AppException>()),
      );
    });
  });
}

Dio _dio(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'http://localhost/api'))
    ..httpClientAdapter = adapter;
}

class _CapturedRequest {
  const _CapturedRequest(
    this.method,
    this.path,
    this.body,
    this.queryParameters,
  );

  final String method;
  final String path;
  final String body;
  final Map<String, Object?> queryParameters;
}

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter({this.statusCode = 200, this.responseBody});

  final int statusCode;
  final Object? responseBody;
  final requests = <_CapturedRequest>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final bytes = <int>[];
    if (requestStream != null) {
      await for (final chunk in requestStream) {
        bytes.addAll(chunk);
      }
    }
    requests.add(
      _CapturedRequest(
        options.method,
        options.uri.path,
        _normalizeHeaders(latin1.decode(bytes)),
        options.queryParameters,
      ),
    );
    final payload = responseBody ??
        {'message': statusCode == 200 ? 'ok' : 'erro no servidor'};
    return ResponseBody.fromString(
      jsonEncode(payload),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  /// Multipart header names are case-insensitive; compare them lower-cased
  /// without touching the JSON payload.
  String _normalizeHeaders(String body) {
    return body.replaceAllMapped(
      RegExp(r'^content-type:', caseSensitive: false, multiLine: true),
      (_) => 'content-type:',
    );
  }

  @override
  void close({bool force = false}) {}
}
