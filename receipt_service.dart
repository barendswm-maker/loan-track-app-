// lib/services/receipt_service.dart
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/customer.dart';
import '../models/loan.dart';
import '../models/payment.dart';
import '../core/theme.dart';

class ReceiptService {
  static final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 2);
  static final _dateFormat = DateFormat('dd MMM yyyy, hh:mm a');

  static Future<File> generateReceipt({
    required Payment payment,
    required Customer customer,
    required Loan loan,
  }) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            // Header
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      AppConstants.appName,
                      style: pw.TextStyle(
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        color: const PdfColor.fromInt(0xFF1A3C5E),
                      ),
                    ),
                    pw.Text(
                      'Payment Receipt',
                      style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey600),
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFE8FBF5),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Text(
                    'PAID',
                    style: pw.TextStyle(
                      fontSize: 14,
                      fontWeight: pw.FontWeight.bold,
                      color: const PdfColor.fromInt(0xFF2ECC9A),
                    ),
                  ),
                ),
              ],
            ),
            pw.SizedBox(height: 4),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 12),

            // Receipt info
            _buildRow('Receipt No.', '#${payment.id.substring(0, 8).toUpperCase()}'),
            _buildRow('Date', _dateFormat.format(payment.paidAt)),
            _buildRow('Payment Method', payment.methodLabel),
            pw.SizedBox(height: 12),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 12),

            // Customer
            pw.Text('Customer', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: PdfColors.grey700)),
            pw.SizedBox(height: 4),
            _buildRow('Name', customer.name),
            _buildRow('Phone', customer.phone),
            pw.SizedBox(height: 12),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 12),

            // Loan
            pw.Text('Loan Details', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11, color: PdfColors.grey700)),
            pw.SizedBox(height: 4),
            _buildRow('Loan ID', '#${loan.id.substring(0, 8).toUpperCase()}'),
            _buildRow('Principal', _currency.format(loan.principal)),
            _buildRow('Total Repayable', _currency.format(loan.totalRepayable)),
            _buildRow('Amount Paid (Total)', _currency.format(loan.amountPaid)),
            _buildRow('Balance', _currency.format(loan.balance)),
            pw.SizedBox(height: 16),

            // Amount
            pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.all(16),
              decoration: pw.BoxDecoration(
                color: const PdfColor.fromInt(0xFF1A3C5E),
                borderRadius: pw.BorderRadius.circular(10),
              ),
              child: pw.Column(
                children: [
                  pw.Text(
                    'Amount Paid',
                    style: const pw.TextStyle(color: PdfColors.white70, fontSize: 12),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _currency.format(payment.amount),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 28,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            if (payment.note != null && payment.note!.isNotEmpty) ...[
              pw.SizedBox(height: 12),
              _buildRow('Note', payment.note!),
            ],

            pw.SizedBox(height: 20),
            pw.Center(
              child: pw.Text(
                'Thank you for your payment!',
                style: const pw.TextStyle(color: PdfColors.grey600, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/receipt_${payment.id}.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  static pw.Widget _buildRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(color: PdfColors.grey700, fontSize: 11)),
          pw.Text(value, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
        ],
      ),
    );
  }

  static Future<void> printReceipt(File file) async {
    await Printing.layoutPdf(
      onLayout: (_) async => file.readAsBytes(),
    );
  }

  static Future<void> shareReceipt(File file) async {
    await Printing.sharePdf(bytes: await file.readAsBytes(), filename: file.path.split('/').last);
  }
}
