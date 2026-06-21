// lib/screens/customers_screen.dart
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/customer.dart';
import '../services/database_service.dart';
import 'customer_detail_screen.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _db = DatabaseService();
  final _search = TextEditingController();
  List<Customer> _all = [];
  List<Customer> _filtered = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
    _search.addListener(_onSearch);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadCustomers() async {
    setState(() => _loading = true);
    final list = await _db.getCustomers();
    setState(() {
      _all = list;
      _filtered = list;
      _loading = false;
    });
  }

  void _onSearch() {
    final q = _search.text.trim().toLowerCase();
    setState(() {
      _filtered = q.isEmpty
          ? _all
          : _all.where((c) => c.name.toLowerCase().contains(q) || c.phone.contains(q)).toList();
    });
  }

  void _openAddCustomer() async {
    final result = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => const _CustomerForm(),
    );
    if (result != null) {
      await _db.insertCustomer(result);
      _loadCustomers();
    }
  }

  void _openCustomer(Customer c) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerDetailScreen(customer: c)));
    _loadCustomers();
  }

  void _deleteCustomer(Customer c) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete Customer'),
        content: Text('Remove ${c.name}? This will not delete their loans.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppTheme.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await _db.deleteCustomer(c.id);
      _loadCustomers();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Customers'),
        actions: [
          IconButton(icon: const Icon(Icons.add), onPressed: _openAddCustomer, tooltip: 'Add customer'),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _search,
              decoration: const InputDecoration(
                hintText: 'Search by name or phone…',
                prefixIcon: Icon(Icons.search, color: AppTheme.textSecondary),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                : _filtered.isEmpty
                    ? Center(
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.people_outline, size: 48, color: AppTheme.divider),
                          const SizedBox(height: 12),
                          Text(_all.isEmpty ? 'No customers yet' : 'No results found',
                              style: const TextStyle(color: AppTheme.textSecondary)),
                          if (_all.isEmpty) ...[
                            const SizedBox(height: 12),
                            ElevatedButton(onPressed: _openAddCustomer, child: const Text('Add Customer')),
                          ]
                        ]),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadCustomers,
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          itemCount: _filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 0),
                          itemBuilder: (_, i) => _CustomerTile(
                            customer: _filtered[i],
                            onTap: () => _openCustomer(_filtered[i]),
                            onDelete: () => _deleteCustomer(_filtered[i]),
                          ),
                        ),
                      ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddCustomer,
        backgroundColor: AppTheme.primary,
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text('Add Customer', style: TextStyle(color: Colors.white)),
      ),
    );
  }
}

class _CustomerTile extends StatelessWidget {
  final Customer customer;
  final VoidCallback onTap;
  final VoidCallback onDelete;
  const _CustomerTile({required this.customer, required this.onTap, required this.onDelete});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: CircleAvatar(
          backgroundColor: AppTheme.primary.withOpacity(0.1),
          child: Text(
            customer.name[0].toUpperCase(),
            style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w700),
          ),
        ),
        title: Text(customer.name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        subtitle: Text(customer.phone, style: const TextStyle(fontSize: 13)),
        trailing: PopupMenuButton<String>(
          onSelected: (v) { if (v == 'delete') onDelete(); },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'delete', child: Row(children: [
              Icon(Icons.delete_outline, color: AppTheme.danger, size: 18),
              SizedBox(width: 8),
              Text('Delete', style: TextStyle(color: AppTheme.danger)),
            ])),
          ],
          icon: const Icon(Icons.more_vert, color: AppTheme.textSecondary),
        ),
      ),
    );
  }
}

class _CustomerForm extends StatefulWidget {
  final Customer? customer;
  const _CustomerForm({this.customer});

  @override
  State<_CustomerForm> createState() => _CustomerFormState();
}

class _CustomerFormState extends State<_CustomerForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(text: widget.customer?.name ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.customer?.phone ?? '');
  late final TextEditingController _email = TextEditingController(text: widget.customer?.email ?? '');
  late final TextEditingController _address = TextEditingController(text: widget.customer?.address ?? '');

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 24 + bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(widget.customer == null ? 'New Customer' : 'Edit Customer',
                  style: Theme.of(context).textTheme.titleLarge),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 20),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Full Name *'),
              validator: (v) => v!.isEmpty ? 'Name required' : null,
              textCapitalization: TextCapitalization.words,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'Phone Number *', prefixText: '+'),
              keyboardType: TextInputType.phone,
              validator: (v) => v!.isEmpty ? 'Phone required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              decoration: const InputDecoration(labelText: 'Email (optional)'),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: const InputDecoration(labelText: 'Address (optional)'),
              maxLines: 2,
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    final c = Customer(
                      id: widget.customer?.id,
                      name: _name.text.trim(),
                      phone: _phone.text.trim(),
                      email: _email.text.trim().isEmpty ? null : _email.text.trim(),
                      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
                      createdAt: widget.customer?.createdAt,
                    );
                    Navigator.pop(context, c);
                  }
                },
                child: const Text('Save Customer'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
