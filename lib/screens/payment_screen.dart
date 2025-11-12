import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';

import '../hive/loans_prefs.dart';
import '../api/con.dart';
import '../hive/user_prefs.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key});
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final RefreshController _refreshController = RefreshController(initialRefresh: false);
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _dateFromController = TextEditingController();
  final TextEditingController _dateToController = TextEditingController();

  List<Map<String, dynamic>> _payments = [];
  List<Map<String, dynamic>> _filteredPayments = [];
  bool _isLoading = true;
  bool _isFirstLoad = true;

  // Filter states
  String _currentFilter = 'today'; // 'today', 'all', 'custom'
  final Map<String, String> _filterOptions = {
    'today': 'Today',
    'all': 'All Payments',
    'custom': 'Custom Date',
  };

  @override
  void initState() {
    super.initState();
    _setDefaultDateFilter();
    _loadData();
    _searchController.addListener(_onSearchChanged);
  }

  void _setDefaultDateFilter() {
    final today = DateTime.now();
    _dateFromController.text = DateFormat('yyyy-MM-dd').format(today);
    _dateToController.text = DateFormat('yyyy-MM-dd').format(today);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _dateFromController.dispose();
    _dateToController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    if (_isFirstLoad) {
      setState(() {
        _isLoading = true;
        _isFirstLoad = false;
      });
    }

    try {
      // Load recent payments first for faster display
      final payments = await LoansPrefs.getRecentPayments(limit: 50);

      if (mounted) {
        setState(() {
          _payments = payments;
          _filteredPayments = _applyDateFilter(payments);
          _isLoading = false;
        });
      }

      // Load all payments in background
      _loadAllPaymentsInBackground();

    } catch (e) {
      debugPrint('Error loading payments: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load payments: $e')),
        );
      }
    }
  }

  Future<void> _loadAllPaymentsInBackground() async {
    try {
      final allPayments = await LoansPrefs.getAllPayments();
      if (mounted) {
        setState(() {
          _payments = allPayments;
          _filteredPayments = _applyDateFilter(allPayments);
        });
      }
    } catch (e) {
      debugPrint('Background payment load error: $e');
    }
  }

  List<Map<String, dynamic>> _applyDateFilter(List<Map<String, dynamic>> payments) {
    switch (_currentFilter) {
      case 'today':
        final today = DateTime.now();
        return payments.where((payment) {
          final dateStr = payment['createdAt']?.toString() ?? '';
          final date = DateTime.tryParse(dateStr);
          if (date == null) return false;
          return date.year == today.year &&
              date.month == today.month &&
              date.day == today.day;
        }).toList();

      case 'all':
        return payments;

      case 'custom':
        final fromText = _dateFromController.text.trim();
        final toText = _dateToController.text.trim();

        if (fromText.isEmpty && toText.isEmpty) return payments;

        return payments.where((payment) {
          final dateStr = payment['createdAt']?.toString() ?? '';
          final date = DateTime.tryParse(dateStr);
          if (date == null) return false;

          DateTime? from;
          DateTime? to;

          if (fromText.isNotEmpty) {
            try {
              from = DateFormat('yyyy-MM-dd').parse(fromText);
            } catch (_) {
              return false;
            }
          }

          if (toText.isNotEmpty) {
            try {
              to = DateFormat('yyyy-MM-dd').parse(toText);
            } catch (_) {
              return false;
            }
          }

          final afterFrom = from == null || date.isAfter(from.subtract(const Duration(days: 1)));
          final beforeTo = to == null || date.isBefore(to.add(const Duration(days: 1)));

          return afterFrom && beforeTo;
        }).toList();

      default:
        return payments;
    }
  }

  void _onFilterChanged(String filter) {
    setState(() {
      _currentFilter = filter;
      _filteredPayments = _applyDateFilter(_payments);
    });
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase();
    _applyFilters(query: query);
  }

  void _applyFilters({String query = ''}) {
    final dateFilteredPayments = _applyDateFilter(_payments);

    setState(() {
      _filteredPayments = dateFilteredPayments.where((p) {
        return query.isEmpty ||
            p['customerName'].toString().toLowerCase().contains(query) ||
            p['loanId'].toString().toLowerCase().contains(query) ||
            p['paymentId'].toString().toLowerCase().contains(query);
      }).toList();
    });
  }

  void _onRefresh() async {
    await _loadData();
    _refreshController.refreshCompleted();
  }

  void _showCollectPayment() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _buildCollectPaymentSheet(),
    );
  }

  Widget _buildSolidContainer({required Widget child, double? width, double? height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blue.shade50,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(
          'Payment History',
          style: GoogleFonts.poppins(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF2070EF),
        elevation: 0,
        actions: [
          /*IconButton(
            icon: const Icon(Icons.add_circle_outline),
            onPressed: _showCollectPayment,
          ),*/
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SmartRefresher(
        controller: _refreshController,
        onRefresh: _onRefresh,
        child: Column(
          children: [
            // Search + Date Filters
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Filter Chips
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: _filterOptions.entries.map((entry) {
                        final isSelected = _currentFilter == entry.key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: FilterChip(
                            label: Text(entry.value),
                            selected: isSelected,
                            onSelected: (selected) {
                              _onFilterChanged(entry.key);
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
                  const SizedBox(height: 12),

                  // Search Bar
                  _buildSolidContainer(
                    child: TextField(
                      controller: _searchController,
                      decoration: const InputDecoration(
                        hintText: 'Search payments...',
                        prefixIcon: Icon(Icons.search),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Date Range (only show for custom filter)
                  if (_currentFilter == 'custom')
                    Row(
                      children: [
                        Expanded(
                          child: _buildSolidContainer(
                            child: TextField(
                              controller: _dateFromController,

                              readOnly: true,
                              onTap: () => _pickDate(_dateFromController, 'From'),
                              decoration: const InputDecoration(
                                hintText: 'From Date',
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(horizontal: 16,vertical: 16),
                                prefixIcon: Icon(Icons.calendar_today, size: 15),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: _buildSolidContainer(
                            child: TextField(
                              controller: _dateToController,
                              readOnly: true,
                              onTap: () => _pickDate(_dateToController, 'To'),
                              decoration: const InputDecoration(
                                hintText: 'To Date',
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(horizontal: 16,vertical: 16),
                                prefixIcon: Icon(Icons.calendar_today, size: 15),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Filter Summary
            if (_currentFilter == 'today')
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Icon(Icons.today, size: 16, color: Colors.blue.shade700),
                    const SizedBox(width: 4),
                    Text(
                      'Showing today\'s payments',
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        color: Colors.blue.shade700,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),

            // Payments List
            Expanded(
              child: _filteredPayments.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                        _currentFilter == 'today' ? Icons.today_outlined : Icons.receipt_long,
                        size: 64,
                        color: Colors.grey.shade400
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _currentFilter == 'today'
                          ? 'No payments today'
                          : 'No payments found',
                      style: GoogleFonts.poppins(color: Colors.grey.shade600, fontSize: 16),
                    ),
                    if (_searchController.text.isNotEmpty)
                      Text(
                        'Try adjusting search',
                        style: GoogleFonts.poppins(color: Colors.grey.shade500, fontSize: 12),
                      ),
                    if (_currentFilter == 'custom' &&
                        (_dateFromController.text.isNotEmpty || _dateToController.text.isNotEmpty))
                      Text(
                        'Try adjusting date range',
                        style: GoogleFonts.poppins(color: Colors.grey.shade500, fontSize: 12),
                      ),
                  ],
                ),
              )
                  : ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _filteredPayments.length,
                itemBuilder: (context, index) {
                  final payment = _filteredPayments[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: _buildPaymentCard(payment, index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDate(TextEditingController controller, String label) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: const ColorScheme.light(primary: Color(0xFF2070EF))),
        child: child!,
      ),
    );
    if (picked != null) {
      controller.text = DateFormat('yyyy-MM-dd').format(picked);
      _applyFilters(query: _searchController.text);
    }
  }

  Widget _buildPaymentCard(Map<String, dynamic> payment, int index) {
    final dateStr = payment['createdAt']?.toString() ?? '';
    final date = DateTime.tryParse(dateStr);
    final formattedDate = date != null ? DateFormat('dd MMM yyyy • HH:mm').format(date) : 'N/A';
    print(payment);
    // Check if payment is from today
    final isToday = date != null &&
        date.year == DateTime.now().year &&
        date.month == DateTime.now().month &&
        date.day == DateTime.now().day;

    return _buildSolidContainer(
      child: Container(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    payment['customerName'],
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16),
                  ),
                  Text(
                    'Payment ID: ${payment['paymentId']}',
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  Text(
                    'Loan ID: ${payment['loanId']}',
                    style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  Row(
                    children: [
                      Text(
                        formattedDate,
                        style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade600),
                      ),
                      if (isToday) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.green.shade100,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Today',
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: Colors.green.shade800,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            // Amount + Actions
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  'Rs.${(payment['amount'] as num).toStringAsFixed(2)}',
                  style: GoogleFonts.poppins(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.green.shade700,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.green.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Completed',
                    style: GoogleFonts.poppins(fontSize: 10, color: Colors.green.shade800),
                  ),
                ),
                const SizedBox(height: 8),
                IconButton(
                  onPressed: () => _viewPaymentDetails(payment),
                  icon: Icon(Icons.visibility, color: Colors.blue.shade700),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ],
        ),
      ),
    ).animate().fadeIn(delay: (100 * index).ms).slideX(begin: 0.5, end: 0);
  }

  void _viewPaymentDetails(Map<String, dynamic> payment) {
    final date = DateTime.tryParse(payment['createdAt'] ?? '') ?? DateTime.now();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.receipt, color: Colors.green.shade600),
            const SizedBox(width: 8),
            Text('Payment Details', style: GoogleFonts.poppins(fontWeight: FontWeight.bold,fontSize: 15)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildDetailRow('Payment ID', payment['paymentId']),
            _buildDetailRow('Loan ID', payment['loanId']),
            _buildDetailRow('Customer', payment['customerName']),
            _buildDetailRow('Amount', 'Rs ${(payment['amount'] as num).toStringAsFixed(2)}'),
            _buildDetailRow('Date', DateFormat('dd MMM yyyy').format(date)),
            _buildDetailRow('Time', DateFormat('HH:mm').format(date)),
            _buildDetailRow('Status', 'Completed'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
          /*TextButton(
            onPressed: () {
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Receipt download coming soon!')),
              );
            },
            child: const Text('Download Receipt'),
          ),*/
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(width: 100, child: Text('$label:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 13))),
          Expanded(child: Text(value, style: GoogleFonts.poppins(fontSize: 13))),
        ],
      ),
    );
  }

  Widget _buildCollectPaymentSheet() {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(25), topRight: Radius.circular(25)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, -5))],
      ),
      child: const CollectPaymentForm(),
    );
  }
}

// ──────────────────────────────────────
// COLLECT PAYMENT FORM
// ──────────────────────────────────────
class CollectPaymentForm extends StatefulWidget {
  const CollectPaymentForm({super.key});
  @override
  State<CollectPaymentForm> createState() => _CollectPaymentFormState();
}

class _CollectPaymentFormState extends State<CollectPaymentForm> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  Map<String, dynamic>? _selectedLoan;
  Map<String, dynamic> _user = {};
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    final user = await UserPrefs.getUserInfo();
    if (mounted) setState(() => _user = user ?? {});
  }

  Future<void> _searchLoans() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      // Simulate API or search from cached loans
      final loans = await LoansPrefs.getLoans();
      final matches = loans.where((loan) {
        final name = (loan['customer']?['c_name'] ?? '').toString().toLowerCase();
        final loanId = (loan['loan_id'] ?? loan['id'] ?? '').toString().toLowerCase();
        return name.contains(query.toLowerCase()) || loanId.contains(query.toLowerCase());
      }).take(5).map((loan) {
        final customer = loan['customer'] ?? {};
        final outstanding = (double.tryParse(loan['total_payable']?.toString() ?? '0') ?? 0) -
            (double.tryParse(loan['total_paid']?.toString() ?? '0') ?? 0);
        return {
          'loanId': loan['loan_id'] ?? loan['id'] ?? 'N/A',
          'customerName': customer['c_name'] ?? 'Unknown',
          'outstanding': outstanding,
          'overdue': double.tryParse(loan['overdue']?.toString() ?? '0') ?? 0,
          'installmentAmount': double.tryParse(loan['installment']?.toString() ?? '0') ?? 0,
          'raw': loan,
        };
      }).toList();

      if (mounted) setState(() => _searchResults = matches);
    } catch (e) {
      debugPrint('Search error: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _selectLoan(Map<String, dynamic> loan) {
    setState(() {
      _selectedLoan = loan;
      _amountController.text = loan['installmentAmount'].toStringAsFixed(2);
    });
  }

  Future<void> _processPayment() async {
    if (_selectedLoan == null) return;
    final amount = double.tryParse(_amountController.text);
    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter valid amount')));
      return;
    }

    setState(() => _isLoading = true);
    try {
      final loanId = _selectedLoan!['raw']['id']?.toString() ?? _selectedLoan!['loanId'];
      final userId = _user['id']?.toString() ?? '';
      final res = await sendPay(loanId, amount.toString(), userId);

      if (!mounted) return;

      if (res['status'] == 'success') {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Payment of ₹${amount.toStringAsFixed(2)} recorded')),
        );
        // Optional: refresh parent
        if (context.findAncestorStateOfType<_PaymentScreenState>() != null) {
          context.findAncestorStateOfType<_PaymentScreenState>()!._loadData();
        }
      } else {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment failed')));
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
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
              Text('Collect Payment', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
              const Spacer(),
              IconButton(icon: const Icon(Icons.close, color: Colors.white), onPressed: () => Navigator.pop(context)),
            ],
          ),
        ),

        // Search
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  labelText: 'Search by Customer or Loan ID',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  suffixIcon: IconButton(icon: const Icon(Icons.search), onPressed: _searchLoans),
                ),
              ),
              if (_isLoading) ...[
                const SizedBox(height: 16),
                const LinearProgressIndicator(),
              ],
              if (_searchResults.isNotEmpty) ...[
                const SizedBox(height: 16),
                ..._searchResults.map((loan) => _buildLoanOption(loan)),
              ],
            ],
          ),
        ),

        // Selected Loan Details
        if (_selectedLoan != null) ...[
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildPaymentDetail('Loan ID', _selectedLoan!['loanId']),
                  _buildPaymentDetail('Customer', _selectedLoan!['customerName']),
                  _buildPaymentDetail('Total Outstanding', '₹${_selectedLoan!['outstanding'].toStringAsFixed(2)}'),
                  _buildPaymentDetail('Total Overdue', '₹${_selectedLoan!['overdue'].toStringAsFixed(2)}'),
                  _buildPaymentDetail('Installment Amount', '₹${_selectedLoan!['installmentAmount'].toStringAsFixed(2)}'),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _amountController,
                    keyboardType: TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Payment Amount',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      prefixText: '₹ ',
                    ),
                  ),
                  const SizedBox(height: 30),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _processPayment,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _isLoading
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : Text('Confirm Payment', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 16, color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildLoanOption(Map<String, dynamic> loan) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(loan['customerName'], style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        subtitle: Text('Loan ID: ${loan['loanId']} • Outstanding: ₹${loan['outstanding'].toStringAsFixed(2)}'),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () => _selectLoan(loan),
      ),
    );
  }

  Widget _buildPaymentDetail(String label, String value) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.grey.shade50, borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Text('$label:', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          const Spacer(),
          Text(value, style: GoogleFonts.poppins(color: Colors.blue.shade900)),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _amountController.dispose();
    super.dispose();
  }
}