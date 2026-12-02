import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/models.dart';
import '../strings.dart';

/// Holds who is logged in and their role. Screens rebuild when it changes.
class AuthController extends ChangeNotifier {
  final SupabaseClient _db = Supabase.instance.client;
  StreamSubscription<AuthState>? _sub;

  AppUser? profile;
  bool _wasBlocked = false;

  bool get isLoggedIn => _db.auth.currentSession != null && profile != null;
  bool get isAdmin => profile?.isAdmin ?? false;
  String? get userId => profile?.id;

  Future<void> init() async {
    _sub = _db.auth.onAuthStateChange.listen((data) {
      switch (data.event) {
        case AuthChangeEvent.signedOut:
          profile = null;
          notifyListeners();
        case AuthChangeEvent.signedIn:
        case AuthChangeEvent.userUpdated:
          _loadProfile();
        default:
          break;
      }
    });
    if (_db.auth.currentSession != null) {
      await _loadProfile();
    }
  }

  Future<void> refresh() => _loadProfile();

  Future<void> _loadProfile() async {
    final uid = _db.auth.currentUser?.id;
    if (uid == null) {
      profile = null;
      notifyListeners();
      return;
    }
    try {
      final row =
          await _db.from('users').select().eq('id', uid).maybeSingle();
      profile = row == null ? null : AppUser.fromMap(row);
    } catch (_) {
      // Keep the old profile if the network failed.
    }
    if (profile?.blocked == true) {
      _wasBlocked = true;
      profile = null;
      await _db.auth.signOut();
    }
    notifyListeners();
  }

  /// Returns an error message, or null on success.
  Future<String?> signIn(String email, String password) async {
    _wasBlocked = false;
    try {
      await _db.auth.signInWithPassword(email: email.trim(), password: password);
      await _loadProfile();
      if (_wasBlocked) return S.blocked;
      if (profile == null) return S.genericError;
      return null;
    } on AuthException catch (e) {
      final msg = e.message.toLowerCase();
      if (msg.contains('not confirmed')) return S.emailNotVerified;
      if (msg.contains('invalid')) return S.wrongLogin;
      return e.message;
    } catch (_) {
      return S.genericError;
    }
  }

  Future<String?> signUp(String name, String email, String password) async {
    try {
      await _db.auth.signUp(
        email: email.trim(),
        password: password,
        data: {'name': name.trim()},
      );
      // With "Confirm email" on, no session is created until verified.
      if (_db.auth.currentSession != null) {
        await _db.auth.signOut();
      }
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return S.genericError;
    }
  }

  Future<String?> sendResetCode(String email) async {
    try {
      await _db.auth.resetPasswordForEmail(email.trim());
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return S.genericError;
    }
  }

  Future<String?> resetPassword(
      String email, String code, String newPassword) async {
    try {
      await _db.auth.verifyOTP(
        email: email.trim(),
        token: code.trim(),
        type: OtpType.recovery,
      );
    } on AuthException {
      return S.badCode;
    } catch (_) {
      return S.genericError;
    }
    try {
      await _db.auth.updateUser(UserAttributes(password: newPassword));
      await _loadProfile();
      return null;
    } on AuthException catch (e) {
      return e.message;
    } catch (_) {
      return S.genericError;
    }
  }

  Future<String?> updateName(String name) async {
    final uid = userId;
    if (uid == null) return S.loginRequired;
    try {
      await _db.from('users').update({'name': name.trim()}).eq('id', uid);
      await _loadProfile();
      return null;
    } catch (_) {
      return S.genericError;
    }
  }

  Future<void> signOut() async {
    await _db.auth.signOut();
    profile = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

/// Makes the [AuthController] available to every screen.
class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  /// Use in build(): rebuilds when login state changes.
  static AuthController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;

  /// Use in callbacks: no rebuild subscription.
  static AuthController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AuthScope>()!.notifier!;
}
