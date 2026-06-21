// lib/services/whatsapp_service.dart
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import '../models/customer.dart';
import '../models/loan.dart';
import '../models/payment.dart';
import '../core/theme.dart';

class WhatsAppService {
  static final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 2);
  static final _dateFormat = DateFormat('dd MMM yyyy');

  static Future<bool> sendPaymentReceipt({
    required Customer customer,
    required Payment payment,
    required Loan loan,
  }) async {
    final message = '''
✅ *Payment Receipt - ${AppConstants.appName}*

Hello *${customer.name}*,

We have received your payment. Here are the details:

📋 *Receipt #:* ${payment.id.substring(0, 8).toUpperCase()}
📅 *Date:* ${_dateFormat.format(payment.paidAt)}
💳 *Method:* ${payment.methodLabel}

💰 *Amount Paid:* ${_currency.format(payment.amount)}
📊 *Total Repayable:* ${_currency.format(loan.totalRepayable)}
✅ *Total Paid:* ${_currency.format(loan.amountPaid)}
⏳ *Balance:* ${_currency.format(loan.balance)}

${loan.balance <= 0 ? '🎉 *Congratulations! Your loan is fully paid!*' : '📅 *Due Date:* ${_dateFormat.format(loan.dueDate)}'}

Thank you for your payment!
_${AppConstants.appName}_
''';

    return _sendWhatsApp(customer.phone, message);
  }

  static Future<bool> sendPaymentReminder({
    required Customer customer,
    required Loan loan,
  }) async {
    final daysLeft = loan.remainingDays;
    final message = '''
⚠️ *Payment Reminder - ${AppConstants.appName}*

Hello *${customer.name}*,

${daysLeft > 0 ? 'Your loan payment is due in *$daysLeft days*.' : '🔴 Your loan payment is *OVERDUE* by ${daysLeft.abs()} days.'}

💰 *Monthly Payment:* ${_currency.format(loan.monthlyPayment)}
⏳ *Outstanding Balance:* ${_currency.format(loan.balance)}
📅 *Due Date:* ${_dateFormat.format(loan.dueDate)}

Please make your payment as soon as possible to avoid penalties.

_${AppConstants.appName}_
''';

    return _sendWhatsApp(customer.phone, message);
  }

  static Future<bool> sendLoanStatement({
    required Customer customer,
    required Loan loan,
  }) async {
    final message = '''
📄 *Loan Statement - ${AppConstants.appName}*

Hello *${customer.name}*,

Here is your loan summary:

🆔 *Loan ID:* ${loan.id.substring(0, 8).toUpperCase()}
💵 *Principal:* ${_currency.format(loan.principal)}
📈 *Interest Rate:* ${loan.interestRate}% /month
🗓 *Duration:* ${loan.durationMonths} months
📅 *Start Date:* ${_dateFormat.format(loan.startDate)}
📅 *Due Date:* ${_dateFormat.format(loan.dueDate)}

💰 *Total Repayable:* ${_currency.format(loan.totalRepayable)}
✅ *Amount Paid:* ${_currency.format(loan.amountPaid)}
⏳ *Balance:* ${_currency.format(loan.balance)}

_${AppConstants.appName}_
''';

    return _sendWhatsApp(customer.phone, message);
  }

  static Future<bool> _sendWhatsApp(String phone, String message) async {
    // Normalize phone number
    String normalized = phone.replaceAll(RegExp(r'[^\d+]'), '');
    if (normalized.startsWith('0')) {
      normalized = '+234${normalized.substring(1)}'; // Nigeria default
    }

    final encoded = Uri.encodeComponent(message);
    final url = 'https://wa.me/$normalized?text=$encoded';

    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
        return true;
      }
      return false;
    } catch (_) {
      return false;
    }
  }
}
