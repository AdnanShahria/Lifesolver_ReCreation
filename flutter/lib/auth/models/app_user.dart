/// Authenticated user profile returned by `/api/auth/*`.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.isVerified = false,
    this.avatarUrl,
  });

  final String id;
  final String name;
  final String email;
  final bool isVerified;
  final String? avatarUrl;

  factory AppUser.fromJson(Map<String, dynamic> json) {
    final rawVerified = json['isVerified'];
    final bool verified;
    if (rawVerified is bool) {
      verified = rawVerified;
    } else if (rawVerified is num) {
      verified = rawVerified != 0;
    } else if (rawVerified is String) {
      verified = rawVerified.toLowerCase() == 'true' || rawVerified == '1';
    } else {
      verified = false;
    }

    final avatar = json['avatarUrl']?.toString().trim();

    return AppUser(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      isVerified: verified,
      avatarUrl: (avatar != null && avatar.isNotEmpty) ? avatar : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'isVerified': isVerified,
      'avatarUrl': avatarUrl,
    };
  }

  AppUser copyWith({
    String? id,
    String? name,
    String? email,
    bool? isVerified,
    String? avatarUrl,
    bool clearAvatarUrl = false,
  }) {
    return AppUser(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      isVerified: isVerified ?? this.isVerified,
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
    );
  }

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return email.isNotEmpty ? email[0].toUpperCase() : '?';
    }
    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppUser &&
        other.id == id &&
        other.name == name &&
        other.email == email &&
        other.isVerified == isVerified &&
        other.avatarUrl == avatarUrl;
  }

  @override
  int get hashCode => Object.hash(id, name, email, isVerified, avatarUrl);
}
