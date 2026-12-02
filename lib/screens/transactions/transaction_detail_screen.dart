import 'package:flutter/material.dart';
import '../../models/transaction_model.dart';
import '../../models/payment_model.dart';
import '../../services/firestore_service.dart';
import '../payments/payment_screen.dart';

// TransactionDetailScreen shows the complete interest breakdown, remaining balance,
// payment history, and delete option for a single loan
class TransactionDetailScreen extends StatefulWidget {
  final TransactionModel loan;

  TransactionDetailScreen({required this.loan});

  @override
  State<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState extends State<TransactionDetailScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  // Computes Simple Interest between startDate and endDate
  double computeSimpleInterest(
      double principal, double rate, String period, String startStr, DateTime end) {
    DateTime? start = DateTime.tryParse(startStr);
    if (start == null || principal <= 0 || rate <= 0) return 0.0;

    int days = end.difference(start).inDays;
    if (days <= 0) return 0.0;

    if (period == 'monthly') {
      return (principal * rate * (days / 30.0)) / 100.0;
    } else {
      return (principal * rate * (days / 365.0)) / 100.0;
    }
  }

  // Confirms and deletes the loan from Cloud Firestore
  void confirmDeleteLoan() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Delete Loan"),
        content: Text(
            "Are you sure you want to delete this loan with ${widget.loan.contactName}?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context); // Close dialog
              await _firestoreService.deleteTransaction(widget.loan.id);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text("Loan deleted")),
              );
              Navigator.pop(context); // Return to Loans List
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text("Delete", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    TransactionModel loan = widget.loan;
    bool isGiven = loan.type == 'given';

    double interestToday = computeSimpleInterest(
      loan.amount,
      loan.interestRate,
      loan.rateType,
      loan.startDate,
      DateTime.now(),
    );

    DateTime? dueDt =
        loan.dueDate.isNotEmpty ? DateTime.tryParse(loan.dueDate) : null;
    double interestTillDue = dueDt != null
        ? computeSimpleInterest(
            loan.amount, loan.interestRate, loan.rateType, loan.startDate, dueDt)
        : interestToday;

    double totalPayable = loan.amount + interestTillDue;
    double remainingBalance =
        (totalPayable - loan.paidAmount).clamp(0.0, double.infinity);
    double progress = totalPayable > 0
        ? (loan.paidAmount / totalPayable).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      appBar: AppBar(
        title: Text("Loan Details"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(Icons.delete_outline),
            tooltip: "Delete Loan",
            onPressed: confirmDeleteLoan,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Main Summary Card
            Card(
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
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isGiven
                                    ? Colors.green[50]
                                    : Colors.amber[50],
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                isGiven
                                    ? "GIVEN (RECEIVABLE)"
                                    : "TAKEN (PAYABLE)",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: isGiven
                                      ? Colors.green[800]
                                      : Colors.amber[900],
                                ),
                              ),
                            ),
                            SizedBox(height: 8),
                            Text(
                              loan.contactName,
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (loan.notes.isNotEmpty)
                              Text(
                                loan.notes,
                                style: TextStyle(
                                    color: Colors.grey[600], fontSize: 13),
                              ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              "Principal",
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[600]),
                            ),
                            Text(
                              "₹${loan.amount.toStringAsFixed(0)}",
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),

                    Divider(height: 24),

                    // 2x2 Interest & Balance Breakdown
                    Row(
                      children: [
                        Expanded(
                          child: _infoTile(
                            "Interest Till Today",
                            "₹${interestToday.toStringAsFixed(2)}",
                            Colors.blue[700]!,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _infoTile(
                            "Interest Till Due",
                            "₹${interestTillDue.toStringAsFixed(2)}",
                            Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _infoTile(
                            "Rate & Period",
                            "${loan.interestRate}% (${loan.rateType})",
                            Colors.black87,
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: _infoTile(
                            "Remaining Balance",
                            "₹${remainingBalance.toStringAsFixed(2)}",
                            Colors.red[700]!,
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 14),

                    // Dates Row
                    Text(
                      "Start Date: ${loan.startDate}   •   Due Date: ${loan.dueDate.isEmpty ? 'Open' : loan.dueDate}",
                      style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                    ),

                    SizedBox(height: 14),

                    // Payment Progress Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Repayment Progress",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                        Text(
                          "${(progress * 100).toStringAsFixed(0)}%",
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ],
                    ),
                    SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 8,
                      backgroundColor: Colors.grey[200],
                      color: loan.status == 'settled'
                          ? Colors.green
                          : Colors.blue[700],
                    ),
                    SizedBox(height: 6),
                    Text(
                      "Paid ₹${loan.paidAmount.toStringAsFixed(2)} of ₹${totalPayable.toStringAsFixed(2)}",
                      style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                    ),

                    SizedBox(height: 18),

                    // Record Payment Button (Connects to Day 10 PaymentScreen)
                    if (loan.status != 'settled')
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => PaymentScreen(
                                  loan: loan,
                                  totalPayable: totalPayable,
                                ),
                              ),
                            );
                          },
                          icon: Icon(Icons.add_circle_outline,
                              color: Colors.white),
                          label: Text(
                            "Record Payment & Attach Proof",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue[700],
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      )
                    else
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.green),
                        ),
                        child: Center(
                          child: Text(
                            "✓ Loan Fully Settled",
                            style: TextStyle(
                              color: Colors.green[800],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            SizedBox(height: 18),

            // 2. Payment Installment History Section
            Text(
              "Payment Installment History",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),

            StreamBuilder<List<PaymentModel>>(
              stream: _firestoreService.getPaymentsStream(loan.id),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }

                List<PaymentModel> payments = snapshot.data ?? [];

                if (payments.isEmpty) {
                  return Card(
                    child: Padding(
                      padding: EdgeInsets.all(20),
                      child: Center(
                        child: Text(
                          "No installment payments recorded yet.",
                          style: TextStyle(color: Colors.grey[600]),
                        ),
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  shrinkWrap: true,
                  physics: NeverScrollableScrollPhysics(),
                  itemCount: payments.length,
                  itemBuilder: (context, index) {
                    PaymentModel pay = payments[index];
                    return Card(
                      margin: EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: Colors.green[100],
                          child: Icon(Icons.check, color: Colors.green[800]),
                        ),
                        title: Text(
                          "₹${pay.amount.toStringAsFixed(2)}  •  ${pay.mode}",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text("Paid on ${pay.paymentDate}"),
                        trailing: pay.proofUrl.isNotEmpty
                            ? Chip(
                                label: Text("Proof Attached",
                                    style: TextStyle(fontSize: 11)),
                                backgroundColor: Colors.blue[50],
                              )
                            : null,
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoTile(String label, String value, Color valueColor) {
    return Container(
      padding: EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[600])),
          SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}