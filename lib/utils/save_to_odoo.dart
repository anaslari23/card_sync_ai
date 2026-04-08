import 'package:card_sync_ai/utils/extract_card_details.dart';
import 'package:card_sync_ai/utils/select_option_or_create.dart';
import 'package:card_sync_ai/utils/show_app_dialog.dart';

import '../exports.dart';
import '../managers/loading_manager.dart';
import '../models/card_source.dart';
import '../models/schedule_model.dart';

// Define enums for various action types
enum NextAction {
  activity,
  home,
  scan,
  none,
  capture,
  upload,
  qr,
}

// hello
// Enhanced dialog content with animation and themed styling
Widget buildIconMessage({
  required BuildContext context,
  required IconData icon,
  required Color iconColor,
  required String message,
  double iconSize = 50,
}) {
  final theme = Theme.of(context);

  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      // AnimatedContainer for subtle breathing effect on icons
      AnimatedContainer(
        duration: const Duration(seconds: 1),
        curve: Curves.easeInOut,
        height: iconSize + 20,
        width: iconSize + 20,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Center(
          child: Icon(
            icon,
            color: iconColor,
            size: iconSize,
          ),
        ),
      ),
      const SizedBox(height: 24),
      Text(
        message,
        textAlign: TextAlign.center,
        style: theme.textTheme.bodyLarge?.copyWith(
          height: 1.4,
          fontWeight: FontWeight.w500,
        ),
      ),
    ],
  );
}

// Themed styled button
Widget buildStyledButton({
  required BuildContext context,
  required String text,
  required VoidCallback onPressed,
  bool isPrimary = true,
  IconData? icon,
}) {
  final theme = Theme.of(context);
  final primaryColor = theme.colorScheme.primary;
  final buttonTextColor =
      isPrimary ? theme.colorScheme.onPrimary : primaryColor;

  return Container(
    height: 48,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(12),
      boxShadow: isPrimary
          ? [
              BoxShadow(
                color: primaryColor.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 3),
              )
            ]
          : null,
    ),
    child: Material(
      color: isPrimary ? primaryColor : Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  color: buttonTextColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
              ],
              Text(
                text,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: buttonTextColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> saveToOdoo({required BusinessCardModel card}) async {
  final context = Get.context!;
  final theme = Theme.of(context);

  try {
    // Step 1: Select source first
    LoadingManager.startLoading();
    final sourceList = await Get.find<BusinessCardService>().getSourceList();
    LoadingManager.dismissLoading();

    final selectedSource = await selectOptionOrCreate(
      title: "Select Source (Optional)",
      context: Get.context!,
      items: sourceList.map((e) => e.name).toList(),
    );
    if (selectedSource != null) {
      card.source = CardSource.fromString(selectedSource);
    }

    // Step 2: Schedule activity
    final activityForm = await showAppDialog(
      Container(
        padding: const EdgeInsets.all(5),
        child: ScheduleActivityForm(),
      ),
      title: 'Schedule Activity (Optional)',
    );
    if (activityForm is ScheduleFormModel) {
      card.activityType = activityForm.activityType;
      card.dueDate = activityForm.dueDate;
      card.summary = activityForm.summary;
      card.note = activityForm.note;
      card.assignedToId = activityForm.assignedToId;
      card.assignedTo = activityForm.assignedToId;
    }

    // Step 3: Save to Odoo with a single API call
    LoadingManager.startLoading();
    final leadId = await Get.find<BusinessCardService>().addToOdoo(
      businessCard: card,
    );

    if (leadId == null) {
      LoadingManager.dismissLoading();

      // Show error with themed container
      await showAppDialog(
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
          decoration: BoxDecoration(
            color: theme.dialogBackgroundColor,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              buildIconMessage(
                context: Get.context!,
                icon: Icons.error_outline,
                iconColor: theme.colorScheme.error,
                message:
                    'Failed to add contact to Odoo.\nPlease try again later.',
              ),
              const SizedBox(height: 30),
              buildStyledButton(
                context: Get.context!,
                text: 'OK',
                onPressed: () => Get.back(),
                icon: Icons.check_circle_outline,
              ),
            ],
          ),
        ),
        title: 'Error',
      );
      return;
    }

    card.savedToOdoo = true;

    card.leadId = leadId.toString();
    LoadingManager.dismissLoading();

    // Final dialog with activity creation and scan new card options
    final NextAction? nextAction = await showAppDialog(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        decoration: BoxDecoration(
          color: theme.dialogBackgroundColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Success animation
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 800),
              tween: Tween(begin: 0.0, end: 1.0),
              builder: (context, value, child) {
                return Transform.scale(
                  scale: 0.8 + (value * 0.2),
                  child: Opacity(
                    opacity: value,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_circle,
                        color: theme.colorScheme.primary,
                        size: 60,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Success!',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Contact successfully added to Odoo',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 24),
            Divider(color: theme.dividerColor.withOpacity(0.5)),
            const SizedBox(height: 16),
            Text(
              'What would you like to do next?',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 24),

            // Home button
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withOpacity(0.2),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: buildStyledButton(
                context: Get.context!,
                text: 'Go to Home Screen',
                onPressed: () => Get.back(result: NextAction.home),
                icon: Icons.home_rounded,
              ),
            ),

            // Card scanning options section
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.dividerColor.withOpacity(0.3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.credit_card,
                        color: theme.colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        "Add Another Business Card",
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Get.back(result: NextAction.capture),
                          icon: const Icon(Icons.camera_alt_rounded),
                          label: const Text('Capture'),
                          style: ElevatedButton.styleFrom(
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: theme.colorScheme.surfaceVariant,
                            foregroundColor: theme.colorScheme.onSurfaceVariant,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => Get.back(result: NextAction.upload),
                          icon: const Icon(Icons.upload_file_rounded),
                          label: const Text('Upload'),
                          style: ElevatedButton.styleFrom(
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: theme.colorScheme.surfaceVariant,
                            foregroundColor: theme.colorScheme.onSurfaceVariant,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // QR Code option (centered)
                  Center(
                    child: SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () => Get.back(result: NextAction.qr),
                        icon: const Icon(Icons.qr_code_scanner_rounded),
                        label: const Text('Scan QR Code'),
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          backgroundColor:
                              theme.colorScheme.secondary.withOpacity(0.1),
                          foregroundColor: theme.colorScheme.secondary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      title: '', // Empty title as we have a custom title inside the content
    );

    if (nextAction == NextAction.capture) {
      final card = await captureAndExtractCardDetailsUnified();
      if (card != null) {
        await Get.toNamed(AddCardFormScreen.routeName, arguments: card);
      }
    } else if (nextAction == NextAction.upload) {
      final card = await captureAndExtractCardDetailsUnified();
      if (card != null) {
        await Get.toNamed(AddCardFormScreen.routeName, arguments: card);
      }
    } else if (nextAction == NextAction.qr) {
      final card = await captureAndExtractCardDetailsUnified();
      if (card != null) {
        await Get.toNamed(AddCardFormScreen.routeName, arguments: card);
      }
    } else if (nextAction == NextAction.home) {}
  } catch (e) {
    LoadingManager.dismissLoading();

    await showAppDialog(
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
        decoration: BoxDecoration(
          color: theme.dialogBackgroundColor,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            buildIconMessage(
              context: Get.context!,
              icon: Icons.error_outline,
              iconColor: theme.colorScheme.error,
              message: 'An unexpected error occurred.',
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Text(
                e.toString(),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 30),
            buildStyledButton(
              context: Get.context!,
              text: 'OK',
              onPressed: () => Get.back(),
            ),
          ],
        ),
      ),
      title: 'Error',
    );
  }
}
