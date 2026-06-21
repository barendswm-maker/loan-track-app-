// lib/services/interest_service.dart
import '../models/loan.dart';

class InterestService {
  /// Monthly EMI for reducing balance
  static double calculateEMI(double principal, double monthlyRate, int months) {
    if (monthlyRate == 0) return principal / months;
    final r = monthlyRate / 100;
    return (principal * r * pow(1 + r, months)) / (pow(1 + r, months) - 1);
  }

  /// Total repayable for flat rate
  static double flatTotal(double principal, double monthlyRate, int months) {
    return principal + (principal * (monthlyRate / 100) * months);
  }

  /// Generate repayment schedule
  static List<RepaymentEntry> generateSchedule(Loan loan) {
    final entries = <RepaymentEntry>[];
    final r = loan.interestRate / 100;

    if (loan.interestType == InterestType.flat) {
      final monthly = loan.totalRepayable / loan.durationMonths;
      final interest = loan.totalInterest / loan.durationMonths;
      final principal = loan.principal / loan.durationMonths;
      double balance = loan.totalRepayable;

      for (int i = 1; i <= loan.durationMonths; i++) {
        balance -= monthly;
        entries.add(RepaymentEntry(
          month: i,
          dueDate: DateTime(
            loan.startDate.year,
            loan.startDate.month + i,
            loan.startDate.day,
          ),
          principal: principal,
          interest: interest,
          total: monthly,
          balance: balance < 0 ? 0 : balance,
        ));
      }
    } else {
      // Reducing balance
      final emi = calculateEMI(loan.principal, loan.interestRate, loan.durationMonths);
      double balance = loan.principal;

      for (int i = 1; i <= loan.durationMonths; i++) {
        final interest = balance * r;
        final principalPart = emi - interest;
        balance -= principalPart;

        entries.add(RepaymentEntry(
          month: i,
          dueDate: DateTime(
            loan.startDate.year,
            loan.startDate.month + i,
            loan.startDate.day,
          ),
          principal: principalPart,
          interest: interest,
          total: emi,
          balance: balance < 0 ? 0 : balance,
        ));
      }
    }
    return entries;
  }

  static double pow(double base, int exp) {
    double result = 1;
    for (int i = 0; i < exp; i++) {
      result *= base;
    }
    return result;
  }
}

class RepaymentEntry {
  final int month;
  final DateTime dueDate;
  final double principal;
  final double interest;
  final double total;
  final double balance;

  const RepaymentEntry({
    required this.month,
    required this.dueDate,
    required this.principal,
    required this.interest,
    required this.total,
    required this.balance,
  });
}
