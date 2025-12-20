import 'dart:async';
import 'package:flutter/material.dart';

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'package:krushida/src/features/auth/application/auth_controller.dart';
import 'package:krushida/src/features/auth/presentation/farmer_details_page.dart';
import 'package:krushida/src/features/home/presentation/home_page.dart';

class OtpVerificationPage extends StatefulWidget {
  final String verificationId;
  final String mode; // 'phone' or 'email'
  final String? displayValue; // Phone number or email to display

  const OtpVerificationPage({
    super.key,
    required this.verificationId,
    this.mode = 'phone',
    this.displayValue,
  });

  @override
  State<OtpVerificationPage> createState() => _OtpVerificationPageState();
}

class _OtpVerificationPageState extends State<OtpVerificationPage>
    with SingleTickerProviderStateMixin {
  // OTP input controllers (6 digits)
  final List<TextEditingController> _otpControllers = List.generate(
    6,
    (_) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(6, (_) => FocusNode());

  bool _isLoading = false;
  String? _errorMessage;
  int _resendCountdown = 30;
  Timer? _countdownTimer;

  late final AnimationController _fadeController;
  late final Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    // Screen fade-in
    _fadeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _fadeController,
      curve: Curves.easeOut,
    );
    _fadeController.forward();

    _startResendCountdown();

    // Auto-focus first input
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNodes[0].requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _fadeController.dispose();
    for (final c in _otpControllers) {
      c.dispose();
    }
    for (final n in _focusNodes) {
      n.dispose();
    }
    super.dispose();
  }

  /// 30-second countdown for "Resend OTP"
  void _startResendCountdown() {
    _resendCountdown = 30;
    _countdownTimer?.cancel();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() {
        if (_resendCountdown > 0) {
          _resendCountdown--;
        } else {
          timer.cancel();
        }
      });
    });
  }

  /// Get complete OTP as a 6-digit string
  String _getOtpCode() {
    return _otpControllers.map((c) => c.text).join();
  }

  /// Verify OTP via AuthController
  Future<void> _verifyOtp() async {
    if (_isLoading) return; // avoid double-tap

    final otpCode = _getOtpCode();

    if (otpCode.length != 6) {
      setState(() {
        _errorMessage = 'कृपया ६ अंकी ओटीपी प्रविष्ट करा';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authController = context.read<AuthController>();

      // Resolve verification id: prefer widget value, fall back to lastVerificationId from controller
      final vid =
          widget.verificationId.isNotEmpty
              ? widget.verificationId
              : (authController.lastVerificationId ?? '');

      if (vid.isEmpty) {
        setState(() {
          _errorMessage = 'काहीतरी चूक झाली. कृपया पुन्हा प्रयत्न करा.';
          _isLoading = false;
        });
        return;
      }

      final success = await authController.verifyOtp(
        verificationId: vid,
        otpCode: otpCode,
      );

      if (!mounted) return;

      if (success) {
        final profileCompleted =
            authController.currentUser?.profileCompleted ?? false;

        final targetPage =
            profileCompleted
                ? const HomePage()
                : FarmerDetailsPage(phoneNumber: widget.displayValue!);

        Navigator.of(context).pushReplacement(
          PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) => targetPage,
            transitionsBuilder: (
              context,
              animation,
              secondaryAnimation,
              child,
            ) {
              return FadeTransition(opacity: animation, child: child);
            },
            transitionDuration: const Duration(milliseconds: 300),
          ),
        );
      } else {
        setState(() {
          _isLoading = false;
          _errorMessage = 'ओटीपी चुकीचा आहे. कृपया पुन्हा प्रयत्न करा.';
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'काहीतरी चूक झाली. कृपया पुन्हा प्रयत्न करा.';
      });
    }
  }

  /// Resend OTP code
  Future<void> _resendOtp() async {
    if (_resendCountdown > 0 || _isLoading) return;

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final authController = context.read<AuthController>();
      // NOTE: make sure AuthController.resendOtp updates underlying verification id if needed
      await authController.resendOtp(mode: widget.mode);

      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      // Clear inputs
      for (final c in _otpControllers) {
        c.clear();
      }
      _focusNodes[0].requestFocus();

      _startResendCountdown();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ओटीपी पुन्हा पाठवला'),
          duration: Duration(seconds: 2),
          backgroundColor: Color(0xFF2E7D32),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _errorMessage = 'ओटीपी पाठवता आला नाही. पुन्हा प्रयत्न करा.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEmail = widget.mode == 'email';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFF2E7D32)),
          onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: FadeTransition(
        opacity: _fadeAnimation,
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 20),

                // TITLE
                const Text(
                  'ओटीपी पडताळणी',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF2E7D32),
                    height: 1.2,
                  ),
                ),

                const SizedBox(height: 12),

                // EXPLANATION
                Text(
                  isEmail
                      ? 'तुमच्या ईमेल पत्त्यावर पाठवलेला ६ अंकी ओटीपी प्रविष्ट करा'
                      : 'तुमच्या मोबाईल क्रमांकावर पाठवलेला ६ अंकी ओटीपी प्रविष्ट करा',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF757575),
                    height: 1.5,
                  ),
                ),

                if (widget.displayValue != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    isEmail
                        ? widget.displayValue!
                        : '+91 ${widget.displayValue}',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF2E7D32),
                    ),
                  ),
                ],

                const SizedBox(height: 40),

                // OTP BOXES
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: List.generate(6, _buildOtpBox),
                ),

                const SizedBox(height: 16),

                // ERROR
                if (_errorMessage != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFEBEE),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          color: Color(0xFFD32F2F),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFFD32F2F),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                const SizedBox(height: 32),

                // VERIFY BUTTON
                SizedBox(
                  height: 54,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _verifyOtp,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF2E7D32),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      disabledBackgroundColor: const Color(0xFFE0E0E0),
                    ),
                    child:
                        _isLoading
                            ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                            : const Text(
                              'पडताळणी करा',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                  ),
                ),

                const SizedBox(height: 24),

                // RESEND OTP
                Center(
                  child: TextButton(
                    onPressed:
                        _resendCountdown == 0 && !_isLoading
                            ? _resendOtp
                            : null,
                    child: Text(
                      _resendCountdown > 0
                          ? 'ओटीपी पुन्हा पाठवा (${_resendCountdown}s)'
                          : 'ओटीपी पुन्हा पाठवा',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color:
                            _resendCountdown > 0 || _isLoading
                                ? const Color(0xFFBDBDBD)
                                : const Color(0xFF2E7D32),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Single OTP input box
  Widget _buildOtpBox(int index) {
    return SizedBox(
      width: 48,
      height: 56,
      child: TextField(
        controller: _otpControllers[index],
        focusNode: _focusNodes[index],
        enabled: !_isLoading,
        textAlign: TextAlign.center,
        keyboardType: TextInputType.number,
        maxLength: 1,
        style: const TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.w600,
          color: Color(0xFF2E7D32),
        ),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          counterText: '',
          filled: true,
          fillColor: const Color(0xFFF5F5F5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFFE0E0E0), width: 1.5),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2),
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 16),
        ),
        onChanged: (value) {
          // Clear error when user edits
          if (_errorMessage != null) {
            setState(() {
              _errorMessage = null;
            });
          }

          // Move forward on input
          if (value.isNotEmpty && index < 5) {
            _focusNodes[index + 1].requestFocus();
          }

          // If last box filled and not loading → auto-verify
          if (index == 5 && value.isNotEmpty && !_isLoading) {
            final otpCode = _getOtpCode();
            if (otpCode.length == 6) {
              _focusNodes[index].unfocus();
              _verifyOtp();
            }
          }

          // If user cleared value and this is not first box → move back
          if (value.isEmpty && index > 0) {
            _focusNodes[index - 1].requestFocus();
          }
        },
        onTap: () {
          // Select all text on tap
          final text = _otpControllers[index].text;
          _otpControllers[index].selection = TextSelection(
            baseOffset: 0,
            extentOffset: text.length,
          );
        },
      ),
    );
  }
}
