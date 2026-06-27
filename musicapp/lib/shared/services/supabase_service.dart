import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

// Set these via --dart-define at build time:
//   flutter run --dart-define=SUPABASE_URL=https://xxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
const _supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');

class SupabaseService {
  static final SupabaseService _instance = SupabaseService._internal();
  factory SupabaseService() => _instance;
  SupabaseService._internal();

  bool _initialized = false;

  /// Call once at app startup before using any other method.
  Future<void> initialize() async {
    if (_supabaseUrl == 'YOUR_SUPABASE_URL') {
      debugPrint('[WARNING] Supabase not configured. Auth and cloud sync disabled.');
      debugPrint('   Set _supabaseUrl and _supabaseAnonKey in supabase_service.dart');
      return;
    }
    await Supabase.initialize(
      url: _supabaseUrl,
      // ignore: deprecated_member_use
      anonKey: _supabaseAnonKey,
    );
    _initialized = true;
  }

  SupabaseClient? get _client => _initialized ? Supabase.instance.client : null;

  /// Returns the Supabase client. Throws a [StateError] if Supabase has not
  /// been configured yet (placeholders still set). Callers that need to be
  /// resilient should check [_initialized] or catch [StateError].
  SupabaseClient get client {
    final c = _client;
    if (c == null) throw StateError('Supabase is not initialized. Set _supabaseUrl and _supabaseAnonKey.');
    return c;
  }

  User? get currentUser => _client?.auth.currentUser;

  String? get accessToken => _client?.auth.currentSession?.accessToken;

  Stream<AuthState>? get authStateChanges => _client?.auth.onAuthStateChange;

  Future<void> signInWithEmail(String email, String password) async {
    await client.auth.signInWithPassword(email: email, password: password);
  }

  Future<void> signUpWithEmail(
      String email, String password, String username) async {
    await client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
    // DB trigger handle_new_user() auto-creates the profiles row
  }

  Future<void> signInWithGoogle() async {
    await client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: 'resonance://auth/callback',
    );
  }

  Future<void> signOut() async {
    await client.auth.signOut();
  }

  Future<void> updateProfile({
    String? username,
    String? displayName,
    String? avatarUrl,
  }) async {
    final user = currentUser;
    if (user == null) return;

    final updates = <String, dynamic>{'id': user.id};
    if (username != null) updates['username'] = username;
    if (displayName != null) updates['display_name'] = displayName;
    if (avatarUrl != null) updates['avatar_url'] = avatarUrl;

    await client.from('profiles').upsert(updates);
  }
}
