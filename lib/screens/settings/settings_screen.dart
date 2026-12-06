import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/auth_service.dart';
import '../../services/notification_service.dart';
import '../../services/export_service.dart';
import '../auth/login_screen.dart';

// SettingsScreen manages Due-Date Reminder preferences, CSV Export, and Logout
class SettingsScreen extends StatefulWidget {
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final AuthService _authService = AuthService();
  final NotificationService _notificationService = NotificationService();
  final ExportService _exportService = ExportService();

  // Default reminder lead time (1, 3, or 7 days before due date)
  int reminderDaysBefore = 1;
  bool isExporting = false;

  void sendTestNotification() async {
    await _notificationService.showInstantReminder(
      title: "SmartInterestX Due Reminder",
      body:
          "Test alert: Reminders are configured for $reminderDaysBefore day(s) before due date.",
    );

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          "Reminder preference ($reminderDaysBefore day${reminderDaysBefore > 1 ? 's' : ''} before) tested!",
        ),
      ),
    );
  }

  void handleCsvExport() async {
    setState(() => isExporting = true);
    try {
      String resultMsg = await _exportService.exportAndShareCsv();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(resultMsg)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Export error: $e")),
      );
    } finally {
      if (mounted) {
        setState(() => isExporting = false);
      }
    }
  }

  void handleLogout() async {
    await _authService.logoutUser();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (context) => LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    User? currentUser = FirebaseAuth.instance.currentUser;

    return Scaffold(
      appBar: AppBar(
        title: Text("Settings"),
        backgroundColor: Colors.blue[700],
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Account Profile Card
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.blue[700],
                  child: Icon(Icons.person, color: Colors.white),
                ),
                title: Text(
                  currentUser?.displayName ?? "SmartInterestX User",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(currentUser?.email ?? "Signed in"),
              ),
            ),

            SizedBox(height: 18),

            // 2. Due-Date Reminder Preferences Card
            Text(
              "Due-Date Reminder Preferences",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Notify me before a loan's due date:",
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                    SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [1, 3, 7].map((days) {
                        return ChoiceChip(
                          label: Text("$days day${days > 1 ? 's' : ''} before"),
                          selected: reminderDaysBefore == days,
                          selectedColor: Colors.blue[100],
                          onSelected: (_) {
                            setState(() => reminderDaysBefore = days);
                          },
                        );
                      }).toList(),
                    ),
                    SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: sendTestNotification,
                        icon: Icon(Icons.notifications_active_outlined),
                        label: Text("Test Due Reminder Alert"),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            SizedBox(height: 18),

            // 3. CSV Spreadsheet Export & Cloud Sync Card
            Text(
              "Data Export & Cloud Backup",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Export all Given & Taken loans with live interest calculations to a spreadsheet.",
                      style: TextStyle(fontSize: 13, color: Colors.grey[700]),
                    ),
                    SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: isExporting ? null : handleCsvExport,
                        icon: Icon(Icons.file_download_outlined,
                            color: Colors.white),
                        label: isExporting
                            ? SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                "Export Transactions to CSV",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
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

            SizedBox(height: 24),

            // 4. Logout Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: handleLogout,
                icon: Icon(Icons.logout, color: Colors.white),
                label: Text(
                  "Logout",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[600],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}