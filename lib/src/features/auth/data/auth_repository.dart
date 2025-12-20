// lib/src/features/auth/data/auth_repository.dart

import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/services/firebase_service.dart';

enum AuthStatus { success, failure }

class AuthResult {
  final AuthStatus status;
  final String? message;

  AuthResult({required this.status, this.message});
}

class AuthRepository {
  final FirebaseService _firebaseService;

  AuthRepository() : _firebaseService = FirebaseService.instance;

  // ---------------------------
  // PHONE OTP (SMS)
  // ---------------------------
  Future<AuthResult> sendOtpToPhone({
    required String phoneNumber,
    required void Function(String verificationId) onCodeSent,
  }) async {
    try {
      await _firebaseService.auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (PhoneAuthCredential credential) async {
          // Optional: try auto sign-in (silent success path)
          try {
            await _firebaseService.auth.signInWithCredential(credential);
          } catch (_) {
            // ignore auto sign-in failures (we still rely on codeSent)
          }
        },
        verificationFailed: (FirebaseAuthException e) {
          // verificationFailed is sync callback — surface as exception via throw
          throw e;
        },
        codeSent: (String verificationId, int? resendToken) {
          onCodeSent(verificationId);
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          // Auto retrieval timed out — verificationId available here too.
        },
      );

      return AuthResult(status: AuthStatus.success);
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: _mapFirebaseError(e),
      );
    } catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: 'काहीतरी चूक झाली. कृपया पुन्हा प्रयत्न करा.',
      );
    }
  }

  // ---------------------------
  // RESEND OTP (PHONE / EMAIL)
  // ---------------------------
  /// Resend OTP for phone or re-send magic link for email.
  /// - mode: 'phone' or 'email'
  /// - For phone: provide phoneNumber (formatted, e.g. +91xxxxxxxxxx) and optionally onCodeSent
  /// - For email: provide email
  Future<AuthResult> resendOtp({
    required String mode,
    String? phoneNumber,
    String? email,
    void Function(String verificationId)? onCodeSent,
  }) async {
    try {
      if (mode == 'phone') {
        if (phoneNumber == null) {
          return AuthResult(
            status: AuthStatus.failure,
            message: 'फोन नंबर आवश्यक आहे.',
          );
        }

        // Re-run verifyPhoneNumber to resend SMS. Firebase will call codeSent.
        await _firebaseService.auth.verifyPhoneNumber(
          phoneNumber: phoneNumber,
          timeout: const Duration(seconds: 60),
          verificationCompleted: (PhoneAuthCredential credential) async {
            try {
              await _firebaseService.auth.signInWithCredential(credential);
            } catch (_) {}
          },
          verificationFailed: (FirebaseAuthException e) {
            throw e;
          },
          codeSent: (String verificationId, int? resendToken) {
            if (onCodeSent != null) onCodeSent(verificationId);
          },
          codeAutoRetrievalTimeout: (String verificationId) {},
        );

        return AuthResult(status: AuthStatus.success);
      } else if (mode == 'email') {
        if (email == null) {
          return AuthResult(
            status: AuthStatus.failure,
            message: 'ईमेल आवश्यक आहे.',
          );
        }

        final ActionCodeSettings actionCodeSettings = ActionCodeSettings(
          url: 'https://krushida.page.link/login',
          handleCodeInApp: true,
          androidPackageName: 'com.krushida.app',
          androidInstallApp: true,
          androidMinimumVersion: '21',
          iOSBundleId: 'com.krushida.app',
        );

        await _firebaseService.auth.sendSignInLinkToEmail(
          email: email.trim(),
          actionCodeSettings: actionCodeSettings,
        );

        return AuthResult(status: AuthStatus.success);
      } else {
        return AuthResult(status: AuthStatus.failure, message: 'अवैध मोड.');
      }
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: _mapFirebaseError(e),
      );
    } catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: 'काहीतरी चूक झाली. पुन्हा प्रयत्न करा.',
      );
    }
  }

  // ---------------------------
  // EMAIL OTP (MAGIC LINK)
  // ---------------------------
  Future<AuthResult> sendOtpToEmail({required String email}) async {
    try {
      final ActionCodeSettings actionCodeSettings = ActionCodeSettings(
        url: 'https://krushida.page.link/login',
        handleCodeInApp: true,
        androidPackageName: 'com.krushida.app',
        androidInstallApp: true,
        androidMinimumVersion: '21',
        iOSBundleId: 'com.krushida.app',
      );

      await _firebaseService.auth.sendSignInLinkToEmail(
        email: email.trim(),
        actionCodeSettings: actionCodeSettings,
      );

      return AuthResult(status: AuthStatus.success);
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: _mapFirebaseError(e),
      );
    } catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: 'काहीतरी चूक झाली. पुन्हा प्रयत्न करा.',
      );
    }
  }

  // ---------------------------
  // VERIFY OTP (PHONE)
  // ---------------------------
  Future<AuthResult> verifyOtp({
    required String verificationId,
    required String otpCode,
  }) async {
    try {
      final PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: otpCode,
      );
      await _firebaseService.auth.signInWithCredential(credential);
      return AuthResult(status: AuthStatus.success);
    } on FirebaseAuthException catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: _mapFirebaseError(e),
      );
    } catch (e) {
      return AuthResult(
        status: AuthStatus.failure,
        message: 'ओटीपी पडताळताना त्रुटी आली.',
      );
    }
  }

  // ---------------------------
  // SIGN OUT + CURRENT USER
  // ---------------------------
  Future<void> signOut() async {
    await _firebaseService.auth.signOut();
  }

  User? get currentUser => _firebaseService.auth.currentUser;

  // ---------------------------
  // ERROR MAPPING (Marathi-friendly)
  // ---------------------------
  String _mapFirebaseError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-verification-code':
      case 'invalid-verification-id':
        return 'ओटीपी चुकीचा आहे.';
      case 'invalid-phone-number':
        return 'कृपया बरोबर फोन नंबर टाका.';
      case 'user-disabled':
        return 'आपले खाते अक्षम केले गेले आहे.';
      case 'too-many-requests':
        return 'खूप प्रयत्न झाले. थोड्या वेळाने पुन्हा प्रयत्न करा.';
      case 'network-request-failed':
        return 'नेटवर्क उपलब्ध नाही. कृपया इंटरनेट कनेक्शन तपासा.';
      case 'invalid-email':
        return 'कृपया बरोबर ई-मेल आयडी टाका.';
      case 'user-not-found':
        return 'असे उपयोगकर्ता आढळला नाही.';
      default:
        return e.message ?? 'तांत्रिक अडचण आली. कृपया पुन्हा प्रयत्न करा.';
    }
  }
}
