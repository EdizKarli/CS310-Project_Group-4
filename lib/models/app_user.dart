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
    // Support both `handle` and legacy `username` keys from older documents.
    final String rawHandle =
        (map['handle'] as String? ?? map['username'] as String? ?? '').trim();

    // Fall back to the email prefix or a safe default if no handle is stored.
    final String cleanHandle = normalizeHandle(
      rawHandle.isNotEmpty
          ? rawHandle
          : (rawEmail.contains('@')
              ? rawEmail.split('@').first
              : 'cinedeb_user'),
    );

    return AppUser(
      // Prefer the Firestore document ID (`uid`), falling back to the map field.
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

  /// Firebase Authentication user ID (also used as the Firestore document ID).
  final String uid;

  /// Normalized user handle stored without a leading `@`.
  final String handle;

  /// Registered email address associated with this account.
  final String email;

  /// Timestamp when the account was created.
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
      // Stored separately so Firestore can query handle uniqueness case-insensitively.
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

  /// Returns a copy of this [AppUser] with any provided fields replaced.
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

  /// Parses Firestore `Timestamp`, `DateTime`, epoch milliseconds, or ISO
  /// strings, falling back to `DateTime.now()` on missing or invalid values.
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
