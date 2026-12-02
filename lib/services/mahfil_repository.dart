import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../models/models.dart';
import '../utils/bn_format.dart';

/// All talking to the database and image storage happens here.
class MahfilRepository {
  MahfilRepository._();
  static final instance = MahfilRepository._();

  SupabaseClient get _db => Supabase.instance.client;

  /// Bumped after any add/edit/delete so open lists reload.
  final ValueNotifier<int> changes = ValueNotifier(0);
  void _changed() => changes.value++;

  static const _select = '*, districts(name)';

  // ---------------------------------------------------------------- districts

  List<District>? _districts;

  Future<List<District>> districts() async {
    if (_districts != null) return _districts!;
    final rows = await _db.from('districts').select().order('id');
    _districts = rows.map(District.fromMap).toList();
    return _districts!;
  }

  // ----------------------------------------------------------------- mahfils

  /// Upcoming mahfils first (soonest at top), then expired ones
  /// (most recent first), as the design keeps expired mahfils in the list.
  Future<List<Mahfil>> list({
    int? districtId,
    String? query,
    DateTime? from,
    DateTime? to,
    String? createdBy,
    int limit = 300,
  }) async {
    final text = _clean(query);
    PostgrestFilterBuilder<PostgrestList> base() {
      var q = _db.from('mahfils').select(_select);
      if (districtId != null) q = q.eq('district_id', districtId);
      if (createdBy != null) q = q.eq('created_by', createdBy);
      if (from != null) q = q.gte('mahfil_date', ymd(from));
      if (to != null) q = q.lte('mahfil_date', ymd(to));
      if (text.isNotEmpty) {
        q = q.or('title.ilike.%$text%,place_name.ilike.%$text%');
      }
      return q;
    }

    final t = ymd(today());
    final upcomingRows = await base()
        .gte('mahfil_date', t)
        .order('mahfil_date', ascending: true)
        .order('start_time', ascending: true)
        .limit(limit);
    final expiredRows = await base()
        .lt('mahfil_date', t)
        .order('mahfil_date', ascending: false)
        .order('start_time', ascending: true)
        .limit(limit);
    return [
      ...upcomingRows.map(Mahfil.fromMap),
      ...expiredRows.map(Mahfil.fromMap),
    ];
  }

  /// Removes characters that would break the database search filter.
  String _clean(String? s) =>
      (s ?? '').replaceAll(RegExp(r'[,()%*:"\\]'), ' ').trim();

  Future<Mahfil?> get(String id) async {
    final row =
        await _db.from('mahfils').select(_select).eq('id', id).maybeSingle();
    return row == null ? null : Mahfil.fromMap(row);
  }

  Future<String> create({
    required int districtId,
    required String title,
    required String placeName,
    required double latitude,
    required double longitude,
    required DateTime date,
    required TimeOfDay startTime,
    required String bannerUrl,
  }) async {
    final uid = _db.auth.currentUser!.id;
    final row = await _db
        .from('mahfils')
        .insert({
          'created_by': uid,
          'district_id': districtId,
          'title': title.trim(),
          'place_name': placeName.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'mahfil_date': ymd(date),
          'start_time': hms(startTime),
          'banner_url': bannerUrl,
        })
        .select('id')
        .single();
    _changed();
    return row['id'] as String;
  }

  /// Only the fields given are changed.
  Future<void> update(String id, Map<String, dynamic> fields) async {
    if (fields.isEmpty) return;
    await _db.from('mahfils').update(fields).eq('id', id);
    _changed();
  }

  Future<void> delete(Mahfil m) async {
    await _db.from('mahfils').delete().eq('id', m.id);
    await deleteBanner(m.bannerUrl);
    _changed();
  }

  // ------------------------------------------------------------------ images

  Future<String> uploadBanner(Uint8List bytes, String fileName) async {
    final uid = _db.auth.currentUser!.id;
    var ext = fileName.contains('.')
        ? fileName.split('.').last.toLowerCase()
        : 'jpg';
    if (ext == 'jpeg') ext = 'jpg';
    if (!['jpg', 'png', 'webp'].contains(ext)) ext = 'jpg';
    final contentType = ext == 'jpg' ? 'image/jpeg' : 'image/$ext';
    final path = '$uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    final bucket = _db.storage.from(AppConfig.bannerBucket);
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    return bucket.getPublicUrl(path);
  }

  /// Best effort: removes an old banner file from storage.
  Future<void> deleteBanner(String? url) async {
    if (url == null) return;
    const marker = '/object/public/${AppConfig.bannerBucket}/';
    final i = url.indexOf(marker);
    if (i < 0) return;
    final path = Uri.decodeComponent(url.substring(i + marker.length));
    try {
      await _db.storage.from(AppConfig.bannerBucket).remove([path]);
    } catch (e) {
      debugPrint('Could not delete old banner: $e');
    }
  }

  // ------------------------------------------------------------------- admin

  Future<({int total, int today, int expired})> stats() async {
    final t = ymd(today());
    final total =
        await _db.from('mahfils').select('id').count(CountOption.exact);
    final todays = await _db
        .from('mahfils')
        .select('id')
        .eq('mahfil_date', t)
        .count(CountOption.exact);
    final expired = await _db
        .from('mahfils')
        .select('id')
        .lt('mahfil_date', t)
        .count(CountOption.exact);
    return (total: total.count, today: todays.count, expired: expired.count);
  }

  Future<List<AppUser>> users() async {
    final rows = await _db.from('users').select().order('created_at');
    return rows.map(AppUser.fromMap).toList();
  }

  Future<void> setRole(String userId, String role) =>
      _db.from('users').update({'role': role}).eq('id', userId);

  Future<void> setBlocked(String userId, bool blocked) =>
      _db.from('users').update({'blocked': blocked}).eq('id', userId);
}
