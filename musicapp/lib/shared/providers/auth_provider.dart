import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../services/supabase_service.dart';

final supabaseServiceProvider = Provider<SupabaseService>((ref) {
  return SupabaseService();
});

final authStateProvider = StreamProvider<AuthState>((ref) {
  final service = ref.watch(supabaseServiceProvider);
  return service.authStateChanges ?? const Stream.empty();
});

final currentUserProvider = Provider<User?>((ref) {
  final authState = ref.watch(authStateProvider);
  return authState.when(
    // stream data may lag behind the actual client state — fall back to
    // the synchronously-updated client user when session is null
    data: (state) => state.session?.user ?? SupabaseService().currentUser,
    loading: () => SupabaseService().currentUser,
    error: (_, __) => SupabaseService().currentUser,
  );
});

/// Whether the user has completed onboarding (reads SharedPreferences).
/// Invalidate this after onboarding completes so the router re-evaluates.
final onboardingDoneProvider = FutureProvider<bool>((ref) async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getBool('has_completed_onboarding') ?? false;
});

final userProfileProvider = FutureProvider<UserProfile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;

  final supabase = ref.watch(supabaseServiceProvider);
  try {
    final data = await supabase.client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (data == null) return null;
    return UserProfile.fromJson(data);
  } catch (_) {
    // Fallback: build from auth metadata
    return UserProfile(
      id: user.id,
      username: user.userMetadata?['username'] as String?,
      displayName: user.userMetadata?['display_name'] as String? ??
          user.userMetadata?['full_name'] as String?,
      avatarUrl: user.userMetadata?['avatar_url'] as String?,
    );
  }
});
