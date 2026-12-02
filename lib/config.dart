/// Values passed in at build/run time, e.g.
///   flutter run --dart-define=SUPABASE_URL=https://xxxx.supabase.co \
///               --dart-define=SUPABASE_ANON_KEY=eyJ...
/// The anon key is safe to ship in the app: row-level security in the
/// database decides what each user may do.
class AppConfig {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

  static bool get isConfigured =>
      supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

  /// Storage bucket for banner images (created by supabase/schema.sql).
  static const bannerBucket = 'banners';

  /// Centre of Bangladesh, used when the map has no pin yet.
  static const defaultLat = 23.685;
  static const defaultLng = 90.3563;
}
