class UserProfile {
  final String uid;
  final String email;
  final String? displayName;
  final String? photoUrl;
  final String? bio;
  final List<String> photoUrls;
  final List<String> videoUrls;
  final DateTime createdAt;
  final DateTime? updatedAt;

  UserProfile({
    required this.uid,
    required this.email,
    this.displayName,
    this.photoUrl,
    this.bio,
    this.photoUrls = const [],
    this.videoUrls = const [],
    required this.createdAt,
    this.updatedAt,
  });

  // Convert UserProfile to JSON for Firestore
  Map<String, dynamic> toJson() => {
    'uid': uid,
    'email': email,
    'displayName': displayName,
    'photoUrl': photoUrl,
    'bio': bio,
    'photoUrls': photoUrls,
    'videoUrls': videoUrls,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt?.toIso8601String(),
  };

  // Create UserProfile from JSON
  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
    uid: json['uid'] ?? '',
    email: json['email'] ?? '',
    displayName: json['displayName'],
    photoUrl: json['photoUrl'],
    bio: json['bio'],
    photoUrls: List<String>.from(json['photoUrls'] ?? []),
    videoUrls: List<String>.from(json['videoUrls'] ?? []),
    createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
    updatedAt: json['updatedAt'] != null ? DateTime.parse(json['updatedAt']) : null,
  );

  // Copy with method for creating modified copies
  UserProfile copyWith({
    String? uid,
    String? email,
    String? displayName,
    String? photoUrl,
    String? bio,
    List<String>? photoUrls,
    List<String>? videoUrls,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) =>
      UserProfile(
        uid: uid ?? this.uid,
        email: email ?? this.email,
        displayName: displayName ?? this.displayName,
        photoUrl: photoUrl ?? this.photoUrl,
        bio: bio ?? this.bio,
        photoUrls: photoUrls ?? this.photoUrls,
        videoUrls: videoUrls ?? this.videoUrls,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
      );
}
