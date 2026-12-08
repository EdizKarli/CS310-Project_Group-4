import 'package:cloud_firestore/cloud_firestore.dart';

/// Represents a registered CineDeb user stored in Firestore (`users/{uid}`).
class AppUser {
  const AppUser({
    required this.uid,
    required this.handle,
    required this.email,
    required this.createdAt,
  });

  /// Builds an [AppUser] from a Firestore document map, safely falling back
  /// when any field is missing, null, or has an unexpected type.
  factory AppUser.fromMap(String uid, Map<String, dynamic> map) {
    final String rawEmail = (map['email'] as String?)?.trim() ?? '';
    final String rawHandle =
        (map['handle'] as String? ?? map['username'] as String? ?? '').trim();

    final String cleanHandle = normalizeHandle(
      rawHandle.isNotEmpty
          ? rawHandle
          : (rawEmail.contains('@')
              ? rawEmail.split('@').first
              : 'cinedeb_user'),
    );

    return AppUser(
      uid: uid.isNotEmpty ? uid : (map['uid'] as String? ?? ''),
      handle: cleanHandle,
      email: rawEmail,
      createdAt: _parseDate(map['createdAt']),
    );
  }

  /// Builds an [AppUser] from a JSON map.
  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser.fromMap(json['uid'] as String? ?? '', json);
  }

  final String uid;
  final String handle;
  final String email;
  final DateTime createdAt;

  /// Handle formatted with a single leading `@` (e.g. `@cinedeb_user`).
  String get displayHandle => '@$handle';

  /// Strips leading `@` characters and surrounding whitespace so handles are
  /// stored consistently.
  static String normalizeHandle(String raw) {
    String cleaned = raw.trim();
    while (cleaned.startsWith('@')) {
      cleaned = cleaned.substring(1).trim();
    }
    return cleaned.isEmpty ? 'cinedeb_user' : cleaned;
  }

  /// Converts this user to a Firestore document map.
  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      'uid': uid,
      'handle': handle,
      'handleLower': handle.toLowerCase(),
      'email': email,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  /// Converts this user to a plain JSON-serializable map.
  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'uid': uid,
      'handle': handle,
      'email': email,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  AppUser copyWith({
    String? uid,
    String? handle,
    String? email,
    DateTime? createdAt,
  }) {
    return AppUser(
      uid: uid ?? this.uid,
      handle: handle != null ? normalizeHandle(handle) : this.handle,
      email: email ?? this.email,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime _parseDate(Object? value) {
    if (value is Timestamp) {
      return value.toDate();
    }
    if (value is DateTime) {
      return value;
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    return DateTime.now();
  }
}
