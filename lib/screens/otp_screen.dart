// screens/otp_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_glass_morphism/flutter_glass_morphism.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import '../api/con.dart';
import '../hive/user_prefs.dart';
import '../utils/loading_dialog.dart';
import '../utils/show_alert.dart';

class OTPScreen extends StatefulWidget {
  const OTPScreen({super.key});

  @override
  State<OTPScreen> createState() => _OTPScreenState();
}

class _OTPScreenState extends State<OTPScreen> {
  TextEditingController? _otpController; // ← Made nullable
  late String _phone;
  late String _serverOtp;
  bool _isLoading = false;
  int _timer = 30;
  bool _canResend = false;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _otpController = TextEditingController(); // ← Create here
    _startTimer();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final args = ModalRoute.of(context)?.settings.arguments as Map?;
    _phone = args?['phone'] ?? '';
    _serverOtp = args?['otp'] ?? '';
    print('otp'+_serverOtp);
  }

  void _startTimer() {
    _countdown?.cancel();
    _countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_timer == 0) {
        setState(() => _canResend = true);
        timer.cancel();
      } else {
        setState(() => _timer--);
      }
    });
  }

  Future<void> _verifyOTP() async {
    final otp = _otpController?.text.trim();
    if (otp == null || otp.length != 4) {
      showAlertDialog(context, 'error', msg: 'Enter 4-digit OTP');
      return;
    }

    if (otp != _serverOtp) {
      showAlertDialog(context, 'error', msg: 'Invalid OTP');
      return;
    }

    setState(() => _isLoading = true);
    showLoadingDialog(context, msg: 'Logging in...');

    try {
      final response = await getUser(_phone);
      if (!mounted) return;
      hideLoadingDialog(context);

      if (response != null && response['status'] == 'success') {
        await UserPrefs.saveUserInfo(response['user']); // ← SAVE HERE
        if (mounted) {
          Navigator.pushReplacementNamed(context, '/home');
        }
      } else {
        showAlertDialog(context, 'error', msg: response?['message'] ?? 'Login failed');
      }
    } catch (e) {
      if (mounted) {
        hideLoadingDialog(context);
        showAlertDialog(context, 'error', msg: 'Network error');
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _resendOTP() async {
    setState(() {
      _timer = 30;
      _canResend = false;
      _otpController?.clear();
    });
    _startTimer();

    showLoadingDialog(context, msg: 'Resending...');
    try {
      final res = await checkMobile(_phone);
      if (mounted) {
        hideLoadingDialog(context);
        if (res?['status'] == 'success') {
          _serverOtp = res['otp'].toString();
          showAlertDialog(context, 'success', msg: 'OTP resent!');
        }
      }
    } catch (e) {
      if (mounted) hideLoadingDialog(context);
    }
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _otpController?.dispose(); // ← Safe dispose
    _otpController = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        height: MediaQuery.of(context).size.height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.blue.shade300, Colors.blue.shade700, Colors.blue.shade900],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 40),
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back_ios, color: Colors.white),
                    ),
                    Expanded(
                      child: Text(
                        'Verify OTP',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                const SizedBox(height: 50),
                const Icon(Icons.sms_outlined, size: 50, color: Colors.white)
                    .animate()
                    .scale(duration: 600.ms)
                    .then()
                    .shake(),
                const SizedBox(height: 30),
                GlassMorphismContainer(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        Text(
                          'Enter OTP',
                          style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'We have sent OTP to your phone number',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(color: Colors.white.withOpacity(0.8)),
                        ),
                        const SizedBox(height: 30),
                        // ← SAFE: Only build if controller exists
                        if (_otpController != null)
                          PinCodeTextField(
                            appContext: context,
                            length: 4,
                            controller: _otpController,
                            keyboardType: TextInputType.number,
                            pinTheme: PinTheme(
                              shape: PinCodeFieldShape.box,
                              borderRadius: BorderRadius.circular(12),
                              fieldHeight: 58,
                              fieldWidth: 58,
                              activeFillColor: Colors.white,
                              selectedFillColor: Colors.grey[200],
                              inactiveFillColor: Colors.grey[100],
                            ),
                            onChanged: (_) {},
                          ).animate().fadeIn(delay: 200.ms, duration: 500.ms).slideY(begin: 0.3, end: 0),
                        const SizedBox(height: 40),
                        GlassMorphismContainer(
                          height: 40,
                          width: 150,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _verifyOTP,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
                            ),
                            child: _isLoading
                                ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white.withOpacity(0.8)),
                              ),
                            )
                                : Text(
                              'Verify OTP',
                              style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ),
                        ).animate().fadeIn(delay: 400.ms, duration: 500.ms).slideY(begin: 0.5, end: 0),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.only(top: 2.0, bottom: 2),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "Didn't receive OTP? ",
                                style: GoogleFonts.poppins(color: Colors.white.withOpacity(0.8)),
                              ),
                              if (!_canResend)
                                Text(
                                  'Resend in $_timer s',
                                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
                                ),
                              if (_canResend)
                                TextButton(
                                  onPressed: _resendOTP,
                                  child: Text(
                                    'Resend OTP',
                                    style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600),
                                  ),
                                ),
                            ],
                          ).animate().fadeIn(delay: 600.ms, duration: 500.ms),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 100),
                Text('Software solutions by Northern IT Hub', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}