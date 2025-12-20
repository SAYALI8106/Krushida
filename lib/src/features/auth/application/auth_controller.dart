import 'dart:async';
import 'package:flutter/foundation.dart';

// Use package imports so paths are always correct
import 'package:krushida/src/features/auth/data/auth_repository.dart';
import 'package:krushida/src/core/constants/strings.dart';

enum LoginMode { phone, email }

/// Simple user model for auth state.
/// Later you can replace / extend this with your real user model.
class KrushidaUser {
  final bool profileCompleted;

  KrushidaUser({required this.profileCompleted});
}

class AuthController extends ChangeNotifier {
  final AuthRepository _repository;

  AuthController(this._repository);

  // ---------------------------
  // STATE
  // ---------------------------
  LoginMode _mode = LoginMode.phone;
  LoginMode get mode => _mode;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  // Last phone verification id (for phone OTP)
  String? _lastVerificationId;
  String? get lastVerificationId => _lastVerificationId;

  // Store last used phone / email for resend
  String? _lastPhoneNumber; // formatted: +91xxxxxxxxxx
  String? _lastEmail;

  // Current authenticated user (for profileCompleted flag)
  KrushidaUser? _currentUser;
  KrushidaUser? get currentUser => _currentUser;

  // ---------------------------
  // MODE SWITCH
  // ---------------------------
  void switchToPhone() {
    _mode = LoginMode.phone;
    _clearError();
    notifyListeners();
  }

  void switchToEmail() {
    _mode = LoginMode.email;
    _clearError();
    notifyListeners();
  }

  // ---------------------------
  // PHONE OTP FLOW – SEND
  // ---------------------------
  ///
  /// Ensures loader is visible for at least 4 seconds.
  ///
  Future<void> startPhoneOtpFlow({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
  }) async {
    final trimmed = phoneNumber.trim();

    if (trimmed.length != 10) {
      _setError(AppStrings.invalidPhoneErrorMr);
      return;
    }

    final formatted = '+91$trimmed';
    _lastPhoneNumber = formatted; // store for resend

    _setLoading(true);
    final stopwatch = Stopwatch()..start();

    // Completer to capture repository's onCodeSent callback (if it fires)
    final completer = Completer<String?>();

    // Call repository (keeps your original await pattern)
    final result = await _repository.sendOtpToPhone(
      phoneNumber: formatted,
      onCodeSent: (verificationId) {
        _lastVerificationId = verificationId;
        if (!completer.isCompleted) completer.complete(verificationId);
      },
    );

    // Wait for the callback to fire (or fallback to stored _lastVerificationId)
    String? verificationIdFromCallback;
    try {
      verificationIdFromCallback = await completer.future.timeout(
        const Duration(seconds: 30),
      );
    } catch (_) {
      // Timeout or not completed — fallback to whatever we have
      verificationIdFromCallback = _lastVerificationId;
    }

    // Ensure loader stays visible for at least 4 seconds total
    final elapsed = stopwatch.elapsed;
    if (elapsed < const Duration(seconds: 4)) {
      await Future.delayed(const Duration(seconds: 4) - elapsed);
    }

    _setLoading(false);

    if (result.status == AuthStatus.success) {
      _clearError();
      if (verificationIdFromCallback != null) {
        onCodeSent(verificationIdFromCallback);
      } else {
        // No verification id available — surface safe error
        _setError(result.message ?? AppStrings.genericErrorMr);
      }
    } else {
      _setError(result.message ?? AppStrings.genericErrorMr);
    }
  }

  // ---------------------------
  // EMAIL FLOW – SEND MAGIC LINK
  // ---------------------------
  ///
  /// NOTE: This is currently using Firebase "sign in with email link"
  /// (magic link). It does NOT go through OtpVerificationPage.
  ///
  /// Ensures loader visible for at least 4 seconds.
  Future<void> startEmailOtpFlow({
    required String email,
    required void Function(String token) onCodeSent,
  }) async {
    final trimmed = email.trim();

    if (trimmed.isEmpty || !trimmed.contains('@')) {
      _setError(AppStrings.invalidEmailErrorMr);
      return;
    }

    _lastEmail = trimmed; // store for resend
    _setLoading(true);
    final stopwatch = Stopwatch()..start();

    final result = await _repository.sendOtpToEmail(email: trimmed);

    // Ensure loader visible for at least 4 seconds
    final elapsed = stopwatch.elapsed;
    if (elapsed < const Duration(seconds: 4)) {
      await Future.delayed(const Duration(seconds: 4) - elapsed);
    }

    _setLoading(false);

    if (result.status == AuthStatus.success) {
      _clearError();
      // For now we pass the email back as a token / reference
      onCodeSent(trimmed);
    } else {
      _setError(result.message ?? AppStrings.genericErrorMr);
    }
  }

  // ---------------------------
  // OTP VERIFY (PHONE ONLY)
  // ---------------------------
  /// Called from OtpVerificationPage for PHONE OTP.
  /// Returns true if verification succeeded.
  Future<bool> verifyOtp({
    required String verificationId,
    required String otpCode,
  }) async {
    _setLoading(true);

    final result = await _repository.verifyOtp(
      verificationId: verificationId,
      otpCode: otpCode,
    );

    _setLoading(false);

    if (result.status == AuthStatus.success) {
      _clearError();

      // TODO: Map real user profile from Firestore.
      // For now assume: first login = profile not completed.
      _currentUser ??= KrushidaUser(profileCompleted: false);

      return true;
    } else {
      _setError(result.message ?? AppStrings.genericErrorMr);
      return false;
    }
  }

  // ---------------------------
  // RESEND OTP (PHONE / EMAIL)
  // ---------------------------
  ///
  /// Resend OTP / magic link based on mode.
  /// - For phone: re-use last phone number via sendOtpToPhone
  /// - For email: re-use last email via sendOtpToEmail
  ///
  /// Ensures loader visible for at least 4 seconds for consistent UX.
  Future<void> resendOtp({required String mode}) async {
    _setLoading(true);
    final stopwatch = Stopwatch()..start();

    AuthResult result;

    if (mode == 'phone') {
      if (_lastPhoneNumber == null) {
        _setLoading(false);
        _setError(AppStrings.genericErrorMr);
        return;
      }

      final completer = Completer<String?>();

      result = await _repository.sendOtpToPhone(
        phoneNumber: _lastPhoneNumber!,
        onCodeSent: (verificationId) {
          _lastVerificationId = verificationId;
          if (!completer.isCompleted) completer.complete(verificationId);
        },
      );

      // Wait briefly for onCodeSent (or fallback); don't hang forever
      try {
        await completer.future.timeout(const Duration(seconds: 30));
      } catch (_) {
        // ignore and continue
      }
    } else if (mode == 'email') {
      if (_lastEmail == null) {
        _setLoading(false);
        _setError(AppStrings.genericErrorMr);
        return;
      }

      result = await _repository.sendOtpToEmail(email: _lastEmail!);
    } else {
      _setLoading(false);
      _setError(AppStrings.genericErrorMr);
      return;
    }

    // Ensure minimum 4s of loading for consistent UX
    final elapsed = stopwatch.elapsed;
    if (elapsed < const Duration(seconds: 4)) {
      await Future.delayed(const Duration(seconds: 4) - elapsed);
    }

    _setLoading(false);

    if (result.status == AuthStatus.success) {
      _clearError();
    } else {
      _setError(result.message ?? AppStrings.genericErrorMr);
    }
  }

  // ---------------------------
  // HELPERS
  // ---------------------------
  void clearError() => _clearError();

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String message) {
    _errorMessage = message;
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
