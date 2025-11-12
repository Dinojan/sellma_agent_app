import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_glass_morphism/flutter_glass_morphism.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

import '../hive/customer_prefs.dart';
import '../hive/loans_prefs.dart';
import '../hive/user_prefs.dart';
import '../utils/collection_calculator.dart';
import '../utils/loan_calculator.dart';
import 'customer_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final RefreshController _refreshController = RefreshController(initialRefresh: false);

  String _agentName = "";
  Map<String, dynamic> _user = {};
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _loans = [];

  int _overdueCount = 0;
  int _todayPayableCount = 0;
  Map<String, dynamic> _todayCollection = {'count': 0, 'amount': 0.0};

  List<Map<String, dynamic>> _todayPayableLoans = [];
  List<Map<String, dynamic>> _overdueLoans = [];

  final int _limit = 5;
  Timer? _autoRefreshTimer;

  // Helper method to safely convert dynamic maps to Map<String, dynamic>
  Map<String, dynamic> _safeCastMap(dynamic map) {
    if (map is Map<String, dynamic>) {
      return map;
    } else if (map is Map) {
      return Map<String, dynamic>.from(map);
    }
    return {};
  }

  List<Map<String, dynamic>> _safeCastList(dynamic list) {
    if (list is List<Map<String, dynamic>>) {
      return list;
    } else if (list is List) {
      return list.map((item) => _safeCastMap(item)).toList();
    }
    return [];
  }

  // Load agent + data
  Future<void> _loadAgent() async {
    final user = await UserPrefs.getUserInfo();
    if (!mounted) return;

    setState(() {
      _agentName = user?['username'] ?? 'Agent';
      _user = _safeCastMap(user);
    });

    await _loadData();
  }

  Future<void> _loadData() async {
    try {
      final customersRaw = await CustomerPrefs.getCustomers();
      final loansRaw = await LoansPrefs.getActiveLoans();

      if (!mounted) return;

      // Safely cast using helper methods
      final customers = _safeCastList(customersRaw);
      final loans = _safeCastList(loansRaw);

      setState(() {
        _customers = customers;
        _loans = loans;
      });

      _updateStats();
      _updateLoanLists();
    } catch (e) {
      debugPrint('Error loading data: $e');
    }
  }

  void _updateStats() {
    final todayCollection = CollectionCalculator.getTodayCollection(_loans, _user['id']);
    final now = DateTime.now();
    int todayPayable = 0;
    int overdue = 0;

    for (final loan in _loans) {
      final dueDateStr = loan['next_due_date']?.toString();
      if (dueDateStr != null) {
        final dueDate = DateTime.tryParse(dueDateStr);
        if (dueDate != null) {
          final isToday = dueDate.year == now.year &&
              dueDate.month == now.month &&
              dueDate.day == now.day;
          if (isToday) todayPayable++;
        }
      }
    }

    overdue = LoanCalculator.calculateOverdueLoans(_loans);

    setState(() {
      _overdueCount = overdue;
      _todayPayableCount = todayPayable;
      _todayCollection = todayCollection;
    });
  }

  void _updateLoanLists() {
    final now = DateTime.now();
    final List<Map<String, dynamic>> todayLoans = [];
    final List<Map<String, dynamic>> overdueLoans = [];

    for (final loan in _loans) {
      // Safely cast loan using helper method
      final loanMap = _safeCastMap(loan);

      // Find customer safely - handle nested customer object
      Map<String, dynamic> customer = {'c_name': 'Unknown Customer'};
      try {
        // Check if customer data is nested in the loan
        if (loanMap.containsKey('customer')) {
          final customerData = _safeCastMap(loanMap['customer']);
          customer = {
            'c_name': customerData['c_name'] ?? 'Unknown Customer',
            'id': customerData['id']?.toString(),
          };
        } else {
          // Fallback to customer ID lookup
          final customerId = loanMap['c_id']?.toString();
          if (customerId != null) {
            final found = _customers.firstWhere(
                  (c) => c['id']?.toString() == customerId,
              orElse: () => {'c_name': 'Unknown Customer'},
            );
            customer = found;
          }
        }
      } catch (e) {
        debugPrint("Customer lookup failed: $e");
      }

      final installment = double.tryParse(loanMap['installment']?.toString() ?? '0') ?? 0.0;
      final totalPaid = double.tryParse(loanMap['total_paid']?.toString() ?? '0') ?? 0.0;
      final totalPayable = double.tryParse(loanMap['total_payable']?.toString() ?? '0') ?? 0.0;
      final paymentType = (loanMap['payment_type']?.toString() ?? 'weekly').toLowerCase();

      final periodDays = switch (paymentType) {
        'daily' => 1,
        'weekly' => 7,
        'monthly' => 30,
        _ => 7,
      };

      // Get last payment date - safely handle payments array
      DateTime? lastPaymentDate;
      final payments = loanMap['payments'];
      if (payments is List && payments.isNotEmpty) {
        try {
          final safePayments = _safeCastList(payments);
          final sorted = safePayments.toList()
            ..sort((a, b) =>
                (b['created_at']?.toString() ?? '').compareTo(a['created_at']?.toString() ?? ''));
          lastPaymentDate = DateTime.tryParse(sorted.first['created_at']?.toString() ?? '');
        } catch (e) {
          debugPrint("Payments parse error: $e");
        }
      }

      final createdAt = DateTime.tryParse(loanMap['created_at']?.toString() ?? '') ?? now;
      final lastDate = lastPaymentDate ?? createdAt;
      final nextDue = lastDate.add(Duration(days: periodDays));

      final isIncomplete = totalPaid < totalPayable;
      final isToday = nextDue.year == now.year &&
          nextDue.month == now.month &&
          nextDue.day == now.day;
      final isOverdue = now.isAfter(nextDue);

      final loanItem = <String, dynamic>{
        'id': loanMap['loan_id'] ?? loanMap['id'] ?? 'N/A',
        'name': customer['c_name'] ?? 'Unknown',
        'amount': installment,
        'due': isToday ? 'Today' : '',
        'days': isOverdue ? now.difference(nextDue).inDays : 0,
      };

      if (isIncomplete && isToday) {
        todayLoans.add(loanItem);
      }
      if (isIncomplete && isOverdue) {
        overdueLoans.add(loanItem);
      }
    }

    setState(() {
      _todayPayableLoans = todayLoans.take(_limit).toList();
      _overdueLoans = overdueLoans.take(_limit).toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _loadAgent();
    _startAutoRefresh();
  }

  @override
  void dispose() {
    _stopAutoRefresh();
    _refreshController.dispose();
    super.dispose();
  }

  void _startAutoRefresh() {
    // Refresh every 4 seconds
    _autoRefreshTimer = Timer.periodic(const Duration(seconds: 4), (timer) {
      if (mounted) {
        _loadData();
      }
    });
  }

  void _stopAutoRefresh() {
    _autoRefreshTimer?.cancel();
    _autoRefreshTimer = null;
  }

  void _onRefresh() async {
    await _loadData();
    _refreshController.refreshCompleted();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: _buildAppBar(context),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Colors.blue.shade300,
              Colors.blue.shade700,
              Colors.blue.shade900,
            ],
          ),
        ),
        child: SafeArea(
          child: SmartRefresher(
            controller: _refreshController,
            onRefresh: _onRefresh,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 5),

                  // Welcome
                  GlassMorphismContainer(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Center(
                        child: Column(
                          children: [
                            Text(
                              'Welcome Back, $_agentName!',
                              style: GoogleFonts.poppins(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            Text(
                              _user['name'] ?? '',
                              style: GoogleFonts.poppins(fontSize: 12, color: Colors.white),
                            ),
                            Text(
                              _user['code_name'] ?? '',
                              style: GoogleFonts.poppins(fontSize: 10, color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                      .animate()
                      .fadeIn(duration: 500.ms)
                      .slideX(begin: -0.3, end: 0),

                  const SizedBox(height: 20),

                  // Stats
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatCard('Total Customers', _customers.length, Color(0xFF2070EF).withOpacity(0.8))
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .slideY(begin: 0.3, end: 0),
                      _buildStatCard('Active Loans', _loans.length, Color(0xFF081B77).withOpacity(0.8))
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .slideY(begin: 0.3, end: 0),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildStatCard('Overdue Loans', _overdueCount, Color(0xFFFF001E).withOpacity(0.8))
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .slideY(begin: 0.3, end: 0),
                      _buildStatCard('Today Payable', _todayPayableCount, Color(0xFF347103).withOpacity(0.8))
                          .animate()
                          .fadeIn(delay: 200.ms)
                          .slideY(begin: 0.3, end: 0),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // Today's Collection
                  GlassMorphismContainer(
                    height: 120,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                'Rs.',
                                style: GoogleFonts.poppins(fontSize: 40, fontWeight: FontWeight.bold, color: Colors.white),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_todayCollection['count']} Payments',
                                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white),
                                  ),
                                  Text(
                                    _todayCollection['amount'].toStringAsFixed(2),
                                    style: GoogleFonts.poppins(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(
                            "Today's Collection",
                            style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 400.ms)
                      .slideX(begin: -0.3, end: 0),

                  const SizedBox(height: 24),

                  // Today Payable Loans
                  _buildSection(
                    title: "Today's Payable Loans",
                    seeAll: () => _navigateToCustomerScreenWithFilter('today'),
                    child: _todayPayableLoans.isEmpty
                        ? const Text("No payments due today", style: TextStyle(color: Colors.white70))
                        : Column(
                      children: _todayPayableLoans
                          .map((loan) => Padding(
                        padding: const EdgeInsets.all(2.0),
                        child: _buildLoanItem(loan, isOverdue: false),
                      ))
                          .toList(),
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 600.ms)
                      .slideX(begin: 0.3, end: 0),

                  const SizedBox(height: 24),

                  // Overdue Loans
                  _buildSection(
                    title: "Overdue Loans",
                    seeAll: () => _navigateToCustomerScreenWithFilter('overdue'),
                    child: _overdueLoans.isEmpty
                        ? const Text("No overdue loans", style: TextStyle(color: Colors.white70))
                        : Column(
                      children: _overdueLoans
                          .map((loan) => Padding(
                        padding: const EdgeInsets.all(2.0),
                        child: _buildLoanItem(loan, isOverdue: true),
                      ))
                          .toList(),
                    ),
                  )
                      .animate()
                      .fadeIn(delay: 800.ms)
                      .slideX(begin: -0.3, end: 0),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  void _navigateToCustomerScreenWithFilter(String filterType) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomerScreen(
          initialTabIndex: 1, // Loans tab
          initialLoanFilter: filterType,
        ),
      ),
    );
  }
  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: const Color(0xFF2070EF).withOpacity(0.8),
      elevation: 0,
      title: Text(
        'Dashboard',
        style: GoogleFonts.poppins(
          fontWeight: FontWeight.bold,
          fontSize: 20,
          color: Colors.white,
        ),
      ),
      automaticallyImplyLeading: false,
      actions: [
        IconButton(
          icon: const Icon(Icons.logout, color: Colors.white),
          onPressed: () async {
            // Confirm logout
            final confirm = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Logout'),
                content: const Text('Are you sure you want to logout?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                    ),
                    child: const Text('Logout'),
                  ),
                ],
              ),
            );

            if (confirm != true) return;

            // Clear saved user data
            await UserPrefs.logout();

            // Navigate to login or splash screen
            if (context.mounted) {
              Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
            }
          },
        ),
        const SizedBox(width: 5),
      ],
    );
  }

  Widget _buildStatCard(String title, int value, Color color) {
    return Container(
      height: 100,
      width: MediaQuery.of(context).size.width * 0.44,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(color: Colors.white.withOpacity(0.3), blurRadius: 1, spreadRadius: 1, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value.toString(),
            style: GoogleFonts.poppins(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.white),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: GoogleFonts.poppins(fontSize: 12, color: Colors.white.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }

  Widget _buildSection({required String title, required Widget child, VoidCallback? seeAll}) {
    return GlassMorphismContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.w600, color: Colors.white),
                ),
                const Spacer(),
                if (seeAll != null)
                  TextButton(
                    onPressed: seeAll,
                    child: Text('More', style: GoogleFonts.poppins(color: Colors.white)),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Padding(padding: const EdgeInsets.all(8.0), child: child),
        ],
      ),
    );
  }

  Widget _buildLoanItem(Map<String, dynamic> loan, {bool isOverdue = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Colors.white.withOpacity(0.3), width: 1))
      ),
      child: Row(
        children: [
          CircleAvatar(backgroundColor: Colors.white.withOpacity(0.2), child: Icon(Icons.person, color: Colors.white)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  loan['name'],
                  style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white),
                ),
                Text(
                  'Loan ID: ${loan['id']}',
                  style: GoogleFonts.poppins(fontSize: 12, color: Colors.white.withOpacity(0.8)),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Rs.${loan['amount'].toStringAsFixed(2)}',
                style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
              ),
              Text(
                isOverdue ? '${loan['days']} days overdue' : 'Due Today',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: isOverdue ? Colors.red.shade200 : Colors.white.withOpacity(0.8),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

}

