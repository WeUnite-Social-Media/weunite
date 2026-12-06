import 'package:flutter_test/flutter_test.dart';
import 'package:weunite_mobile/features/feed/data/comment_models.dart';

Map<String, dynamic> _comment([Map<String, dynamic> extra = const {}]) => {
      'id': '4',
      'user': {
        'id': '2',
        'name': 'Ana',
        'username': 'ana',
        'email': 'ana@weunite.com',
        'role': 'ATHLETE',
      },
      'text': 'Boa!',
      'createdAt': '2026-09-26T10:00:00Z',
      ...extra,
    };

void main() {
  test('reads the like summary the comment listings send', () {
    final comment = CommentDto.fromJson(
      _comment({'likesCount': 3, 'likedByViewer': true}),
    ).toEntity();

    expect(comment.likesCount, 3);
    expect(comment.likedByViewer, isTrue);
  });

  test('a comment without the like summary still parses (0, not liked)', () {
    // Other endpoints, and APIs before the summary was added, omit both.
    final comment = CommentDto.fromJson(_comment()).toEntity();

    expect(comment.likesCount, 0);
    expect(comment.likedByViewer, isFalse);
  });
}
