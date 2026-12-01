import 'package:flutter/material.dart';
import '../../models/transaction_model.dart';
import '../../services/firestore_service.dart';
import 'add_transaction_screen.dart';
import 'transaction_detail_screen.dart';

// TransactionListScreen displays all Given & Taken loans in real time from Firestore
class TransactionListScreen extends StatefulWidget {
  @override
  State<TransactionListScreen> createState() => _TransactionListScreenState();
}

class _TransactionListScreenState extends State<TransactionListScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  // Filter state: 'ALL', 'given', 'taken', or 'settled'
  String selectedFilter = 'ALL';

  // Helper to compute Simple Interest accrued from startDate up to today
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
    return Scaffold(
      appBar: AppBar(
        title: Text("Loans & Transactions"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),

      // + Add Loan button that opens Day 7's AddTransactionScreen
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => AddTransactionScreen()),
          );
        },
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
        icon: Icon(Icons.add),
        label: Text("Add Loan"),
      ),

      body: Column(
        children: [
          // 1. Filter Chips Row
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                FilterChip(
                  label: Text("All"),
                  selected: selectedFilter == 'ALL',
                  onSelected: (_) => setState(() => selectedFilter = 'ALL'),
                ),
                SizedBox(width: 8),
                FilterChip(
                  label: Text("Given (Lent)"),
                  selected: selectedFilter == 'given',
                  onSelected: (_) => setState(() => selectedFilter = 'given'),
                ),
                SizedBox(width: 8),
                FilterChip(
                  label: Text("Taken (Borrowed)"),
                  selected: selectedFilter == 'taken',
                  onSelected: (_) => setState(() => selectedFilter = 'taken'),
                ),
                SizedBox(width: 8),
                FilterChip(
                  label: Text("Settled"),
                  selected: selectedFilter == 'settled',
                  onSelected: (_) => setState(() => selectedFilter = 'settled'),
                ),
              ],
            ),
          ),

          // 2. Live Firestore Stream of Loans
          Expanded(
            child: StreamBuilder<List<TransactionModel>>(
              stream: _firestoreService.getTransactionsStream(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text("Error: ${snapshot.error}"));
                }

                List<TransactionModel> allLoans = snapshot.data ?? [];

                // Apply filter
                List<TransactionModel> filteredLoans = allLoans.where((loan) {
                  if (selectedFilter == 'ALL') return true;
                  if (selectedFilter == 'settled') return loan.status == 'settled';
                  return loan.type == selectedFilter;
                }).toList();

                // Empty State
                if (filteredLoans.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.receipt_long_outlined,
                            size: 64, color: Colors.grey),
                        SizedBox(height: 12),
                        Text(
                          "No loans found",
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 4),
                        Text(
                          "Tap + Add Loan below to record a loan",
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ],
                    ),
                  );
                }

                // Loan Cards List
                return ListView.builder(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 80),
                  itemCount: filteredLoans.length,
                  itemBuilder: (context, index) {
                    TransactionModel loan = filteredLoans[index];
                    bool isGiven = loan.type == 'given';
                    double interestToday = computeInterestTillToday(loan);
                    double totalAmount = loan.amount + interestToday;
                    double progress = totalAmount > 0
                        ? (loan.paidAmount / totalAmount).clamp(0.0, 1.0)
                        : 0.0;

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                TransactionDetailScreen(loan: loan),
                          ),
                        );
                      },
                      child: Card(
                        margin: EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Top Row: Contact Name + Principal Amount
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor: isGiven
                                            ? Colors.green[100]
                                            : Colors.amber[100],
                                        child: Icon(
                                          isGiven
                                              ? Icons.arrow_upward
                                              : Icons.arrow_downward,
                                          color: isGiven
                                              ? Colors.green[800]
                                              : Colors.amber[900],
                                        ),
                                      ),
                                      SizedBox(width: 10),
                                      Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            loan.contactName,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          Text(
                                            "${isGiven ? 'Given' : 'Taken'} • ${loan.interestRate}% ${loan.rateType}",
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        "₹${loan.amount.toStringAsFixed(0)}",
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                          color: isGiven
                                              ? Colors.green[700]
                                              : Colors.amber[900],
                                        ),
                                      ),
                                      Container(
                                        padding: EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: loan.status == 'settled'
                                              ? Colors.green[50]
                                              : Colors.blue[50],
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                        child: Text(
                                          loan.status.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            color: loan.status == 'settled'
                                                ? Colors.green[800]
                                                : Colors.blue[800],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),

                              SizedBox(height: 10),

                              // Middle Info Row: Interest Till Today & Due Date
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    "Interest Till Today: ₹${interestToday.toStringAsFixed(2)}",
                                    style: TextStyle(fontSize: 12),
                                  ),
                                  Text(
                                    "Due: ${loan.dueDate.isEmpty ? 'None' : loan.dueDate}",
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ],
                              ),

                              SizedBox(height: 8),

                              // Progress Bar
                              LinearProgressIndicator(
                                value: progress,
                                backgroundColor: Colors.grey[200],
                                color: loan.status == 'settled'
                                    ? Colors.green
                                    : Colors.blue[700],
                              ),
                              SizedBox(height: 4),
                              Text(
                                "Paid: ₹${loan.paidAmount.toStringAsFixed(0)} / ₹${totalAmount.toStringAsFixed(0)}",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}