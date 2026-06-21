// lib/screens/payments_screen.dart
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/payment.dart';
import '../models/loan.dart';
import '../models/customer.dart';
import '../services/database_service.dart';
import '../services/receipt_service.dart';
import '../services/whatsapp_service.dart';
import '../widgets/common_widgets.dart';

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final _db = DatabaseService();
  final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
  List<Payment> _payments = [];
  List<Loan> _loans = [];
  List<Customer> _customers = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final p = await _db.getPayments();
    final l = await _db.getLoans();
    final c = await _db.getCustomers();
    setState(() {
      _payments = p;
      _loans = l;
      _customers = c;
      _loading = false;
    });
  }

  Customer? _customer(String id) =>
      _customers.cast<Customer?>().firstWhere((c) => c?.id == id, orElse: () => null);
  Loan? _loan(String id) =>
      _loans.cast<Loan?>().firstWhere((l) => l?.id == id, orElse: () => null);

  void _openAddPayment() async {
    final activeLoans = _loans.where((l) => l.status == LoanStatus.active).toList();
    final result = await showModalBottomSheet<Payment>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => _PaymentForm(loans: activeLoans, customers: _customers),
    );
    if (result != null) {
      await _db.insertPayment(result);
      _load();
      if (mounted) _offerReceipt(result);
    }
  }

  void _offerReceipt(Payment p) {
    final loan = _loan(p.loanId);
    final customer = _customer(p.customerId);
    if (loan == null || customer == null) return;

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Payment Recorded'),
        content: Text(
          'Payment of ${_currency.format(p.amount)} recorded for ${customer.name}.\n\nSend receipt?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Skip'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              await WhatsAppService.sendPaymentReceipt(
                  customer: customer, payment: p, loan: loan);
            },
            icon: const Icon(Icons.send_rounded, size: 16),
            label: const Text('WhatsApp'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              Navigator.pop(context);
              final file = await ReceiptService.generateReceipt(
                  payment: p, customer: customer, loan: loan);
              ReceiptService.shareReceipt(file);
            },
            icon: const Icon(Icons.picture_as_pdf_rounded, size: 16),
            label: const Text('PDF'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final totalThisMonth = _payments
        .where((p) => p.paidAt.isAfter(DateTime.now().subtract(const Duration(days: 30))))
        .fold(0.0, (s, p) => s + p.amount);

    return Scaffold(
      appBar: AppBar(title: const Text('Payments')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : Column(
              children: [
                // Monthly summary
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppTheme.primary,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.trending_up_rounded, color: AppTheme.accent, size: 28),
                      const SizedBox(width: 12),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(_currency.format(totalThisMonth),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
                        const Text('Collected this month',
                            style: TextStyle(color: Colors.white60, fontSize: 13)),
                      ]),
                      const Spacer(),
                      Text('${_payments.length} payments',
                          style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ),
                Expanded(
                  child: _payments.isEmpty
                      ? const Center(
                          child: Text('No payments yet', style: TextStyle(color: AppTheme.textSecondary)))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.builder(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            itemCount: _payments.length,
                            itemBuilder: (_, i) {
                              final p = _payments[i];
                              final customer = _customer(p.customerId);
                              final loan = _loan(p.loanId);
                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                  leading: Container(
                                    width: 44, height: 44,
                                    decoration: BoxDecoration(
                                      color: AppTheme.accentLight, borderRadius: BorderRadius.circular(12)),
                                    child: const Icon(Icons.arrow_downward_rounded,
                                        color: AppTheme.accent, size: 22),
                                  ),
                                  title: Text(customer?.name ?? 'Unknown',
                                      style: const TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text(
                                    '${p.methodLabel} · ${DateFormat('dd MMM yyyy').format(p.paidAt)}',
                                    style: const TextStyle(fontSize: 12)),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(_currency.format(p.amount),
                                          style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                              color: AppTheme.accent)),
                                      if (loan != null)
                                        Text('Bal: ${_currency.format(loan.balance)}',
                                            style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
                                    ],
                                  ),
                                  onLongPress: () async {
                                    if (loan != null && customer != null) {
                                      await WhatsAppService.sendPaymentReceipt(
                                          customer: customer, payment: p, loan: loan);
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddPayment,
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('Record Payment', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _PaymentForm extends StatefulWidget {
  final List<Loan> loans;
  final List<Customer> customers;
  const _PaymentForm({required this.loans, required this.customers});

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _formKey = GlobalKey<FormState>();
  Loan? _selectedLoan;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;

  Customer? _customerFor(String id) =>
      widget.customers.cast<Customer?>().firstWhere((c) => c?.id == id, orElse: () => null);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    final currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Record Payment', style: Theme.of(context).textTheme.titleLarge),
                IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 20),

              DropdownButtonFormField<Loan>(
                decoration: const InputDecoration(labelText: 'Select Loan *'),
                value: _selectedLoan,
                items: widget.loans.map((l) {
                  final c = _customerFor(l.customerId);
                  return DropdownMenuItem(
                    value: l,
                    child: Text('${c?.name ?? 'Unknown'} — ${currency.format(l.balance)} bal.'),
                  );
                }).toList(),
                onChanged: (v) {
                  setState(() {
                    _selectedLoan = v;
                    if (v != null) _amount.text = v.monthlyPayment.toStringAsFixed(0);
                  });
                },
                validator: (v) => v == null ? 'Select a loan' : null,
              ),
              const SizedBox(height: 12),

              if (_selectedLoan != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppTheme.accentLight, borderRadius: BorderRadius.circular(10)),
                  child: Column(children: [
                    InfoRow(label: 'Balance', value: currency.format(_selectedLoan!.balance),
                        valueColor: AppTheme.danger),
                    InfoRow(label: 'Monthly Payment', value: currency.format(_selectedLoan!.monthlyPayment)),
                  ]),
                ),
                const SizedBox(height: 12),
              ],

              TextFormField(
                controller: _amount,
                decoration: InputDecoration(
                    labelText: 'Amount *', prefixText: AppConstants.currencySymbol),
                keyboardType: TextInputType.number,
                validator: (v) => (double.tryParse(v ?? '') == null) ? 'Enter valid amount' : null,
              ),
              const SizedBox(height: 12),

              DropdownButtonFormField<PaymentMethod>(
                decoration: const InputDecoration(labelText: 'Payment Method'),
                value: _method,
                items: PaymentMethod.values.map((m) {
                  final labels = {'cash': 'Cash', 'bankTransfer': 'Bank Transfer',
                      'mobileMoney': 'Mobile Money', 'cheque': 'Cheque'};
                  return DropdownMenuItem(value: m, child: Text(labels[m.name] ?? m.name));
                }).toList(),
                onChanged: (v) => setState(() => _method = v!),
              ),
              const SizedBox(height: 12),

              TextFormField(
                controller: _note,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
                maxLines: 2,
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      final p = Payment(
                        loanId: _selectedLoan!.id,
                        customerId: _selectedLoan!.customerId,
                        amount: double.parse(_amount.text),
                        method: _method,
                        note: _note.text.isEmpty ? null : _note.text,
                      );
                      Navigator.pop(context, p);
                    }
                  },
                  child: const Text('Record Payment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
