// lib/screens/reports_screen.dart
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../core/theme.dart';
import '../models/loan.dart';
import '../services/database_service.dart';
import '../widgets/common_widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  final _db = DatabaseService();
  final _currency = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _monthly = [];
  List<Loan> _loans = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final stats = await _db.getDashboardStats();
    final monthly = await _db.getMonthlyCollections();
    final loans = await _db.getLoans();
    setState(() {
      _stats = stats;
      _monthly = monthly;
      _loans = loans;
      _loading = false;
    });
  }

  int get _activeCount => _loans.where((l) => l.status == LoanStatus.active).length;
  int get _completedCount => _loans.where((l) => l.status == LoanStatus.completed).length;
  int get _overdueCount => _loans.where((l) => l.isOverdue).length;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports')),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
          : RefreshIndicator(
              onRefresh: _load,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // Key metrics
                  const SectionHeader(title: 'Key Metrics'),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.4,
                    children: [
                      DashboardCard(
                        title: 'Total Disbursed',
                        value: _currency.format(_stats['totalLoanValue'] ?? 0),
                        icon: Icons.account_balance_rounded,
                        iconColor: AppTheme.primary,
                      ),
                      DashboardCard(
                        title: 'Total Collected',
                        value: _currency.format(_stats['totalCollected'] ?? 0),
                        icon: Icons.payments_rounded,
                        iconColor: AppTheme.accent,
                      ),
                      DashboardCard(
                        title: 'Active Loans',
                        value: '$_activeCount',
                        icon: Icons.loop_rounded,
                        iconColor: Colors.indigo,
                      ),
                      DashboardCard(
                        title: 'Default Rate',
                        value: _loans.isEmpty
                            ? '0%'
                            : '${(_overdueCount / _loans.length * 100).toStringAsFixed(1)}%',
                        icon: Icons.warning_amber_rounded,
                        iconColor: AppTheme.danger,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Monthly collections chart
                  if (_monthly.isNotEmpty) ...[
                    const SectionHeader(title: 'Monthly Collections'),
                    const SizedBox(height: 12),
                    _MonthlyChart(data: _monthly),
                    const SizedBox(height: 24),
                  ],

                  // Loan status pie
                  if (_loans.isNotEmpty) ...[
                    const SectionHeader(title: 'Loan Status Breakdown'),
                    const SizedBox(height: 12),
                    _LoanStatusChart(
                      active: _activeCount,
                      completed: _completedCount,
                      overdue: _overdueCount,
                    ),
                    const SizedBox(height: 24),
                  ],

                  // Portfolio quality
                  const SectionHeader(title: 'Portfolio Quality'),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                        color: AppTheme.card,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppTheme.divider)),
                    child: Column(children: [
                      InfoRow(
                          label: 'Collection Rate',
                          value: _stats['totalLoanValue'] != null && _stats['totalLoanValue'] > 0
                              ? '${((_stats['totalCollected'] ?? 0) / _stats['totalLoanValue'] * 100).toStringAsFixed(1)}%'
                              : 'N/A'),
                      InfoRow(label: 'Active Loans', value: '$_activeCount'),
                      InfoRow(label: 'Completed Loans', value: '$_completedCount',
                          valueColor: AppTheme.accent),
                      InfoRow(label: 'Overdue Loans', value: '$_overdueCount',
                          valueColor: _overdueCount > 0 ? AppTheme.danger : null),
                      InfoRow(label: 'Total Customers', value: '${_stats['totalCustomers'] ?? 0}'),
                    ]),
                  ),
                ]),
              ),
            ),
    );
  }
}

class _MonthlyChart extends StatelessWidget {
  final List<Map<String, dynamic>> data;
  const _MonthlyChart({required this.data});

  @override
  Widget build(BuildContext context) {
    final bars = data.asMap().entries.map((e) {
      final total = (e.value['total'] as num?)?.toDouble() ?? 0;
      return BarChartGroupData(
        x: e.key,
        barRods: [
          BarChartRodData(
            toY: total,
            color: AppTheme.primary,
            width: 20,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
          ),
        ],
      );
    }).toList();

    final maxY = data
        .map((d) => (d['total'] as num?)?.toDouble() ?? 0)
        .fold(0.0, (a, b) => a > b ? a : b);

    return Container(
      height: 200,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.divider)),
      child: BarChart(
        BarChartData(
          maxY: maxY * 1.2,
          barGroups: bars,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            getDrawingHorizontalLine: (_) => const FlLine(color: AppTheme.divider, strokeWidth: 1),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                getTitlesWidget: (v, _) {
                  final idx = v.toInt();
                  if (idx >= 0 && idx < data.length) {
                    final month = data[idx]['month'] as String? ?? '';
                    return Text(month.length >= 7 ? month.substring(5) : month,
                        style: const TextStyle(fontSize: 10, color: AppTheme.textSecondary));
                  }
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoanStatusChart extends StatelessWidget {
  final int active, completed, overdue;
  const _LoanStatusChart({required this.active, required this.completed, required this.overdue});

  @override
  Widget build(BuildContext context) {
    final total = active + completed + overdue;
    if (total == 0) return const SizedBox();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.divider)),
      child: Row(
        children: [
          SizedBox(
            width: 140, height: 140,
            child: PieChart(PieChartData(
              sections: [
                if (active > 0) PieChartSectionData(value: active.toDouble(),
                    color: AppTheme.primary, title: '$active', radius: 50,
                    titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                if (completed > 0) PieChartSectionData(value: completed.toDouble(),
                    color: AppTheme.accent, title: '$completed', radius: 50,
                    titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                if (overdue > 0) PieChartSectionData(value: overdue.toDouble(),
                    color: AppTheme.danger, title: '$overdue', radius: 50,
                    titleStyle: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ],
              sectionsSpace: 3,
              centerSpaceRadius: 30,
            )),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _legend(AppTheme.primary, 'Active', active, total),
                const SizedBox(height: 10),
                _legend(AppTheme.accent, 'Completed', completed, total),
                const SizedBox(height: 10),
                _legend(AppTheme.danger, 'Overdue', overdue, total),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _legend(Color color, String label, int count, int total) {
    return Row(children: [
      Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
      const SizedBox(width: 8),
      Text(label, style: const TextStyle(fontSize: 13)),
      const Spacer(),
      Text('$count (${(count / total * 100).toStringAsFixed(0)}%)',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
    ]);
  }
}
