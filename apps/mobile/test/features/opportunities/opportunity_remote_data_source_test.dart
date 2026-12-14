import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/core/error/app_exception.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_remote_data_source.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';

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
          '"skills":[{"name":"Velocidade"},{"name":"Passe"}],'
          '"type":"TRYOUT"}',
        ),
      );
    });

    test('sends the job type when publishing a job opening', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.createOpportunity(
        companyId: 7,
        title: 'Analista de desempenho',
        description: 'Vaga para analista',
        location: 'Sao Paulo, SP',
        dateEnd: DateTime(2026, 12, 1),
        skills: ['Analise de desempenho'],
        type: OpportunityType.job,
      );

      expect(adapter.requests.single.body, contains('"type":"JOB"'));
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

    test('maps a server error to a friendly AppException (create)', () async {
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

  group('OpportunityRemoteDataSource.getOpportunities', () {
    test('asks for the try-out type and a page of 20 by default', () async {
      final adapter = _CapturingAdapter(responseBody: const []);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.getOpportunities();

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/api/opportunities/get');
      expect(request.query, contains('type=TRYOUT'));
      expect(request.query, contains('page=0'));
      expect(request.query, contains('size=20'));
    });

    test('asks for job openings and the requested page', () async {
      final adapter = _CapturingAdapter(responseBody: const []);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.getOpportunities(page: 2, type: OpportunityType.job);

      final request = adapter.requests.single;
      expect(request.query, contains('type=JOB'));
      expect(request.query, contains('page=2'));
    });
  });

  group('OpportunityRemoteDataSource.updateOpportunity', () {
    test('PUTs plain JSON to /opportunities/update/{companyId}/{id}', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.updateOpportunity(
        companyId: 7,
        opportunityId: 42,
        title: 'Peneira sub-20',
        description: 'Nova descricao da peneira',
        location: 'Sao Paulo, SP',
        dateEnd: DateTime(2027, 1, 5),
        skills: ['Velocidade', '  '],
      );

      final request = adapter.requests.single;
      expect(request.method, 'PUT');
      expect(request.path, '/api/opportunities/update/7/42');
      expect(
        request.body,
        '{"title":"Peneira sub-20","description":"Nova descricao da '
        'peneira","location":"Sao Paulo, SP","dateEnd":"2027-01-05",'
        '"skills":[{"name":"Velocidade"}]}',
      );
    });

    test('maps a server error to an AppException', () async {
      final adapter = _CapturingAdapter(statusCode: 403);
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await expectLater(
        dataSource.updateOpportunity(
          companyId: 7,
          opportunityId: 42,
          title: 'T',
          description: 'D',
          location: 'L',
          dateEnd: DateTime(2027, 1, 5),
          skills: const ['A'],
        ),
        throwsA(isA<AppException>()),
      );
    });
  });

  group('OpportunityRemoteDataSource.deleteOpportunity', () {
    test('DELETEs /opportunities/delete/{companyId}/{id}', () async {
      final adapter = _CapturingAdapter();
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      await dataSource.deleteOpportunity(companyId: 7, opportunityId: 42);

      final request = adapter.requests.single;
      expect(request.method, 'DELETE');
      expect(request.path, '/api/opportunities/delete/7/42');
    });
  });

  group('OpportunityRemoteDataSource.getSubscribers', () {
    test('GETs the applicants of the opportunity and decodes the athlete',
        () async {
      final adapter = _CapturingAdapter(
        responseBody: [
          {
            'id': 5,
            'athlete': {
              'id': '11',
              'name': 'Joao Atleta',
              'username': 'joao',
              'role': 'ATHLETE',
              'email': 'joao@example.com',
              'position': 'Lateral',
            },
          },
        ],
      );
      final dataSource = OpportunityRemoteDataSource(_dio(adapter));

      final subscribers =
          await dataSource.getSubscribers(opportunityId: 42, page: 1);

      final request = adapter.requests.single;
      expect(request.method, 'GET');
      expect(request.path, '/api/subscriber/subscribers/42');
      expect(request.query, contains('page=1'));
      expect(subscribers.single.id, 5);
      expect(subscribers.single.athlete.username, 'joao');
      final entity = subscribers.single.toEntity();
      expect(entity.athleteId, 11);
      expect(entity.position, 'Lateral');
    });
  });
}

Dio _dio(HttpClientAdapter adapter) {
  return Dio(BaseOptions(baseUrl: 'http://localhost/api'))
    ..httpClientAdapter = adapter;
}

class _CapturedRequest {
  const _CapturedRequest(this.method, this.path, this.body, this.query);

  final String method;
  final String path;
  final String body;
  final String query;
}

class _CapturingAdapter implements HttpClientAdapter {
  _CapturingAdapter({this.statusCode = 200, this.responseBody});

  final int statusCode;

  /// JSON the fake server answers with; a generic message when null.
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
        options.uri.query,
      ),
    );
    return ResponseBody.fromString(
      jsonEncode(
        responseBody ??
            {'message': statusCode == 200 ? 'ok' : 'erro no servidor'},
      ),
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
