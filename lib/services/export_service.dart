import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/transaction_model.dart';
import 'firestore_service.dart';

// ExportService converts the user's Cloud Firestore loan ledger into a downloadable/shareable CSV file
class ExportService {
  final FirestoreService _firestoreService = FirestoreService();

  // Computes Simple Interest accrued from startDate up to today
  double _computeInterestTillToday(TransactionModel loan) {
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

  // Escapes commas and quotes so CSV cells never break spreadsheet columns
  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  // Generates CSV content from the user's live Firestore transactions
  Future<String> generateTransactionsCsv() async {
    List<TransactionModel> loans =
        await _firestoreService.getTransactionsStream().first;

    List<String> rows = [
      "Loan ID,Contact Name,Type,Principal (INR),Interest Rate (%),Rate Period,Start Date,Due Date,Interest Till Today (INR),Total Payable (INR),Paid Amount (INR),Status,Notes"
    ];

    for (var loan in loans) {
      double interestToday = _computeInterestTillToday(loan);
      double totalPayable = loan.amount + interestToday;

      rows.add([
        _escapeCsv(loan.id),
        _escapeCsv(loan.contactName),
        loan.type.toUpperCase(),
        loan.amount.toStringAsFixed(2),
        loan.interestRate.toStringAsFixed(2),
        loan.rateType,
        _escapeCsv(loan.startDate),
        _escapeCsv(loan.dueDate.isEmpty ? 'Open' : loan.dueDate),
        interestToday.toStringAsFixed(2),
        totalPayable.toStringAsFixed(2),
        loan.paidAmount.toStringAsFixed(2),
        loan.status.toUpperCase(),
        _escapeCsv(loan.notes),
      ].join(','));
    }

    return rows.join('\n');
  }

  // Exports CSV: shares file on Android/iOS, or copies CSV to clipboard on Web
  Future<String> exportAndShareCsv() async {
    String csvData = await generateTransactionsCsv();
    String todayStr = DateTime.now().toIso8601String().split('T').first;
    String fileName = "smartinterestx_ledger_$todayStr.csv";

    if (kIsWeb) {
      await Clipboard.setData(ClipboardData(text: csvData));
      return "CSV copied to clipboard (Web mode)! Paste into Excel or Google Sheets.";
    }

    Directory tempDir = await getTemporaryDirectory();
    File csvFile = File('${tempDir.path}/$fileName');
    await csvFile.writeAsString(csvData);

    await Share.shareXFiles(
      [XFile(csvFile.path)],
      subject: 'SmartInterestX Loan Ledger ($todayStr)',
      text: 'Attached is my SmartInterestX loan and interest CSV report.',
    );

    return "Exported $fileName successfully!";
  }
}