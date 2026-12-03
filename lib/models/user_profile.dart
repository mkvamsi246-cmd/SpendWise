/// Normalizes a profile name for storage key generation and lookups.
String normalizeProfileName(String name) => name.trim().toLowerCase();

/// Represents a passwordless local SpendWise user profile.
class UserProfile {
  const UserProfile({
    required this.name,
    required this.createdAt,
  });

  final String name;
  final DateTime createdAt;

  String get normalizedName => normalizeProfileName(name);

  UserProfile copyWith({
    String? name,
    DateTime? createdAt,
  }) {
    return UserProfile(
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'createdAt': createdAt.toIso8601String(),
      };

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final String rawName = (json['name'] as String? ?? '').trim();
    final String? rawDate = json['createdAt'] as String?;
    return UserProfile(
      name: rawName,
      createdAt:
          rawDate != null ? (DateTime.tryParse(rawDate) ?? DateTime.now()) : DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfile &&
        other.name == name &&
        other.createdAt == createdAt;
  }

  @override
  int get hashCode => Object.hash(name, createdAt);
}
