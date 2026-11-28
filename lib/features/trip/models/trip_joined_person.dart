class TripJoinedPerson {
  const TripJoinedPerson({required this.userId, required this.name, required this.initial, this.photoUrl});

  final String userId;
  final String name;
  final String initial;
  final String? photoUrl;

  ({String initial, String seed, String? photoUrl}) get avatar => (initial: initial, seed: userId, photoUrl: photoUrl);

  static TripJoinedPerson? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['userId'];
    if (id is! String || id.isEmpty) return null;
    final name = raw['name'] is String ? raw['name'] as String : '';
    final initial = raw['initial'] is String && (raw['initial'] as String).isNotEmpty
        ? raw['initial'] as String
        : (name.trim().isEmpty ? '' : name.trim()[0].toUpperCase());
    final photo = raw['photoUrl'] is String ? (raw['photoUrl'] as String).trim() : '';
    return TripJoinedPerson(userId: id, name: name, initial: initial, photoUrl: photo.isEmpty ? null : photo);
  }

  static List<TripJoinedPerson> listOf(Object? raw) => raw is List
      ? [
          for (final e in raw)
            if (tryParse(e) case final p?) p,
        ]
      : const <TripJoinedPerson>[];

  Map<String, dynamic> toJson() => {'userId': userId, 'name': name, 'initial': initial, 'photoUrl': photoUrl};
}
