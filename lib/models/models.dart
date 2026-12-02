import 'package:flutter/material.dart';

import '../utils/bn_format.dart';

class District {
  final int id;
  final String name;

  const District({required this.id, required this.name});

  factory District.fromMap(Map<String, dynamic> m) =>
      District(id: (m['id'] as num).toInt(), name: m['name'] as String);
}

class AppUser {
  final String id;
  final String email;
  final String name;
  final String role; // 'user' or 'admin'
  final bool emailVerified;
  final bool blocked;

  const AppUser({
    required this.id,
    required this.email,
    required this.name,
    required this.role,
    required this.emailVerified,
    required this.blocked,
  });

  bool get isAdmin => role == 'admin' && !blocked;

  String get displayName => name.trim().isEmpty ? email : name;

  factory AppUser.fromMap(Map<String, dynamic> m) => AppUser(
        id: m['id'] as String,
        email: (m['email'] as String?) ?? '',
        name: (m['name'] as String?) ?? '',
        role: (m['role'] as String?) ?? 'user',
        emailVerified: (m['email_verified'] as bool?) ?? false,
        blocked: (m['blocked'] as bool?) ?? false,
      );
}

class Mahfil {
  final String id;
  final String createdBy;
  final int districtId;
  final String districtName;
  final String title;
  final String placeName;
  final double latitude;
  final double longitude;
  final DateTime date;
  final TimeOfDay startTime;
  final String? bannerUrl;

  const Mahfil({
    required this.id,
    required this.createdBy,
    required this.districtId,
    required this.districtName,
    required this.title,
    required this.placeName,
    required this.latitude,
    required this.longitude,
    required this.date,
    required this.startTime,
    this.bannerUrl,
  });

  /// The date has passed (today's mahfils are not expired).
  bool get isExpired => date.isBefore(today());

  bool get isToday => date == today();

  factory Mahfil.fromMap(Map<String, dynamic> m) {
    final dateParts = (m['mahfil_date'] as String).split('-');
    final timeParts = (m['start_time'] as String).split(':');
    final district = m['districts'];
    return Mahfil(
      id: m['id'] as String,
      createdBy: m['created_by'] as String,
      districtId: (m['district_id'] as num).toInt(),
      districtName: district is Map ? (district['name'] as String? ?? '') : '',
      title: m['title'] as String,
      placeName: m['place_name'] as String,
      latitude: (m['latitude'] as num).toDouble(),
      longitude: (m['longitude'] as num).toDouble(),
      date: DateTime(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
      ),
      startTime: TimeOfDay(
        hour: int.parse(timeParts[0]),
        minute: int.parse(timeParts[1]),
      ),
      bannerUrl: m['banner_url'] as String?,
    );
  }

  /// Google Maps directions link to the pin.
  Uri get directionsUri => Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$latitude,$longitude');

  String get shareText => [
        title,
        '${S2.place}: $placeName, $districtName',
        '${S2.date}: ${formatDate(date, withWeekday: true)}',
        '${S2.time}: ${formatTime(startTime)}',
        'Direction: https://www.google.com/maps/search/?api=1&query=$latitude,$longitude',
      ].join('\n');
}

/// Small labels used in share text (kept here to avoid a circular import).
class S2 {
  static const place = 'জায়গা';
  static const date = 'তারিখ';
  static const time = 'সময়';
}
