import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Signed URLs for employee photos (private `employee-photos` bucket).
///
/// Shared by every feature that shows an employee avatar, so the signing
/// logic lives in one place. A photo problem must never break a screen, so
/// every method degrades to "no photo" instead of throwing.
class EmployeePhotoSigner {
  const EmployeePhotoSigner(this._client);

  final SupabaseClient _client;

  static const String bucket = 'employee-photos';
  static const int _expiresInSeconds = 3600;

  /// `photo_path` -> signed URL, in one batch call. Empty paths are ignored.
  Future<Map<String, String>> signPaths(Iterable<String?> paths) async {
    final unique = <String>{
      for (final p in paths)
        if (p != null && p.isNotEmpty) p,
    }.toList();
    if (unique.isEmpty) return {};
    try {
      final signed = await _client.storage
          .from(bucket)
          .createSignedUrls(unique, _expiresInSeconds);
      // Same order as [unique].
      return {
        for (var i = 0; i < signed.length && i < unique.length; i++)
          unique[i]: signed[i].signedUrl,
      };
    } catch (e) {
      if (kDebugMode) debugPrint('[storage] signing photo urls failed: $e');
      return {};
    }
  }

  /// `employee id` -> signed URL, for rows that only carry an employee id
  /// (e.g. results of an RPC). Employees without a photo are left out.
  Future<Map<String, String>> urlsByEmployeeId(Iterable<String> ids) async {
    final wanted = ids.toSet();
    if (wanted.isEmpty) return {};
    try {
      final rows = await _client
          .from('employees')
          .select('id, photo_path')
          .not('photo_path', 'is', null);
      final mine = [
        for (final r in rows)
          if (wanted.contains(r['id'])) r,
      ];
      final urls = await signPaths(mine.map((r) => r['photo_path'] as String?));
      return {
        for (final r in mine)
          if (urls[r['photo_path']] != null)
            r['id'] as String: urls[r['photo_path']]!,
      };
    } catch (e) {
      if (kDebugMode) debugPrint('[storage] loading employee photos failed: $e');
      return {};
    }
  }
}
