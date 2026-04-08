import 'package:flutter/material.dart';

/// Shows a customized alert dialog
Future<void> showCustomAlert({
  required BuildContext context,
  required String title,
  required String message,
  String? primaryButtonText,
  String? secondaryButtonText,
  VoidCallback? onPrimaryPressed,
  VoidCallback? onSecondaryPressed,
  bool barrierDismissible = true,
}) async {
  return showDialog<void>(
    context: context,
    barrierDismissible: barrierDismissible,
    builder: (BuildContext context) {
      return AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: ListBody(
            children: <Widget>[
              Text(message),
            ],
          ),
        ),
        actions: <Widget>[
          if (secondaryButtonText != null)
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                onSecondaryPressed?.call();
              },
              child: Text(secondaryButtonText),
            ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              onPrimaryPressed?.call();
            },
            child: Text(primaryButtonText ?? 'OK'),
          ),
        ],
      );
    },
  );
}

/// Shows a success alert
Future<void> showSuccessAlert({
  required BuildContext context,
  required String message,
  String? buttonText,
  VoidCallback? onPressed,
}) {
  return showCustomAlert(
    context: context,
    title: 'Success',
    message: message,
    primaryButtonText: buttonText ?? 'OK',
    onPrimaryPressed: onPressed,
  );
}

/// Shows an error alert
Future<void> showErrorAlert({
  required BuildContext context,
  required String message,
  String? buttonText,
  VoidCallback? onPressed,
  bool showRetry = false,
  VoidCallback? onRetry,
}) {
  return showCustomAlert(
    context: context,
    title: 'Error',
    message: message,
    primaryButtonText: buttonText ?? 'OK',
    onPrimaryPressed: onPressed,
    secondaryButtonText: showRetry ? 'Retry' : null,
    onSecondaryPressed: onRetry,
  );
}
