// screens/login_screen.dart
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_glass_morphism/flutter_glass_morphism.dart';
import 'package:google_fonts/google_fonts.dart';
import '../api/con.dart';
import '../utils/loading_dialog.dart';
import '../utils/show_alert.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final TextEditingController _phoneController = TextEditingController();
  bool _isLoading = false;
  String error = '';
  final _formKey = GlobalKey<FormState>();

  void _login() async {
    String phone = _phoneController.text.trim();

    if (phone.isEmpty) {
      setState(() => error = 'Please enter your phone number');
      return;
    }
    if (phone.length != 9) {
      setState(() => error = 'Phone number must be 9 digits');
      return;
    }
    if (!phone.startsWith('7')) {
      setState(() => error = 'Phone number must start with 7');
      return;
    }

    setState(() {
      error = '';
      _isLoading = true;
    });

    showLoadingDialog(context, msg: 'Sending OTP...');

    try {
      final response = await checkMobile(phone);
      if (!mounted) return;
      hideLoadingDialog(context);

      if (response != null && response['status'] == 'success') {
        final String otp = response['otp'].toString();
        Navigator.pushNamed(
          context,
          '/otp',
          arguments: {'phone': phone, 'otp': otp},
        );
      } else {
        showAlertDialog(context, 'error', msg: response?['message'] ?? 'Failed to send OTP');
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

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) return 'Please enter phone number';
    if (value.length != 9) return 'Phone number must be 9 digits';
    if (!value.startsWith('7')) return 'Must start with 7';
    return null;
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
            child: Form(
              key: _formKey,
              child: Column(
                children: [
                  const SizedBox(height: 120),
                  Container(
                    width: 500,
                    height: 80,
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Image.asset('assets/images/logo.png'),
                    ),
                  ).animate().scale(duration: 600.ms).then().shake(),
                  const SizedBox(height: 30),
                  GlassMorphismContainer(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          Text(
                            'Welcome Back',
                            style: GoogleFonts.poppins(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.3, end: 0),
                          const SizedBox(height: 8),
                          Text(
                            'Sign in to continue',
                            style: GoogleFonts.poppins(
                              fontSize: 16,
                              color: Colors.white.withOpacity(0.8),
                            ),
                          ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.2, end: 0),
                          const SizedBox(height: 20),
                          GlassMorphismContainer(
                            height: 65,
                            width: double.infinity,
                            opacity: 0.01,
                            child: TextFormField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              maxLength: 9,
                              style: TextStyle(color: Colors.white),
                              onTap: () => setState(() => error = ''),
                              decoration: InputDecoration(
                                labelText: 'Phone Number',
                                prefix: Text('+94 '),
                                labelStyle: TextStyle(color: Colors.white.withOpacity(0.8)),
                                prefixStyle: TextStyle(color: Colors.white),
                                prefixIcon: Icon(Icons.phone_android, color: Colors.white.withOpacity(0.8)),
                                border: InputBorder.none,
                                counterText: '',
                                contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
                              ),
                              validator: _validatePhone,
                            ),
                          ).animate().fadeIn(delay: 200.ms, duration: 500.ms).slideX(begin: -0.5, end: 0),
                          if (error.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                error,
                                style: const TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ),
                          const SizedBox(height: 30),
                          GlassMorphismContainer(
                            height: 40,
                            width: 150,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _login,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
                                'Send OTP',
                                style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
                              ),
                            ),
                          ).animate().fadeIn(delay: 400.ms, duration: 500.ms).slideY(begin: 0.5, end: 0),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 180),
                  Text('Software solutions by Northern IT Hub', style: TextStyle(color: Colors.white54, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}