/// Which side of the follow relation a list shows for a given user.
enum FollowListKind {
  followers('Seguidores', 'Nenhum seguidor ainda.'),
  following('Seguindo', 'Não segue ninguém ainda.');

  const FollowListKind(this.title, this.emptyMessage);

  final String title;
  final String emptyMessage;

  /// Route segment under `/profile/:userId/`.
  String get path => name;
}

/// Page size of the follow lists (`GET /follow/followers|following/{id}`).
const kFollowPageSize = 20;
