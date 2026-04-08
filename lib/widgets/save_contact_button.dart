import 'package:flutter/material.dart';

import '../models/business_card_model.dart';
import '../utils/alert_helper.dart';
import '../utils/save_contact.dart';

class SaveContactButton extends StatelessWidget {
  final BusinessCardModel businessCard;
  final VoidCallback? onSuccess;
  final VoidCallback? onError;
  final Widget? child;
  final ButtonStyle? style;

  const SaveContactButton({
    super.key,
    required this.businessCard,
    this.onSuccess,
    this.onError,
    this.child,
    this.style,
  });

  Future<void> _handleSaveContact(BuildContext context) async {
    // Show loading indicator
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    scaffoldMessenger.showSnackBar(
      const SnackBar(
        content: Text('Saving contact...'),
        duration: Duration(seconds: 1),
      ),
    );

    // Attempt to save the contact
    final result = await saveContactToDevice(businessCard: businessCard);

    // Dismiss the loading indicator
    scaffoldMessenger.hideCurrentSnackBar();

    // Handle the result
    if (result.success) {
      // Show success message
      await showSuccessAlert(
        context: context,
        message: 'Contact saved successfully!',
        buttonText: 'View Contact',
        onPressed: () {
          openContact(result.contactId!);
          onSuccess?.call();
        },
      );
    } else {
      // Show error message
      await showErrorAlert(
        context: context,
        message: result.errorMessage ?? 'Failed to save contact',
        showRetry: true,
        onRetry: () => _handleSaveContact(context),
        onPressed: () => onError?.call(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      style: style,
      onPressed: () => _handleSaveContact(context),
      child: child ?? const Text('Save Contact'),
    );
  }
}
