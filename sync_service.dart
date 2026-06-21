// lib/services/sync_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/customer.dart';
import '../models/loan.dart';
import '../models/payment.dart';
import 'database_service.dart';

class SyncService {
  final DatabaseService _db = DatabaseService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Future<bool> get isOnline async {
    final result = await Connectivity().checkConnectivity();
    return result != ConnectivityResult.none;
  }

  Future<void> syncAll() async {
    if (!await isOnline) return;
    await _syncCustomers();
    await _syncLoans();
    await _syncPayments();
  }

  Future<void> _syncCustomers() async {
    final unsynced = await _db.getUnsyncedCustomers();
    for (final c in unsynced) {
      try {
        await _firestore.collection('customers').doc(c.id).set(c.toFirestore());
        await _db.markSynced('customers', c.id);
      } catch (_) {}
    }
    // Pull from Firestore
    try {
      final snap = await _firestore.collection('customers').get();
      for (final doc in snap.docs) {
        final c = Customer.fromFirestore(doc.data());
        await _db.insertCustomer(c);
      }
    } catch (_) {}
  }

  Future<void> _syncLoans() async {
    final unsynced = await _db.getUnsyncedLoans();
    for (final l in unsynced) {
      try {
        await _firestore.collection('loans').doc(l.id).set(l.toFirestore());
        await _db.markSynced('loans', l.id);
      } catch (_) {}
    }
    try {
      final snap = await _firestore.collection('loans').get();
      for (final doc in snap.docs) {
        final l = Loan.fromFirestore(doc.data());
        await _db.insertLoan(l);
      }
    } catch (_) {}
  }

  Future<void> _syncPayments() async {
    final unsynced = await _db.getUnsyncedPayments();
    for (final p in unsynced) {
      try {
        await _firestore.collection('payments').doc(p.id).set(p.toFirestore());
        await _db.markSynced('payments', p.id);
      } catch (_) {}
    }
    try {
      final snap = await _firestore.collection('payments').get();
      for (final doc in snap.docs) {
        final p = Payment.fromFirestore(doc.data());
        await _db.insertPayment(p);
      }
    } catch (_) {}
  }

  Stream<bool> get connectivityStream => Connectivity()
      .onConnectivityChanged
      .map((r) => r != ConnectivityResult.none);
}
