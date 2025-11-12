import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';

import '../hive/user_prefs.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _user = {};
  bool _isLoading = true;

  Map<String, dynamic> _safeCastMap(dynamic map) {
    if (map is Map<String, dynamic>) {
      return map;
    } else if (map is Map) {
      return Map<String, dynamic>.from(map);
    }
    return {};
  }

  Future<void> _loadAgent() async {
    setState(() => _isLoading = true);

    final user = await UserPrefs.getUserInfo();
    if (!mounted) return;

    setState(() {
      _user = _safeCastMap(user);
      _isLoading = false;
      print(_user);
    });
  }

  @override
  void initState() {
    super.initState();
    _loadAgent();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'Profile',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF2070EF),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const SizedBox(height: 5),

            // Profile Header Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.blue.shade100,
                      child: Icon(
                        Icons.person,
                        size: 50,
                        color: Colors.blue.shade800,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _user['username'] ?? 'Agent Name',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'EMP00${_user['id'] ?? '001'}',
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatItem('Branch', _user['code_name'] ?? 'Main'),
                       // _buildStatItem('Store', _user['name'] ?? 'Not Available'),
                      ],
                    ),
                  ],
                ),
              ),
            ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.3, end: 0),

            const SizedBox(height: 20),

            // Profile Details Card
            Card(
              elevation: 4,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    _buildReadOnlyField(
                      label: 'Full Name',
                      value: _user['username'] ?? 'Not Available',
                      icon: Icons.person,
                    ),
                    _buildReadOnlyField(
                      label: 'Email',
                      value: _user['email'] ?? 'Not Available',
                      icon: Icons.email,
                    ),
                    _buildReadOnlyField(
                      label: 'Phone',
                      value: _user['mobile'] ?? 'Not Available',
                      icon: Icons.phone,
                    ),
                    _buildReadOnlyField(
                      label: 'Employee ID',
                      value: 'EMP00${_user['id'] ?? '001'}',
                      icon: Icons.badge,
                    ),
                    _buildReadOnlyField(
                      label: 'Join Date',
                      value: _formatDate(_user['created_at']),
                      icon: Icons.calendar_today,
                    ),
                    _buildReadOnlyField(
                      label: 'Branch Code',
                      value: _user['code_name'] ?? 'Not Available',
                      icon: Icons.code,
                    ),

                  ],
                ),
              ),
            ).animate().fadeIn(delay: 400.ms, duration: 500.ms).slideY(begin: 0.3, end: 0),

            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  String _formatDate(String? dateString) {
    if (dateString == null || dateString.isEmpty) return 'Not Available';

    try {
      // Handle date format like "2025-08-05 16:08:05"
      final dateTime = DateTime.tryParse(dateString);
      if (dateTime != null) {
        return '${dateTime.day}/${dateTime.month}/${dateTime.year}';
      }
      return dateString;
    } catch (e) {
      return dateString;
    }
  }

  Widget _buildStatItem(String label, String value) {
    return Column(
      children: [
        Text(
          value.length > 15 ? '${value.substring(0, 15)}...' : value,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.bold,
            color: Colors.blue.shade900,
          ),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
      ],
    );
  }

  Widget _buildReadOnlyField({
    required String label,
    required String value,
    required IconData icon,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        initialValue: value,
        readOnly: true,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          filled: true,
          fillColor: Colors.grey.shade100,
        ),
      ),
    );
  }
}