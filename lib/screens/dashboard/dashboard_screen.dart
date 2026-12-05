import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';

import '../../models/contact_model.dart';
import '../../models/transaction_model.dart';
import '../../services/firestore_service.dart';

// DashboardScreen displays live financial KPIs, Month/Year/Contact filters,
// Given vs. Taken Donut Chart, and Monthly Interest Flow Bar Chart
class DashboardScreen extends StatefulWidget {
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  // Filter states
  String selectedMonth = 'ALL';
  String selectedYear = DateTime.now().year.toString();
  String selectedContactId = 'ALL';

  final List<Map<String, String>> months = [
    {'value': 'ALL', 'label': 'All Months'},
    {'value': '01', 'label': 'January'},
    {'value': '02', 'label': 'February'},
    {'value': '03', 'label': 'March'},
    {'value': '04', 'label': 'April'},
    {'value': '05', 'label': 'May'},
    {'value': '06', 'label': 'June'},
    {'value': '07', 'label': 'July'},
    {'value': '08', 'label': 'August'},
    {'value': '09', 'label': 'September'},
    {'value': '10', 'label': 'October'},
    {'value': '11', 'label': 'November'},
    {'value': '12', 'label': 'December'},
  ];

  // Computes Simple Interest accrued from loan.startDate up to today
  double computeInterestTillToday(TransactionModel loan) {
    DateTime? start = DateTime.tryParse(loan.startDate);
    if (start == null || loan.amount <= 0 || loan.interestRate <= 0) {
      return 0.0;
    }
    int days = DateTime.now().difference(start).inDays;
    if (days <= 0) return 0.0;

    if (loan.rateType == 'monthly') {
      return (loan.amount * loan.interestRate * (days / 30.0)) / 100.0;
    } else {
      return (loan.amount * loan.interestRate * (days / 365.0)) / 100.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    int currentYear = DateTime.now().year;
    List<String> years = [
      'ALL',
      (currentYear - 1).toString(),
      currentYear.toString(),
      (currentYear + 1).toString(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text("Dashboard"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
        actions: [
          if (selectedMonth != 'ALL' ||
              selectedYear != 'ALL' ||
              selectedContactId != 'ALL')
            TextButton(
              onPressed: () {
                setState(() {
                  selectedMonth = 'ALL';
                  selectedYear = 'ALL';
                  selectedContactId = 'ALL';
                });
              },
              child: Text(
                "Reset",
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
      body: StreamBuilder<List<TransactionModel>>(
        stream: _firestoreService.getTransactionsStream(),
        builder: (context, txSnapshot) {
          if (txSnapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }

          if (txSnapshot.hasError) {
            return Center(child: Text("Error: ${txSnapshot.error}"));
          }

          List<TransactionModel> allLoans = txSnapshot.data ?? [];

          // Apply Month, Year, and Contact filters
          List<TransactionModel> filteredLoans = allLoans.where((loan) {
            List<String> parts = loan.startDate.split('-');
            String loanYear = parts.isNotEmpty ? parts[0] : '';
            String loanMonth = parts.length > 1 ? parts[1] : '';

            bool matchesYear =
                selectedYear == 'ALL' || loanYear == selectedYear;
            bool matchesMonth =
                selectedMonth == 'ALL' || loanMonth == selectedMonth;
            bool matchesContact =
                selectedContactId == 'ALL' ||
                loan.contactId == selectedContactId;

            return matchesYear && matchesMonth && matchesContact;
          }).toList();

          // Aggregate KPIs + Chart Values
          double totalInterestEarned = 0.0;
          double totalInterestPaid = 0.0;
          double outstandingReceivables = 0.0;
          double outstandingPayables = 0.0;
          double totalGivenPrincipal = 0.0;
          double totalTakenPrincipal = 0.0;

          int activeGivenCount = 0;
          int activeTakenCount = 0;

          // Monthly buckets for BarChart (last 6 months)
          DateTime now = DateTime.now();
          List<DateTime> recentMonths = List.generate(6, (i) {
            return DateTime(now.year, now.month - (5 - i), 1);
          });
          Map<String, double> monthlyEarned = {};
          Map<String, double> monthlyPaid = {};
          for (var m in recentMonths) {
            String key = "${m.year}-${m.month.toString().padLeft(2, '0')}";
            monthlyEarned[key] = 0.0;
            monthlyPaid[key] = 0.0;
          }

          for (var loan in filteredLoans) {
            double interest = computeInterestTillToday(loan);
            double totalAmount = loan.amount + interest;
            double remaining = (totalAmount - loan.paidAmount).clamp(
              0.0,
              double.infinity,
            );

            String ymKey = loan.startDate.length >= 7
                ? loan.startDate.substring(0, 7)
                : '';

            if (loan.type == 'given') {
              totalInterestEarned += interest;
              totalGivenPrincipal += loan.amount;
              if (monthlyEarned.containsKey(ymKey)) {
                monthlyEarned[ymKey] = monthlyEarned[ymKey]! + interest;
              }
              if (loan.status != 'settled') {
                outstandingReceivables += remaining;
                activeGivenCount++;
              }
            } else {
              totalInterestPaid += interest;
              totalTakenPrincipal += loan.amount;
              if (monthlyPaid.containsKey(ymKey)) {
                monthlyPaid[ymKey] = monthlyPaid[ymKey]! + interest;
              }
              if (loan.status != 'settled') {
                outstandingPayables += remaining;
                activeTakenCount++;
              }
            }
          }

          double netInterestPosition = totalInterestEarned - totalInterestPaid;
          double totalPrincipal = totalGivenPrincipal + totalTakenPrincipal;

          return SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Filters Section (Month, Year & Contact)
                Text(
                  "Filter Analytics",
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedMonth,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: "Month",
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: months.map((m) {
                          return DropdownMenuItem<String>(
                            value: m['value'],
                            child: Text(
                              m['label']!,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() => selectedMonth = val!);
                        },
                      ),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: selectedYear,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: "Year",
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: years.map((y) {
                          return DropdownMenuItem<String>(
                            value: y,
                            child: Text(
                              y == 'ALL' ? 'All Years' : y,
                              style: TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          setState(() => selectedYear = val!);
                        },
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 10),

                // Contact Filter Dropdown (Live from Firestore)
                StreamBuilder<List<ContactModel>>(
                  stream: _firestoreService.getContactsStream(),
                  builder: (context, contactSnap) {
                    List<ContactModel> contacts = contactSnap.data ?? [];
                    bool exists =
                        selectedContactId == 'ALL' ||
                        contacts.any((c) => c.id == selectedContactId);
                    String safeValue = exists ? selectedContactId : 'ALL';

                    return DropdownButtonFormField<String>(
                      initialValue: safeValue,
                      decoration: InputDecoration(
                        labelText: "Filter by Borrower / Lender",
                        prefixIcon: Icon(Icons.person_outline, size: 20),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      items: [
                        DropdownMenuItem<String>(
                          value: 'ALL',
                          child: Text("All Contacts"),
                        ),
                        ...contacts.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.id,
                            child: Text("${c.name} (${c.type.toUpperCase()})"),
                          );
                        }),
                      ],
                      onChanged: (val) {
                        setState(() => selectedContactId = val!);
                      },
                    );
                  },
                ),

                SizedBox(height: 18),

                // 2. Net Interest Position Banner Card
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.blue[800]!, Colors.blue[600]!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Net Interest Position (Earned − Paid)",
                        style: TextStyle(color: Colors.blue[100], fontSize: 12),
                      ),
                      SizedBox(height: 6),
                      Text(
                        "${netInterestPosition >= 0 ? '+' : ''}₹${netInterestPosition.toStringAsFixed(2)}",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        "Showing ${filteredLoans.length} loan(s) • $activeGivenCount active lent, $activeTakenCount active borrowed",
                        style: TextStyle(color: Colors.blue[100], fontSize: 12),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 16),

                // 3. 2x2 Financial Summary Cards Grid
                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        title: "Interest Earned",
                        amount: "₹${totalInterestEarned.toStringAsFixed(2)}",
                        subtitle: "From Given Loans",
                        icon: Icons.trending_up,
                        color: Colors.green[700]!,
                        bgColor: Colors.green[50]!,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _summaryCard(
                        title: "Interest Paid",
                        amount: "₹${totalInterestPaid.toStringAsFixed(2)}",
                        subtitle: "On Taken Loans",
                        icon: Icons.trending_down,
                        color: Colors.red[700]!,
                        bgColor: Colors.red[50]!,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12),

                Row(
                  children: [
                    Expanded(
                      child: _summaryCard(
                        title: "Receivables",
                        amount: "₹${outstandingReceivables.toStringAsFixed(0)}",
                        subtitle: "To Collect ($activeGivenCount)",
                        icon: Icons.account_balance_wallet_outlined,
                        color: Colors.blue[700]!,
                        bgColor: Colors.blue[50]!,
                      ),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _summaryCard(
                        title: "Payables",
                        amount: "₹${outstandingPayables.toStringAsFixed(0)}",
                        subtitle: "To Repay ($activeTakenCount)",
                        icon: Icons.payments_outlined,
                        color: Colors.amber[900]!,
                        bgColor: Colors.amber[50]!,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 18),

                // 4. CHART 1: Given vs. Taken Principal Donut Chart (fl_chart)
                Card(
                  elevation: 1.5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Given vs. Taken Principal",
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          "Portfolio lending vs. borrowing distribution",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        SizedBox(height: 16),
                        totalPrincipal == 0
                            ? Center(
                                child: Padding(
                                  padding: EdgeInsets.symmetric(vertical: 24),
                                  child: Text(
                                    "Add a loan to view portfolio ratio",
                                    style: TextStyle(color: Colors.grey[600]),
                                  ),
                                ),
                              )
                            : Row(
                                children: [
                                  SizedBox(
                                    height: 150,
                                    width: 150,
                                    child: PieChart(
                                      PieChartData(
                                        centerSpaceRadius: 36,
                                        sectionsSpace: 3,
                                        sections: [
                                          PieChartSectionData(
                                            value: totalGivenPrincipal,
                                            color: Colors.green[600],
                                            radius: 38,
                                            title:
                                                "${((totalGivenPrincipal / totalPrincipal) * 100).toStringAsFixed(0)}%",
                                            titleStyle: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                          PieChartSectionData(
                                            value: totalTakenPrincipal,
                                            color: Colors.amber[700],
                                            radius: 38,
                                            title:
                                                "${((totalTakenPrincipal / totalPrincipal) * 100).toStringAsFixed(0)}%",
                                            titleStyle: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        _legendTile(
                                          color: Colors.green[600]!,
                                          label: "Given (Lent)",
                                          amount:
                                              "₹${totalGivenPrincipal.toStringAsFixed(0)}",
                                        ),
                                        SizedBox(height: 12),
                                        _legendTile(
                                          color: Colors.amber[700]!,
                                          label: "Taken (Borrowed)",
                                          amount:
                                              "₹${totalTakenPrincipal.toStringAsFixed(0)}",
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ],
                    ),
                  ),
                ),

                SizedBox(height: 16),

                // 5. CHART 2: Monthly Interest Flow Bar Chart (fl_chart)
                Card(
                  elevation: 1.5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Monthly Interest Flow",
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Row(
                              children: [
                                _miniDot(Colors.green[600]!, "Earned"),
                                SizedBox(width: 8),
                                _miniDot(Colors.red[500]!, "Paid"),
                              ],
                            ),
                          ],
                        ),
                        Text(
                          "Last 6 months interest comparison",
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                        SizedBox(height: 18),
                        SizedBox(
                          height: 180,
                          child: BarChart(
                            BarChartData(
                              borderData: FlBorderData(show: false),
                              gridData: FlGridData(
                                show: true,
                                drawVerticalLine: false,
                              ),
                              titlesData: FlTitlesData(
                                topTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                rightTitles: AxisTitles(
                                  sideTitles: SideTitles(showTitles: false),
                                ),
                                leftTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    reservedSize: 40,
                                    getTitlesWidget: (val, meta) => Text(
                                      "₹${val.toInt()}",
                                      style: TextStyle(fontSize: 10),
                                    ),
                                  ),
                                ),
                                bottomTitles: AxisTitles(
                                  sideTitles: SideTitles(
                                    showTitles: true,
                                    getTitlesWidget: (val, meta) {
                                      int idx = val.toInt();
                                      if (idx < 0 ||
                                          idx >= recentMonths.length) {
                                        return SizedBox();
                                      }
                                      const shortNames = [
                                        'Jan',
                                        'Feb',
                                        'Mar',
                                        'Apr',
                                        'May',
                                        'Jun',
                                        'Jul',
                                        'Aug',
                                        'Sep',
                                        'Oct',
                                        'Nov',
                                        'Dec',
                                      ];
                                      DateTime dt = recentMonths[idx];
                                      return Padding(
                                        padding: EdgeInsets.only(top: 6),
                                        child: Text(
                                          shortNames[dt.month - 1],
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                              barGroups: List.generate(recentMonths.length, (
                                i,
                              ) {
                                DateTime dt = recentMonths[i];
                                String key =
                                    "${dt.year}-${dt.month.toString().padLeft(2, '0')}";
                                double earned = monthlyEarned[key] ?? 0.0;
                                double paid = monthlyPaid[key] ?? 0.0;

                                return BarChartGroupData(
                                  x: i,
                                  barsSpace: 4,
                                  barRods: [
                                    BarChartRodData(
                                      toY: earned,
                                      color: Colors.green[600],
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    BarChartRodData(
                                      toY: paid,
                                      color: Colors.red[500],
                                      width: 10,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _legendTile({
    required Color color,
    required String label,
    required String amount,
  }) {
    return Row(
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(fontSize: 12, color: Colors.grey[700]),
            ),
            Text(
              amount,
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }

  Widget _miniDot(Color color, String text) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: 4),
        Text(text, style: TextStyle(fontSize: 11, color: Colors.grey[700])),
      ],
    );
  }

  Widget _summaryCard({
    required String title,
    required String amount,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color bgColor,
  }) {
    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: Padding(
        padding: EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            SizedBox(height: 12),
            Text(
              amount,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            SizedBox(height: 4),
            Text(
              title,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            Text(
              subtitle,
              style: TextStyle(fontSize: 11, color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
