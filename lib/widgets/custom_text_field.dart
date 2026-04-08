// import 'package:card_sync_ai/configs/app_theme.dart';
// import 'package:card_sync_ai/exports.dart';

// class CustomTextField extends StatelessWidget {
//   final TextEditingController controller;
//   final String hintText;
//   final String? labelText;
//   final Widget? prefixIcon;
//   final Widget? suffixIcon;
//   final bool obscureText;
//   final TextInputType keyboardType;
//   final String? Function(String?)? validator;
//   final Function(String)? onChanged;
//   final bool enabled;
//   final int maxLines;
//   final FocusNode? focusNode;
//   final TextInputAction? textInputAction;
//   final Function(String)? onSubmitted;

//   const CustomTextField({
//     super.key,
//     required this.controller,
//     required this.hintText,
//     this.labelText,
//     this.prefixIcon,
//     this.suffixIcon,
//     this.obscureText = false,
//     this.keyboardType = TextInputType.text,
//     this.validator,
//     this.onChanged,
//     this.enabled = true,
//     this.maxLines = 1,
//     this.focusNode,
//     this.textInputAction,
//     this.onSubmitted,
//   });

//   @override
//   Widget build(BuildContext context) {
//     return TextFormField(
//       controller: controller,
//       obscureText: obscureText,
//       keyboardType: keyboardType,
//       validator: validator,
//       onChanged: onChanged,
//       enabled: enabled,
//       maxLines: maxLines,
//       focusNode: focusNode,
//       textInputAction: textInputAction,
//       onFieldSubmitted: onSubmitted,
//       cursorColor: AppTheme.primaryColor,
//       style: TextStyle(
//         fontSize: 16,
//         color: AppTheme.primaryTextColor,
//       ),
//       decoration: InputDecoration(
//         filled: true,
//         fillColor: Colors.white,
//         hintText: hintText,
//         labelText: labelText,
//         hintStyle: TextStyle(
//           color: Colors.grey.shade400,
//           fontSize: 15,
//         ),
//         labelStyle: TextStyle(
//           color: AppTheme.primaryColor,
//         ),
//         prefixIcon: prefixIcon,
//         suffixIcon: suffixIcon,
//         contentPadding: const EdgeInsets.symmetric(
//           horizontal: 16,
//           vertical: 16,
//         ),
//         border: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(8),
//           borderSide: BorderSide(color: Colors.grey.shade300),
//         ),
//         enabledBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(8),
//           borderSide: BorderSide(color: Colors.grey.shade300),
//         ),
//         focusedBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(8),
//           borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.5),
//         ),
//         errorBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(8),
//           borderSide: BorderSide(color: Colors.red.shade300),
//         ),
//         focusedErrorBorder: OutlineInputBorder(
//           borderRadius: BorderRadius.circular(8),
//           borderSide: const BorderSide(color: Colors.red, width: 1.5),
//         ),
//       ),
//     );
//   }
// }
