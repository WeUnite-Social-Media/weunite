import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/opportunities/data/opportunity_models.dart';
import 'package:weunite_mobile/features/opportunities/domain/entities/opportunity.dart';

Map<String, dynamic> _json({Object? type}) {
  return {
    'id': 3,
    'title': 'Analista de desempenho',
    'description': 'Vaga para analista',
    'location': 'Sao Paulo, SP',
    'dateEnd': '2027-01-05',
    'createdAt': '2026-12-01T10:00:00',
    'company': {
      'id': '9',
      'name': 'Clube FC',
      'username': 'clubefc',
      'role': 'COMPANY',
      'email': 'clube@example.com',
    },
    'subscribersCount': 2,
    if (type != null) 'type': type,
  };
}

void main() {
  group('OpportunityType.fromApi', () {
    test('maps the API values', () {
      expect(OpportunityType.fromApi('TRYOUT'), OpportunityType.tryout);
      expect(OpportunityType.fromApi('JOB'), OpportunityType.job);
    });

    test('falls back to try-out for a missing or unknown value', () {
      expect(OpportunityType.fromApi(null), OpportunityType.tryout);
      expect(OpportunityType.fromApi('OUTRO'), OpportunityType.tryout);
    });

    test('exposes the API value and the tab label', () {
      expect(OpportunityType.tryout.apiValue, 'TRYOUT');
      expect(OpportunityType.job.apiValue, 'JOB');
      expect(OpportunityType.tryout.label, 'Peneiras');
      expect(OpportunityType.job.label, 'Vagas');
    });
  });

  group('OpportunityDto', () {
    test('parses the type of a job opening', () {
      final dto = OpportunityDto.fromJson(_json(type: 'JOB'));

      expect(dto.type, 'JOB');
      expect(dto.toEntity().type, OpportunityType.job);
    });

    test('an older response without type is a try-out', () {
      final dto = OpportunityDto.fromJson(_json());

      expect(dto.type, isNull);
      expect(dto.toEntity().type, OpportunityType.tryout);
    });
  });

  group('OpportunitySubscriberDto', () {
    test('turns the applicant into an entity', () {
      final dto = OpportunitySubscriberDto.fromJson({
        'id': 5,
        'athlete': {
          'id': '11',
          'name': 'Joao Atleta',
          'username': 'joao',
          'role': 'ATHLETE',
          'email': 'joao@example.com',
          'profileImg': 'https://cdn.example.com/joao.jpg',
          'position': 'Lateral',
        },
      });

      final entity = dto.toEntity();

      expect(entity.id, 5);
      expect(entity.athleteId, 11);
      expect(entity.name, 'Joao Atleta');
      expect(entity.username, 'joao');
      expect(entity.avatar, 'https://cdn.example.com/joao.jpg');
      expect(entity.position, 'Lateral');
    });
  });
}
