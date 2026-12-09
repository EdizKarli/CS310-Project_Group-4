import 'package:cloud_firestore/cloud_firestore.dart';

/// Safe converters used by every model's `fromMap` / `fromJson`.
///
/// Firestore documents are plain maps, so any field can be missing, `null`
/// or stored with an unexpected type. 
/// These helpers never throw: when a value cannot be read they
/// return the given fallback, so a bad document can never crash the app.
abstract final class Parse {
  /// Reads text. Numbers and booleans are turned into text; anything else
  /// (including `null`) returns [fallback].
  static String string(Object? value, {String fallback = ''}) {
    if (value is String) return value;
    if (value is num || value is bool) return value.toString();
    return fallback;
  }

  /// Like [string], but returns `null` instead of an empty or missing value.
  /// Used for optional fields such as a poster URL.
  static String? optionalString(Object? value) {
    final String text = string(value).trim();
    return text.isEmpty ? null : text;
  }

  /// Reads a whole number from an int, a double (rounded down) or numeric
  /// text such as `"1999"`.
  static int integer(Object? value, {int fallback = 0}) {
    if (value is int) return value;
    if (value is num) return value.isFinite ? value.toInt() : fallback;
    if (value is String) {
      final String text = value.trim();
      return int.tryParse(text) ?? double.tryParse(text)?.toInt() ?? fallback;
    }
    return fallback;
  }

  /// Reads a decimal number from a num or numeric text.
  static double decimal(Object? value, {double fallback = 0}) {
    if (value is num) return value.isFinite ? value.toDouble() : fallback;
    if (value is String) return double.tryParse(value.trim()) ?? fallback;
    return fallback;
  }

  /// Reads a list of text values. Entries that are not text are skipped, so
  /// `["Drama", null, 5]` becomes `["Drama"]`.
  static List<String> stringList(Object? value) {
    if (value is! Iterable<Object?>) return <String>[];
    return List<String>.unmodifiable(value.whereType<String>());
  }

  /// Reads a date from a Firestore [Timestamp], a [DateTime], milliseconds
  /// since 1970 or ISO-8601 text such as `"2026-12-05T15:53:16.000"`.
  /// Returns `null` when the value is missing or cannot be read.
  static DateTime? optionalDate(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value.trim());
    return null;
  }

  /// Like [optionalDate], but falls back to the current time.
  static DateTime date(Object? value) => optionalDate(value) ?? DateTime.now();

  /// Converts a date for a Firestore document ([toMap]-style output).
  static Timestamp? toTimestamp(DateTime? date) =>
      date == null ? null : Timestamp.fromDate(date);

  /// Converts a date for plain JSON ([toJson]-style output).
  static String? toIsoString(DateTime? date) => date?.toIso8601String();
}
