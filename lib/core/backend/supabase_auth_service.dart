import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

class SupabaseAuthService {
  static const redirectUrl = 'com.hzyazilim.novelis://login-callback/';

  bool get isConfigured => SupabaseConfig.isConfigured;

  bool get isSignedIn {
    if (!SupabaseConfig.isConfigured) return false;
    return Supabase.instance.client.auth.currentSession != null;
  }

  Future<void> signInWithGoogle() async {
    if (!SupabaseConfig.isConfigured) {
      throw StateError('Supabase bağlantı ayarları yapılmamış.');
    }
    await Supabase.instance.client.auth.signInWithOAuth(
      OAuthProvider.google,
      redirectTo: redirectUrl,
    );
  }

  Future<void> signOut() async {
    if (!SupabaseConfig.isConfigured) return;
    await Supabase.instance.client.auth.signOut();
  }
}
