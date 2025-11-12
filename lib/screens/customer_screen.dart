import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

import '../api/con.dart';
import '../hive/customer_prefs.dart';
import '../hive/loans_prefs.dart';
import '../hive/user_prefs.dart';

class CustomerScreen extends StatefulWidget {
  final int? initialTabIndex;
  final String? initialLoanFilter;
  const CustomerScreen({
    super.key,
    this.initialTabIndex,
    this.initialLoanFilter,
  });

  @override
  State<CustomerScreen> createState() => _CustomerScreenState();
}

class _CustomerScreenState extends State<CustomerScreen> with SingleTickerProviderStateMixin {
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  Map<String, dynamic> _user = {};
  List<Map<String, dynamic>> _customers = [];
  List<Map<String, dynamic>> _allLoans = [];
  List<Map<String, dynamic>> _filteredCustomers = [];
  List<Map<String, dynamic>> _filteredLoans = [];

  // Filter states
  String _currentLoanFilter = 'all'; // 'all', 'active', 'overdue', 'today'
  final Map<String, String> _loanFilters = {
    'all': 'All Loans',
    'active': 'Active',
    'overdue': 'Overdue',
    'today': 'Today Payable',
  };

  @override
  void initState() {
    super.initState();
    _currentLoanFilter = widget.initialLoanFilter ?? 'all';
    _loadAgent();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
    _searchController.addListener(_onSearchChanged);
  }
  Future<void> _loadAgent() async {
    final user = await UserPrefs.getUserInfo();
    if (!mounted) return;

    setState(() {
      _user = _safeCastMap(user);
      // print(_user);
    });

    await _loadData();
  }
  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // Safe casting helper methods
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

  // FIXED _loadData() method
  Future<void> _loadData() async {
    try {
      final customersRaw = await CustomerPrefs.getCustomers();
      final loansRaw = await LoansPrefs.getLoans();

      // Safely cast the data
      final customers = _safeCastList(customersRaw);
      final loans = _safeCastList(loansRaw);

      // Process all loans with additional calculated fields
      final processedLoans = loans.map((loan) {
        final loanMap = _safeCastMap(loan);

        // Safely extract customer data
        Map<String, dynamic> customerData = {'c_name': 'Unknown Customer'};
        if (loanMap.containsKey('customer')) {
          customerData = _safeCastMap(loanMap['customer']);
        }

        // Calculate outstanding amount
        final totalPayable = double.tryParse(loanMap['total_payable']?.toString() ?? '0') ?? 0.0;
        final totalPaid = double.tryParse(loanMap['total_paid']?.toString() ?? '0') ?? 0.0;
        final outstanding = totalPayable - totalPaid;

        // Calculate loan status and filters
        final paymentStatus = _getPaymentStatus(loanMap);
        final loanStatus = _getLoanStatus(loanMap);
        final isOverdue = _isLoanOverdue(loanMap);
        final isTodayPayable = _isTodayPayable(loanMap);

        return {
          'id': loanMap['id']?.toString() ?? '',

          'loanId': loanMap['loan_id']?.toString() ?? loanMap['id']?.toString() ?? 'N/A',
          'customerId': loanMap['c_id']?.toString() ?? customerData['id']?.toString() ?? '',
          'customerName': customerData['c_name']?.toString() ?? 'Unknown Customer',
          'loanAmount': double.tryParse(loanMap['loan_amount']?.toString() ?? '0') ?? 0.0,
          'outstanding': outstanding,
          'overdue': double.tryParse(loanMap['overdue']?.toString() ?? '0') ?? 0.0,
          'paymentStatus': paymentStatus,
          'loanStatus': loanStatus,
          'installmentAmount': double.tryParse(loanMap['installment']?.toString() ?? '0') ?? 0.0,
          'totalPayable': totalPayable,
          'totalPaid': totalPaid,
          'isActive': loanStatus.toLowerCase() == 'active',
          'isOverdue': isOverdue,
          'isTodayPayable': isTodayPayable,
          'nextDueDate': loanMap['next_due_date']?.toString(),
          'createdAt': loanMap['created_at']?.toString(),
        };
      }).toList();

      // Map customers with hasActiveLoan - FIXED mapping
      final customerList = customers.map((cust) {
        final customerMap = _safeCastMap(cust);
        final hasLoan = loans.any((loan) {
          final loanMap = _safeCastMap(loan);
          final loanCustomerId = loanMap['c_id']?.toString();
          final customerId = customerMap['id']?.toString();
          return loanCustomerId == customerId;
        });

        return {
          'id': customerMap['id']?.toString() ?? 'N/A',
          'reg_no': customerMap['reg_no']?.toString() ?? 'N/A',
          'name': customerMap['c_name']?.toString() ?? 'Unknown Customer',
          'phone': customerMap['c_mobile']?.toString() ?? 'No Phone',
          'status': 'Active',
          'hasActiveLoan': hasLoan,
          'profileImage': customerMap['c_face_img']?.toString() ?? '',
          'address': customerMap['c_address']?.toString() ?? 'No Address',
          'email': customerMap['email']?.toString() ?? 'No Email',
          'nic': customerMap['c_nic_no']?.toString() ?? 'No NIC',
          'face_image':customerMap['face_image']?.toString()??'',
        };
      }).toList();

      if (mounted) {
        setState(() {
          _customers = customerList;
          _allLoans = processedLoans;
          _filteredCustomers = customerList;
          _filteredLoans = _applyLoanFilter(processedLoans, _currentLoanFilter);
        });
      }
    } catch (e) {
      debugPrint('Error loading data: $e');
    }
  }

  String _getPaymentStatus(Map<String, dynamic> loan) {
    final totalPayable = double.tryParse(loan['total_payable']?.toString() ?? '0') ?? 0.0;
    final totalPaid = double.tryParse(loan['total_paid']?.toString() ?? '0') ?? 0.0;

    if (totalPaid >= totalPayable) return 'Paid';
    if (totalPaid == 0) return 'Pending';

    // Check if there are overdue payments
    final now = DateTime.now();
    final createdAt = DateTime.tryParse(loan['created_at']?.toString() ?? '');
    if (createdAt != null) {
      final daysSinceCreation = now.difference(createdAt).inDays;
      if (daysSinceCreation > 30) return 'Overdue';
    }

    return 'Current';
  }

  String _getLoanStatus(Map<String, dynamic> loan) {
    final status = loan['status']?.toString() ?? '9';
    switch (status) {
      case '9':
      case 'active':
        return 'Active';
      case '0':
      case 'inactive':
        return 'Inactive';
      case '11':
        return 'Completed';
      default:
        return 'Active';
    }
  }

  bool _isLoanOverdue(Map<String, dynamic> loan) {
    final paymentStatus = _getPaymentStatus(loan);
    return paymentStatus.toLowerCase() == 'overdue';
  }

  bool _isTodayPayable(Map<String, dynamic> loan) {
    try {
      final nextDueDateStr = loan['next_due_date']?.toString();
      if (nextDueDateStr != null) {
        final nextDueDate = DateTime.tryParse(nextDueDateStr);
        if (nextDueDate != null) {
          final now = DateTime.now();
          return nextDueDate.year == now.year &&
              nextDueDate.month == now.month &&
              nextDueDate.day == now.day;
        }
      }

      // Fallback: Check if installment is due based on creation date and payment type
      final createdAtStr = loan['created_at']?.toString();
      final paymentType = loan['payment_type']?.toString().toLowerCase() ?? 'weekly';
      if (createdAtStr != null) {
        final createdAt = DateTime.tryParse(createdAtStr);
        if (createdAt != null) {
          final now = DateTime.now();
          final daysSinceCreation = now.difference(createdAt).inDays;

          // Simple logic based on payment type
          switch (paymentType) {
            case 'daily':
              return daysSinceCreation >= 1;
            case 'weekly':
              return daysSinceCreation % 7 == 0;
            case 'monthly':
              return daysSinceCreation % 30 == 0;
            default:
              return daysSinceCreation % 7 == 0; // Default to weekly
          }
        }
      }
    } catch (e) {
      debugPrint('Error checking today payable: $e');
    }
    return false;
  }

  List<Map<String, dynamic>> _applyLoanFilter(List<Map<String, dynamic>> loans, String filter) {
    switch (filter) {
      case 'active':
        return loans.where((loan) => loan['isActive'] == true).toList();
      case 'overdue':
        return loans.where((loan) => loan['isOverdue'] == true).toList();
      case 'today':
        return loans.where((loan) => loan['isTodayPayable'] == true).toList();
      case 'all':
      default:
        return loans;
    }
  }

  void _onLoanFilterChanged(String filter) {
    setState(() {
      _currentLoanFilter = filter;
      _filteredLoans = _applyLoanFilter(_allLoans, filter);
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      if (_tabController.index == 0) {
        _filteredCustomers = _customers.where((customer) =>
        customer['name'].toLowerCase().contains(query) ||
            customer['reg_no'].toLowerCase().contains(query) ||
            customer['phone'].contains(query)).toList();
      } else {
        _filteredLoans = _applyLoanFilter(_allLoans, _currentLoanFilter).where((loan) =>
        loan['customerName'].toLowerCase().contains(query) ||
            loan['loanId'].toLowerCase().contains(query) ||
            loan['customerId'].toLowerCase().contains(query)).toList();
      }
    });
  }

  void _onRefresh() async {
    await _loadData();
    _refreshController.refreshCompleted();
  }

  void _showLoanSummary(Map<String, dynamic> loan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildLoanSummarySheet(loan),
    );
  }

  void _showCustomerProfile(Map<String, dynamic> customer) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CustomerProfileScreen(customer: customer),
      ),
    );
  }

  void _showPaymentSheet(Map<String, dynamic> loan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _buildPaymentSheet(loan),
    );
  }

  Widget _buildContainer({required Widget child, double? width, double? height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      body: NestedScrollView(
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverAppBar(
              backgroundColor: const Color(0xFF2070EF).withOpacity(0.8),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Customers & Loans',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const Divider(color: Colors.white54),
                ],
              ),
              automaticallyImplyLeading: false,
              elevation: 0,
              pinned: true,
              floating: true,
              bottom: TabBar(
                controller: _tabController,
                labelColor: Colors.blue.shade900,
                unselectedLabelColor: Colors.white60,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                labelStyle: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                unselectedLabelStyle: GoogleFonts.poppins(),
                tabs: const [
                  Tab(text: 'Customers'),
                  Tab(text: 'Active Loans'),
                ],
              ),
            ),
          ];
        },
        body: SmartRefresher(
          controller: _refreshController,
          onRefresh: _onRefresh,
          child: TabBarView(
            controller: _tabController,
            children: [
              // Customers Tab
              _buildCustomersTab(),
              // Active Loans Tab
              _buildLoansTab(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCustomersTab() {
    return Column(
      children: [
        // Search Bar
        Padding(
          padding: const EdgeInsets.all(16),
          child: _buildContainer(
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search customers...',
                prefixIcon: const Icon(Icons.search),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              ),
            ),
          ),
        ),

        // Customers List
        Expanded(
          child: _filteredCustomers.isEmpty
              ? Center(
            child: Text(
              'No customers found',
              style: GoogleFonts.poppins(
                color: Colors.grey.shade600,
                fontSize: 16,
              ),
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _filteredCustomers.length,
            itemBuilder: (context, index) {
              final customer = _filteredCustomers[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _buildCustomerCard(customer, index),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildLoansTab() {
    return Column(
      children: [
        // Search Bar and Filter
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              // Search Bar
              _buildContainer(
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search loans...',
                    prefixIcon: const Icon(Icons.search),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              // Filter Chips
              SizedBox(
                height: 50,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: _loanFilters.entries.map((entry) {
                    final isSelected = _currentLoanFilter == entry.key;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: FilterChip(
                        label: Text(entry.value),
                        selected: isSelected,
                        onSelected: (selected) {
                          _onLoanFilterChanged(entry.key);
                        },
                        backgroundColor: Colors.white,
                        selectedColor: Colors.blue.shade100,
                        checkmarkColor: Colors.blue.shade800,
                        labelStyle: GoogleFonts.poppins(
                          color: isSelected ? Colors.blue.shade800 : Colors.grey.shade700,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ],
          ),
        ),

        // Loans List
        Expanded(
          child: _filteredLoans.isEmpty
              ? Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 64,
                  color: Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  'No ${_loanFilters[_currentLoanFilter]?.toLowerCase()} found',
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade600,
                    fontSize: 16,
                  ),
                ),
                Text(
                  'Try changing the filter or search term',
                  style: GoogleFonts.poppins(
                    color: Colors.grey.shade500,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          )
              : ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _filteredLoans.length,
            itemBuilder: (context, index) {
              final loan = _filteredLoans[index];
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _buildLoanCard(loan, index),
              );
            },
          ),
        ),
      ],
    );
  }
  Widget _buildCustomerCard(Map<String, dynamic> customer, int index) {
    final imageUrl = (customer['face_image'] ?? '').toString().trim();

    return GestureDetector(
      onTap: () => _showCustomerProfile(customer),
      child: _buildContainer(
        child: Container(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // --- Profile Image or Fallback Icon ---
              CircleAvatar(
                radius: 30,
                backgroundColor: Colors.blue.shade100,
                child: ClipOval(
                  child: imageUrl.isNotEmpty
                      ? Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    width: 60,
                    height: 60,
                    errorBuilder: (context, error, stackTrace) => Icon(
                      Icons.person,
                      color: Colors.blue.shade800,
                      size: 30,
                    ),
                  )
                      : Icon(
                    Icons.person,
                    color: Colors.blue.shade800,
                    size: 30,
                  ),
                ),
              ),
              const SizedBox(width: 12),

              // --- Customer Info ---
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      customer['name'] ?? 'Unknown',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      'ID: ${customer['reg_no'] ?? 'N/A'}',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                    Text(
                      customer['phone'] ?? '',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),

              // --- Status and Loan Icon ---
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: (customer['status'] == 'Active')
                          ? Colors.green.shade100
                          : Colors.orange.shade100,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      customer['status'] ?? 'Unknown',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: (customer['status'] == 'Active')
                            ? Colors.green.shade800
                            : Colors.orange.shade800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (customer['hasActiveLoan'] == true)
                    IconButton(
                      onPressed: () {
                        Map<String, dynamic>? foundLoan;
                        try {
                          for (final loan in _allLoans) {
                            if (loan['customerId'] == customer['id'] &&
                                loan['isActive'] == true) {
                              foundLoan = loan;
                              break;
                            }
                          }
                        } catch (e) {
                          debugPrint('Error finding loan: $e');
                        }

                        if (foundLoan != null && foundLoan.isNotEmpty) {
                          _showLoanSummary(foundLoan);
                        } else {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('No active loan found for this customer'),
                              backgroundColor: Colors.orange,
                            ),
                          );
                        }
                      },
                      icon: Icon(
                        Icons.account_balance_wallet,
                        color: Colors.blue.shade700,
                        size: 20,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                ],
              ),
            ],
          ),
        ),
      ).animate().fadeIn(delay: (100 * index).ms).slideX(begin: 0.5, end: 0),
    );
  }


  Widget _buildLoanCard(Map<String, dynamic> loan, int index) {
    return _buildContainer(
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Loan Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loan['customerName'],
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  Text(
                    'Loan ID: ${loan['loanId']}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  Text(
                    'Amount: Rs.${loan['loanAmount'].toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  Text(
                    'Outstanding: Rs.${loan['outstanding'].toStringAsFixed(2)}',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: Colors.grey.shade600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusColor(loan['paymentStatus']),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.payments, size: 13),
                            const SizedBox(width: 2),
                            Text(
                              loan['paymentStatus'],
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: _getStatusColor(loan['loanStatus']),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.timelapse, size: 13),
                            const SizedBox(width: 2),
                            Text(
                              loan['loanStatus'],
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                      ),
                      /*if (loan['isOverdue']) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning, size: 13),
                              const SizedBox(width: 2),
                              Text(
                                'Overdue',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],*/
                      if (loan['isTodayPayable']) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.shade600,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.today, size: 13),
                              const SizedBox(width: 2),
                              Text(
                                'Today',
                                style: GoogleFonts.poppins(
                                  fontSize: 10,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),

            // Action Buttons
            Column(
              children: [
                IconButton(
                  onPressed: () {
                    Map<String, dynamic>? foundCustomer;
                    try {
                      for (final customer in _customers) {
                        if (customer['id'] == loan['customerId']) {
                          foundCustomer = customer;
                          break;
                        }
                      }
                    } catch (e) {
                      debugPrint('Error finding customer: $e');
                    }

                    if (foundCustomer != null && foundCustomer.isNotEmpty) {
                      _showCustomerProfile(foundCustomer);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Customer not found'),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                  },
                  icon: Icon(
                    Icons.person_outline,
                    color: Colors.blue.shade700,
                  ),
                ),
                if(loan['outstanding'] > 0) ...[
                IconButton(
                  onPressed: () => _showPaymentSheet(loan),
                  icon: Icon(
                    Icons.payment,
                    color: Colors.green.shade700,
                  )
                ),],
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (100 * index).ms).slideX(begin: -0.5, end: 0);
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'active':
      case 'current':
      case 'paid':
        return Colors.green.shade600;
      case 'overdue':
        return Colors.red.shade600;
      case 'pending':
        return Colors.orange.shade600;
      case 'inactive':
        return Colors.grey.shade600;
      default:
        return Colors.blue.shade600;
    }
  }

  Widget _buildLoanSummarySheet(Map<String, dynamic> loan) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade900,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(25),
                topRight: Radius.circular(25),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.account_balance_wallet, color: Colors.white),
                const SizedBox(width: 10),
                Text(
                  'Loan Summary',
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Loan Details
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildSummaryItem('Loan ID', loan['loanId']),
                  _buildSummaryItem('Customer', loan['customerName']),
                  _buildSummaryItem('Loan Amount', 'Rs.${loan['loanAmount'].toStringAsFixed(2)}'),
                  _buildSummaryItem('Total Payable', 'Rs.${loan['totalPayable'].toStringAsFixed(2)}'),
                  _buildSummaryItem('Total Paid', 'Rs.${loan['totalPaid'].toStringAsFixed(2)}'),
                  _buildSummaryItem('Outstanding', 'Rs.${loan['outstanding'].toStringAsFixed(2)}'),
                  _buildSummaryItem('Installment', 'Rs.${loan['installmentAmount'].toStringAsFixed(2)}'),
                  _buildSummaryItem('Payment Status', loan['paymentStatus']),
                  _buildSummaryItem('Loan Status', loan['loanStatus']),

                  const SizedBox(height: 20),

                  // Pay Button
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context); // Close summary
                        _showPaymentSheet(loan);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        'Collect Payment',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Text(
            '$label:',
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: GoogleFonts.poppins(
              color: Colors.blue.shade900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSheet(Map<String, dynamic> loan) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(25),
          topRight: Radius.circular(25),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: PaymentForm(loan: loan,userInfo: _user),
    );
  }
}

// Customer Profile Screen
class CustomerProfileScreen extends StatelessWidget {
  final Map<String, dynamic> customer;

  const CustomerProfileScreen({super.key, required this.customer});

  Widget _buildContainer({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildProfileItem(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100,
            child: Text(
              '$label:',
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : 'Not Available',
              style: GoogleFonts.poppins(
                color: Colors.grey.shade700,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = (customer['face_image'] ?? '').toString().trim();

    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        title: Text(
          'Customer Profile',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF2070EF).withOpacity(0.8),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // ─── Profile Header ───
            _buildContainer(
              child: Container(
                padding: const EdgeInsets.all(20),
                width: double.infinity,
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (imageUrl.isNotEmpty) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => _ImagePreviewScreen(imageUrl: imageUrl),
                            ),
                          );
                        }
                      },
                      child: CircleAvatar(
                        radius: 45,
                        backgroundColor: Colors.blue.shade100,
                        child: ClipOval(
                          child: imageUrl.isNotEmpty
                              ? Image.network(
                            imageUrl,
                            width: 90,
                            height: 90,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => Icon(
                              Icons.person,
                              size: 50,
                              color: Colors.blue.shade800,
                            ),
                          )
                              : Icon(
                            Icons.person,
                            size: 50,
                            color: Colors.blue.shade800,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      customer['name'] ?? 'Unknown',
                      style: GoogleFonts.poppins(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      customer['reg_no'] ?? '',
                      style: GoogleFonts.poppins(
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: (customer['status'] == 'Active')
                            ? Colors.green.shade100
                            : Colors.orange.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        customer['status'] ?? 'Unknown',
                        style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: (customer['status'] == 'Active')
                              ? Colors.green.shade800
                              : Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // ─── Customer Details ───
            _buildContainer(
              child: Container(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Contact Information',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildProfileItem('Phone', customer['phone']),
                    _buildProfileItem('Email', customer['email']),
                    _buildProfileItem('NIC', customer['nic']),
                    const SizedBox(height: 8),
                    _buildProfileItem('Address', customer['address']),
                    const SizedBox(height: 8),
                    _buildProfileItem(
                      'Active Loan',
                      customer['hasActiveLoan'] == true ? 'Yes' : 'No',
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

}
class _ImagePreviewScreen extends StatelessWidget {
  final String imageUrl;

  const _ImagePreviewScreen({required this.imageUrl});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        iconTheme: const IconThemeData(color: Colors.white),
      ),
      body: Center(
        child: InteractiveViewer(
          child: Image.network(
            imageUrl,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) => Icon(
              Icons.broken_image,
              color: Colors.white,
              size: 100,
            ),
          ),
        ),
      ),
    );
  }
}

// Payment Form Widget (keep the same as before)
class PaymentForm extends StatefulWidget {
  final Map<String, dynamic> loan;
  final Map<String, dynamic>? userInfo; // Pass from parent if needed

  const PaymentForm({super.key, required this.loan, this.userInfo});

  @override
  State<PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<PaymentForm> {
  final TextEditingController _amountController = TextEditingController();
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    final installment = widget.loan['installmentAmount']?.toStringAsFixed(2) ?? '0.00';
    _amountController.text = installment;
  }

  Future<void> _processPayment() async {
    print(widget.userInfo);
    final enteredAmount = _amountController.text.trim();
    if (enteredAmount.isEmpty || double.tryParse(enteredAmount) == null || double.parse(enteredAmount) <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter a valid amount")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final uId = widget.userInfo?['id']?.toString() ?? '';
      final lId = widget.loan['id']?.toString() ;
      final res = await sendPay(lId!, enteredAmount, uId);

      if (!mounted) return;

      if (res['status'] == 'success') {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Payment of Rs.$enteredAmount made for Loan $lId"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context); // Close sheet
        if (mounted) {
          // Optionally refresh parent
          // await _loadData();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Payment Failed!"), backgroundColor: Colors.red),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showReceipt() {
    final amount = _amountController.text;
    final loanId = widget.loan['loanId'] ?? 'N/A';
    final customer = widget.loan['customerName'] ?? 'Unknown';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade600),
            const SizedBox(width: 8),
            Text('Payment Success', style: GoogleFonts.poppins(fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Rs.$amount collected successfully!', style: GoogleFonts.poppins(fontSize: 16)),
            const SizedBox(height: 12),
            _receiptRow('Loan ID', loanId),
            _receiptRow('Customer', customer),
            _receiptRow('Amount', 'Rs.$amount'),
            _receiptRow('Date', DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now())),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.download, size: 18),
            label: const Text('Download'),
            onPressed: () {
              // TODO: Generate PDF receipt
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Receipt download coming soon!')),
              );
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              Navigator.pop(context);
            },
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _receiptRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text('$label:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13))),
          Expanded(child: Text(value, style: GoogleFonts.poppins(fontSize: 13))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(topLeft: Radius.circular(25), topRight: Radius.circular(25)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.shade900,
              borderRadius: const BorderRadius.only(topLeft: Radius.circular(25), topRight: Radius.circular(25)),
            ),
            child: Row(
              children: [
                const Icon(Icons.payment, color: Colors.white),
                const SizedBox(width: 10),
                Text(
                  'Collect Payment',
                  style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Body
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  _buildDetail('Loan ID', widget.loan['loanId'] ?? 'N/A'),
                  _buildDetail('Customer', widget.loan['customerName'] ?? 'Unknown'),
                  _buildDetail('Outstanding', 'Rs.${widget.loan['outstanding']?.toStringAsFixed(2) ?? '0.00'}'),
                  _buildDetail('Installment', 'Rs.${widget.loan['installmentAmount']?.toStringAsFixed(2) ?? '0.00'}'),

                  const SizedBox(height: 24),

                  // Amount Input
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Payment Amount',
                      prefixText: 'Rs. ',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Confirm Button
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: ElevatedButton.icon(
                      icon: _isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Icon(Icons.check_circle),
                      label: Text(
                        _isLoading ? 'Processing...' : 'Confirm Payment',
                        style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        elevation: 4,
                      ),
                      onPressed: _isLoading ? null : _processPayment,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetail(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Text('$label:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)),
          const Spacer(),
          Text(value, style: GoogleFonts.poppins(color: Colors.blue.shade900, fontSize: 14)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }
}