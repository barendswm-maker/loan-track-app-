// lib/screens/loans_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/loan.dart';
import '../models/customer.dart';
import '../services/database_service.dart';
import '../widgets/common_widgets.dart';

class LoansScreen extends StatefulWidget {
  const LoansScreen({super.key});

  @override
  State<LoansScreen> createState() => _LoansScreenState();
}

class _LoansScreenState extends State<LoansScreen> with SingleTickerProviderStateMixin {
  final _db = DatabaseService();
  final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
  late TabController _tabs;
  List<Loan> _all = [];
  List<Customer> _customers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final loans = await _db.getLoans();
    final customers = await _db.getCustomers();
    setState(() {
      _all = loans;
      _customers = customers;
      _loading = false;
    });
  }

  List<Loan> get _active => _all.where((l) => l.status == LoanStatus.active).toList();
  List<Loan> get _overdue => _all.where((l) => l.isOverdue).toList();
  List<Loan> get _completed => _all.where((l) => l.status == LoanStatus.completed).toList();

  Customer? _customerFor(String id) =>
      _customers.cast<Customer?>().firstWhere((c) => c?.id == id, orElse: () => null);

  void _openAddLoan() async {
    final result = await showModalBottomSheet<Loan>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _LoanForm(customers: _customers),
    );
    if (result != null) {
      await _db.insertLoan(result);
      _load();
    }
  }

  Color _statusColor(LoanStatus s) {
    switch (s) {
      case LoanStatus.active: return AppTheme.primary;
      case LoanStatus.completed: return AppTheme.accent;
      case LoanStatus.defaulted: return AppTheme.danger;
      case LoanStatus.pending: return AppTheme.warning;
    }
  }

  Widget _buildList(List<Loan> loans) {
    if (loans.isEmpty) {
      return const Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.account_balance_outlined, size: 48, color: AppTheme.divider),
          SizedBox(height: 12),
          Text('No loans here', style: TextStyle(color: AppTheme.textSecondary)),
        ]),
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: loans.length,
      itemBuilder: (_, i) {
        final l = loans[i];
        final customer = _customerFor(l.customerId);
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Expanded(
                  child: Text(customer?.name ?? 'Unknown',
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                ),
                StatusBadge(
                  label: l.isOverdue ? 'OVERDUE' : l.status.name.toUpperCase(),
                  color: l.isOverdue ? AppTheme.danger : _statusColor(l.status),
                ),
              ]),
              const SizedBox(height: 4),
              Text(customer?.phone ?? '', style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              const Divider(height: 16),
              Row(children: [
                Expanded(child: InfoRow(label: 'Principal', value: _currency.format(l.principal))),
                Expanded(child: InfoRow(label: 'Balance', value: _currency.format(l.balance),
                    valueColor: l.balance > 0 ? AppTheme.danger : AppTheme.accent)),
              ]),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: l.progressPercent.clamp(0.0, 1.0),
                backgroundColor: AppTheme.divider,
                valueColor: AlwaysStoppedAnimation(_statusColor(l.status)),
                borderRadius: BorderRadius.circular(4),
                minHeight: 6,
              ),
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.calendar_today_rounded, size: 12, color: AppTheme.textSecondary),
                const SizedBox(width: 4),
                Text('Due: ${DateFormat('dd MMM yyyy').format(l.dueDate)}',
                    style: TextStyle(
                        fontSize: 12,
                        color: l.isOverdue ? AppTheme.danger : AppTheme.textSecondary,
                        fontWeight: l.isOverdue ? FontWeight.w600 : FontWeight.w400)),
                const Spacer(),
                Text('${l.interestRate}%/mo',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
              ]),
            ]),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Loans'),
        bottom: TabBar(
          controller: _tabs,
          labelColor: AppTheme.primary,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.primary,
          tabs: [
            Tab(text: 'Active (${_active.length})'),
            Tab(text: 'Overdue (${_overdue.length})'),
            Tab(text: 'Completed'),
          ],
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : TabBarView(
              controller: _tabs,
              children: [
                _buildList(_active),
                _buildList(_overdue),
                _buildList(_completed),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddLoan,
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('New Loan', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _LoanForm extends StatefulWidget {
  final List<Customer> customers;
  const _LoanForm({required this.customers});

  @override
  State<_LoanForm> createState() => _LoanFormState();
}

class _LoanFormState extends State<_LoanForm> {
  final _formKey = GlobalKey<FormState>();
  Customer? _selectedCustomer;
  final _principal = TextEditingController();
  final _rate = TextEditingController(text: '2.0');
  final _duration = TextEditingController(text: '12');
  final _purpose = TextEditingController();
  InterestType _type = InterestType.flat;
  DateTime _startDate = DateTime.now();

  double get _totalRepayable {
    final p = double.tryParse(_principal.text) ?? 0;
    final r = double.tryParse(_rate.text) ?? 0;
    final d = int.tryParse(_duration.text) ?? 0;
    return p + (p * (r / 100) * d);
  }

  double get _monthlyPayment {
    final d = int.tryParse(_duration.text) ?? 1;
    return d > 0 ? _totalRepayable / d : 0;
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottom),
      child: Form(
        key: _formKey,
        onChanged: () => setState(() {}),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('New Loan', style: Theme.of(context).textTheme.titleLarge),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 20),

              // Customer picker
              DropdownButtonFormField<Customer>(
                decoration: const InputDecoration(labelText: 'Customer *'),
                value: _selectedCustomer,
                items: widget.customers
                    .map((c) => DropdownMenuItem(value: c, child: Text(c.name)))
                    .toList(),
                onChanged: (v) => setState(() => _selectedCustomer = v),
                validator: (v) => v == null ? 'Select a customer' : null,
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _principal,
                decoration: InputDecoration(
                    labelText: 'Principal Amount *',
                    prefixText: AppConstants.currencySymbol),
                keyboardType: TextInputType.number,
                validator: (v) => (double.tryParse(v ?? '') == null) ? 'Enter valid amount' : null,
              ),
              const SizedBox(height: 12),

              Row(children: [
                Expanded(
                  child: TextFormField(
                    controller: _rate,
                    decoration: const InputDecoration(labelText: 'Interest Rate *', suffixText: '% /mo'),
                    keyboardType: TextInputType.number,
                    validator: (v) => (double.tryParse(v ?? '') == null) ? 'Required' : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _duration,
                    decoration: const InputDecoration(labelText: 'Duration *', suffixText: 'months'),
                    keyboardType: TextInputType.number,
                    validator: (v) => (int.tryParse(v ?? '') == null) ? 'Required' : null,
                  ),
                ),
              ]),
              const SizedBox(height: 12),

              // Interest type
              Row(children: [
                const Text('Interest Type:', style: TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                const SizedBox(width: 12),
                ChoiceChip(
                  label: const Text('Flat'),
                  selected: _type == InterestType.flat,
                  onSelected: (_) => setState(() => _type = InterestType.flat),
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('Reducing'),
                  selected: _type == InterestType.reducing,
                  onSelected: (_) => setState(() => _type = InterestType.reducing),
                ),
              ]),
              const SizedBox(height: 12),

              TextFormField(
                controller: _purpose,
                decoration: const InputDecoration(labelText: 'Purpose (optional)'),
                maxLines: 2,
              ),
              const SizedBox(height: 16),

              // Summary box
              if (_principal.text.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.accentLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(children: [
                    InfoRow(label: 'Total Repayable', value: currency.format(_totalRepayable)),
                    InfoRow(label: 'Monthly Payment', value: currency.format(_monthlyPayment)),
                  ]),
                ),
                const SizedBox(height: 16),
              ],

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      final start = _startDate;
                      final dur = int.parse(_duration.text);
                      final loan = Loan(
                        customerId: _selectedCustomer!.id,
                        principal: double.parse(_principal.text),
                        interestRate: double.parse(_rate.text),
                        interestType: _type,
                        durationMonths: dur,
                        startDate: start,
                        dueDate: DateTime(start.year, start.month + dur, start.day),
                        purpose: _purpose.text.isEmpty ? null : _purpose.text,
                      );
                      Navigator.pop(context, loan);
                    }
                  },
                  child: const Text('Create Loan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
