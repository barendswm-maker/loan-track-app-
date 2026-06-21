// lib/screens/customer_detail_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/customer.dart';
import '../models/loan.dart';
import '../models/payment.dart';
import '../services/database_service.dart';
import '../services/whatsapp_service.dart';
import '../widgets/common_widgets.dart';

class CustomerDetailScreen extends StatefulWidget {
  final Customer customer;
  const CustomerDetailScreen({super.key, required this.customer});

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen>
    with SingleTickerProviderStateMixin {
  final _db = DatabaseService();
  final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
  late TabController _tabs;
  List<Loan> _loans = [];
  List<Payment> _payments = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final loans = await _db.getLoansByCustomer(widget.customer.id);
    final payments = await _db.getPaymentsByCustomer(widget.customer.id);
    setState(() {
      _loans = loans;
      _payments = payments;
      _loading = false;
    });
  }

  double get _totalBorrowed => _loans.fold(0, (s, l) => s + l.principal);
  double get _totalPaid => _payments.fold(0, (s, p) => s + p.amount);
  double get _outstanding => _loans.fold(0, (s, l) => s + l.balance);

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return Scaffold(
      backgroundColor: AppTheme.surface,
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primary, Color(0xFF2A5298)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white.withOpacity(0.2),
                          child: Text(c.name[0].toUpperCase(),
                              style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(height: 10),
                        Text(c.name,
                            style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
                        Text(c.phone, style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 14)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.message_rounded, color: Colors.white),
                onPressed: () {
                  if (_loans.isNotEmpty) {
                    WhatsAppService.sendLoanStatement(customer: c, loan: _loans.first);
                  }
                },
                tooltip: 'WhatsApp',
              ),
            ],
          ),
        ],
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
            : Column(
                children: [
                  // Summary row
                  Container(
                    color: AppTheme.card,
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        _stat('Borrowed', _currency.format(_totalBorrowed)),
                        _divider(),
                        _stat('Paid', _currency.format(_totalPaid), color: AppTheme.accent),
                        _divider(),
                        _stat('Balance', _currency.format(_outstanding),
                            color: _outstanding > 0 ? AppTheme.danger : AppTheme.accent),
                      ],
                    ),
                  ),
                  TabBar(
                    controller: _tabs,
                    labelColor: AppTheme.primary,
                    unselectedLabelColor: AppTheme.textSecondary,
                    indicatorColor: AppTheme.primary,
                    tabs: [
                      Tab(text: 'Loans (${_loans.length})'),
                      Tab(text: 'Payments (${_payments.length})'),
                    ],
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabs,
                      children: [
                        _LoansList(loans: _loans, currency: _currency),
                        _PaymentsList(payments: _payments, currency: _currency),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _stat(String label, String value, {Color? color}) => Expanded(
        child: Column(children: [
          Text(value,
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w700, color: color ?? AppTheme.textPrimary)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ]),
      );

  Widget _divider() => Container(height: 32, width: 1, color: AppTheme.divider);
}

class _LoansList extends StatelessWidget {
  final List<Loan> loans;
  final NumberFormat currency;
  const _LoansList({required this.loans, required this.currency});

  Color _statusColor(LoanStatus s) {
    switch (s) {
      case LoanStatus.active: return AppTheme.primary;
      case LoanStatus.completed: return AppTheme.accent;
      case LoanStatus.defaulted: return AppTheme.danger;
      case LoanStatus.pending: return AppTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (loans.isEmpty) {
      return const Center(child: Text('No loans', style: TextStyle(color: AppTheme.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: loans.length,
      itemBuilder: (_, i) {
        final l = loans[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text(currency.format(l.principal),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                StatusBadge(
                    label: l.status.name.toUpperCase(), color: _statusColor(l.status)),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: l.progressPercent.clamp(0.0, 1.0),
                backgroundColor: AppTheme.divider,
                valueColor: AlwaysStoppedAnimation(_statusColor(l.status)),
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 8),
              InfoRow(label: 'Balance', value: currency.format(l.balance),
                  valueColor: l.balance > 0 ? AppTheme.danger : AppTheme.accent),
              InfoRow(label: 'Rate', value: '${l.interestRate}%/mo'),
              InfoRow(label: 'Due', value: DateFormat('dd MMM yyyy').format(l.dueDate),
                  valueColor: l.isOverdue ? AppTheme.danger : null),
            ]),
          ),
        );
      },
    );
  }
}

class _PaymentsList extends StatelessWidget {
  final List<Payment> payments;
  final NumberFormat currency;
  const _PaymentsList({required this.payments, required this.currency});

  @override
  Widget build(BuildContext context) {
    if (payments.isEmpty) {
      return const Center(child: Text('No payments yet', style: TextStyle(color: AppTheme.textSecondary)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: payments.length,
      itemBuilder: (_, i) {
        final p = payments[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: Container(
              width: 40, height: 40,
              decoration: BoxDecoration(color: AppTheme.accentLight, borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.arrow_downward_rounded, color: AppTheme.accent, size: 20),
            ),
            title: Text(currency.format(p.amount),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            subtitle: Text('${p.methodLabel} · ${DateFormat('dd MMM yyyy').format(p.paidAt)}'),
            trailing: p.note != null
                ? Tooltip(message: p.note!, child: const Icon(Icons.info_outline, size: 16))
                : null,
          ),
        );
      },
    );
  }
}
