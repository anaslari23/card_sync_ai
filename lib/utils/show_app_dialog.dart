import 'package:flutter/material.dart';
import 'package:get/get.dart';

/// Shows a customizable app dialog with nice styling and animations.
///
/// [content] - The main content widget of the dialog
/// [title] - The title text for the dialog header
/// [showTransition] - Whether to show the sliding transition animation
/// [barrierDismissible] - Whether clicking outside the dialog dismisses it
/// [titleStyle] - Custom text style for the title
/// [backgroundColor] - Background color for the dialog body
/// [headerColor] - Background color for the header
/// [closeButtonColor] - Color for the close button
/// [borderRadius] - Border radius for the dialog corners
Future<T?> showAppDialog<T>(
  Widget content, {
  String title = "",
  bool showTransition = true,
  bool barrierDismissible = false,
  TextStyle? titleStyle,
  Color? backgroundColor,
  Color? headerColor,
  Color? closeButtonColor,
  double borderRadius = 12.0,
}) {
  final theme = Get.theme;
  final headerColor0 = headerColor ?? theme.primaryColor.withOpacity(0.1);
  final backgroundColor0 = backgroundColor ?? theme.dialogBackgroundColor;
  final closeButtonColor0 = closeButtonColor ?? theme.colorScheme.onSurface;
  final titleStyle0 = titleStyle ??
      TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: theme.textTheme.titleLarge?.color,
      );

  return Get.generalDialog<T>(
    barrierLabel: "",
    barrierDismissible: barrierDismissible,
    barrierColor: Colors.black.withOpacity(0.6),
    transitionDuration: Duration(milliseconds: showTransition ? 300 : 0),
    pageBuilder: (context, animation, secondaryAnimation) {
      return Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
        ),
        elevation: 5,
        insetPadding: EdgeInsets.symmetric(
          vertical: 30,
          horizontal: 20,
        ),
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: backgroundColor0,
            borderRadius: BorderRadius.circular(borderRadius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 10,
                spreadRadius: 1,
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                color: headerColor0,
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: titleStyle0,
                      ),
                    ),
                    SizedBox(width: 10),
                    InkWell(
                      onTap: () => Get.back(),
                      borderRadius: BorderRadius.circular(50),
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Icon(
                          Icons.close,
                          size: 24,
                          color: closeButtonColor0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Flexible(
                child: SingleChildScrollView(
                  physics: BouncingScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                    child: content,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
    transitionBuilder: !showTransition
        ? null
        : (_, animation, __, child) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              ),
              child: ScaleTransition(
                scale: CurvedAnimation(
                  parent: animation,
                  curve: Curves.easeOutCubic,
                ),
                child: child,
              ),
            );
          },
  );
}

/// Shows a simple confirmation dialog with Yes/No buttons
Future<bool?> showConfirmDialog({
  required String title,
  required String message,
  String confirmText = "Yes",
  String cancelText = "No",
  Color? confirmColor,
}) {
  return showAppDialog<bool>(
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          style: TextStyle(fontSize: 16),
        ),
        SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Get.back(result: false),
              child: Text(cancelText),
            ),
            SizedBox(width: 12),
            ElevatedButton(
              onPressed: () => Get.back(result: true),
              style: ElevatedButton.styleFrom(
                backgroundColor: confirmColor ?? Get.theme.primaryColor,
              ),
              child: Text(confirmText),
            ),
          ],
        ),
      ],
    ),
    title: title,
  );
}
