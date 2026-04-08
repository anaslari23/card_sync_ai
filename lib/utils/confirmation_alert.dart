import '../exports.dart';

Future<bool> confirmationAlert({
  required String content,
  String? title,
  VoidCallback? onConfirm,
  bool showYesButton = true,
  bool showNoButton = true,
  String yesText = 'Yes',
  String noText = 'No',
  bool barrierDismissible = true,
  Color? confirmButtonColor,
  Color? cancelButtonColor,
  IconData? confirmIcon,
  IconData? cancelIcon,
  IconData? dialogIcon,
  Color? dialogIconColor,
}) async {
  final result = await showDialog(
    barrierDismissible: barrierDismissible,
    context: Get.context!,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
        ),
        insetPadding: EdgeInsets.all(15.0),
        scrollable: false,
        title: Row(
          children: [
            if (dialogIcon != null) ...[
              Icon(
                dialogIcon,
                color: dialogIconColor ?? theme.primaryColor,
                size: 24,
              ),
              SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                title ?? "Confirmation Alert",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 18,
                ),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: MediaQuery.of(context).size.width * 0.8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                content,
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (showNoButton)
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          cancelButtonColor ?? Colors.grey.shade200,
                      foregroundColor: Colors.black87,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop(false);
                    },
                    icon: Icon(
                      cancelIcon ?? Icons.close,
                      size: 18,
                      color: Colors.black87,
                    ),
                    label: Text(noText),
                  ),
                ),
              if (showYesButton)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: confirmButtonColor ?? theme.primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 15, vertical: 10),
                  ),
                  onPressed: () {
                    Navigator.of(context).pop(true);
                  },
                  icon: Icon(
                    confirmIcon ?? Icons.check,
                    size: 18,
                    color: Colors.white,
                  ),
                  label: Text(yesText),
                ),
            ],
          ),
        ],
      );
    },
  );

  if (result == true) {
    if (onConfirm != null) onConfirm();
    return true;
  } else {
    return false;
  }
}
