import 'package:flutter/material.dart';
import '../../models/transaction_model.dart';
import '../../models/payment_model.dart';
import '../../services/firestore_service.dart';

// PaymentScreen lets the user record an installment payment (partial or full),
// choose a payment mode (UPI/Cash/Bank), and attach payment receipt reference/proof
class PaymentScreen extends StatefulWidget {
  final TransactionModel loan;
  final double totalPayable;

  PaymentScreen({required this.loan, required this.totalPayable});

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  final _formKey = GlobalKey<FormState>();
  final FirestoreService _firestoreService = FirestoreService();

  late TextEditingController amountController;
  final TextEditingController proofRefController = TextEditingController();

  String selectedMode = 'UPI';
  DateTime paymentDate = DateTime.now();
  bool isSaving = false;

  final List<String> paymentModes = ['UPI', 'Bank Transfer', 'Cash', 'Other'];

  @override
  void initState() {
    super.initState();
    // Pre-fill remaining balance so full settlement takes one tap
    double remaining =
        (widget.totalPayable - widget.loan.paidAmount).clamp(0.0, double.infinity);
    amountController = TextEditingController(
      text: remaining > 0 ? remaining.toStringAsFixed(2) : '',
    );
  }

  // Formats DateTime as YYYY-MM-DD
  String formatDate(DateTime date) {
    String y = date.year.toString();
    String m = date.month.toString().padLeft(2, '0');
    String d = date.day.toString().padLeft(2, '0');
    return "$y-$m-$d";
  }

  // Opens DatePicker for the payment date
  Future<void> pickPaymentDate() async {
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      setState(() {
        paymentDate = picked;
      });
    }
  }

  // Saves the PaymentModel receipt and updates parent loan's paidAmount & status
  void handleSavePayment() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isSaving = true;
    });

    double enteredAmount = double.parse(amountController.text.trim());
    double updatedPaidAmount = widget.loan.paidAmount + enteredAmount;

    // Automatically mark loan 'settled' if paid amount covers totalPayable
    String updatedStatus =
        updatedPaidAmount >= (widget.totalPayable - 0.5) ? 'settled' : 'partial';

    String paymentId = DateTime.now().millisecondsSinceEpoch.toString();

    PaymentModel newPayment = PaymentModel(
      id: paymentId,
      transactionId: widget.loan.id,
      amount: enteredAmount,
      paymentDate: formatDate(paymentDate),
      mode: selectedMode,
      proofUrl: proofRefController.text.trim(),
    );

    try {
      await _firestoreService.recordPayment(
        payment: newPayment,
        newPaidAmount: updatedPaidAmount,
        newStatus: updatedStatus,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            updatedStatus == 'settled'
                ? "Payment recorded! Loan is now SETTLED."
                : "Installment of ₹${enteredAmount.toStringAsFixed(2)} recorded!",
          ),
        ),
      );

      // Return back to Loans List so refreshed Firestore stream updates immediately
      Navigator.pop(context);
      Navigator.pop(context);
    } catch (e) {
      setState(() {
        isSaving = false;
      });
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error recording payment: $e")),
      );
    }
  }

  @override
  void dispose() {
    amountController.dispose();
    proofRefController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    double remaining =
        (widget.totalPayable - widget.loan.paidAmount).clamp(0.0, double.infinity);

    return Scaffold(
      appBar: AppBar(
        title: Text("Record Payment"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Loan Balance Summary Banner
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.loan.contactName,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[900],
                      ),
                    ),
                    SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Total Payable:"),
                        Text(
                          "₹${widget.totalPayable.toStringAsFixed(2)}",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Remaining Balance:"),
                        Text(
                          "₹${remaining.toStringAsFixed(2)}",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.red[700],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(height: 20),

              // 2. Payment Amount Input
              TextFormField(
                controller: amountController,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: "Installment Amount (₹) *",
                  prefixIcon: Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                validator: (value) {
                  double? amt = double.tryParse(value ?? '');
                  if (amt == null || amt <= 0) {
                    return "Enter a valid amount greater than 0";
                  }
                  return null;
                },
              ),

              SizedBox(height: 18),

              // 3. Payment Mode Selector (ChoiceChips)
              Text(
                "Payment Mode *",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: paymentModes.map((mode) {
                  return ChoiceChip(
                    label: Text(mode),
                    selected: selectedMode == mode,
                    selectedColor: Colors.blue[100],
                    onSelected: (_) {
                      setState(() {
                        selectedMode = mode;
                      });
                    },
                  );
                }).toList(),
              ),

              SizedBox(height: 18),

              // 4. Payment Date Picker
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: pickPaymentDate,
                  icon: Icon(Icons.calendar_today, size: 16),
                  label: Text("Payment Date: ${formatDate(paymentDate)}"),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),

              SizedBox(height: 18),

              // 5. Receipt Reference / Proof Link Field
              TextFormField(
                controller: proofRefController,
                decoration: InputDecoration(
                  labelText: "UPI Ref ID / Receipt Proof Note (Optional)",
                  hintText: "e.g. UPI Ref #482910492 or Cash Receipt #12",
                  prefixIcon: Icon(Icons.receipt_long_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),

              SizedBox(height: 28),

              // 6. Confirm Payment Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  onPressed: isSaving ? null : handleSavePayment,
                  icon: Icon(Icons.check_circle_outline, color: Colors.white),
                  label: isSaving
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text(
                          "Confirm & Save Payment",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}