import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'show_app_dialog.dart';

class DialogExamples {
  /// Basic dialog example
  static void showBasicDialog() {
    showAppDialog(
      SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "This is a basic dialog with improved styling.",
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () => Get.back(),
                child: Text("Close"),
              ),
            ),
          ],
        ),
      ),
      title: "Basic Dialog",
    );
  }

  /// Confirmation dialog example
  static void showConfirmationDialog() async {
    final confirmed = await showConfirmDialog(
      title: "Confirmation",
      message: "Are you sure you want to perform this action?",
      confirmText: "Yes, Proceed",
      cancelText: "Cancel",
    );

    if (confirmed == true) {
      // User confirmed the action
      Get.snackbar("Success", "Action confirmed!");
    }
  }

  /// Custom styled dialog example
  static void showCustomStyledDialog() {
    showAppDialog(
      SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "This dialog has custom styling with different colors.",
              style: TextStyle(fontSize: 16),
            ),
            SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: ElevatedButton(
                onPressed: () => Get.back(),
                child: Text("Got it"),
              ),
            ),
          ],
        ),
      ),
      title: "Custom Style",
      headerColor: Colors.purple.shade100,
      backgroundColor: Colors.white,
      titleStyle: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: Colors.purple.shade800,
      ),
      closeButtonColor: Colors.purple.shade800,
      borderRadius: 16.0,
    );
  }
}
