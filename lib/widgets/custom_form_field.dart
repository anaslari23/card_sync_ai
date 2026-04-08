import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class CustomFormField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final bool isPassword;
  final bool showDropDown;
  final bool readOnly;
  final VoidCallback? onTap;
  final IconData? prefixIcon;
  final int? maxLines;
  final bool labelSeparate;
  final List<TextInputFormatter>? inputFormatters;
  final FocusNode? focusNode;
  final FocusNode? nextFocusNode;
  final Function(String)? onFieldSubmitted;
  final bool autofocus;
  final String? hintText;
  final Widget? suffixWidget;
  final Iterable<String>? autofillHints;
  final EdgeInsetsGeometry? contentPadding;

  const CustomFormField({
    super.key,
    required this.controller,
    required this.label,
    this.labelSeparate = false,
    this.validator,
    this.keyboardType,
    this.isPassword = false,
    this.showDropDown = false,
    this.readOnly = false,
    this.onTap,
    this.prefixIcon,
    this.maxLines = 1,
    this.inputFormatters,
    this.focusNode,
    this.nextFocusNode,
    this.onFieldSubmitted,
    this.autofocus = false,
    this.hintText,
    this.suffixWidget,
    this.autofillHints,
    this.contentPadding,
  });

  @override
  State<CustomFormField> createState() => _CustomFormFieldState();
}

class _CustomFormFieldState extends State<CustomFormField> {
  bool _obscureText = true;

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.labelSeparate)
          Text(
            widget.label,
            style: TextStyle(color: Colors.white, fontSize: 12),
          ),
        if (widget.labelSeparate) const SizedBox(height: 2),
        TextFormField(
          autofillHints: widget.autofillHints,
          controller: widget.controller,
          validator: widget.validator,
          keyboardType: widget.keyboardType,
          obscureText: widget.isPassword && _obscureText,
          readOnly: widget.readOnly,
          onTap: widget.onTap,
          maxLines: widget.isPassword ? 1 : widget.maxLines,
          inputFormatters: widget.inputFormatters,
          focusNode: widget.focusNode,
          autofocus: widget.autofocus,
          onFieldSubmitted: widget.onFieldSubmitted,
          style: TextStyle(
            fontSize: 16,
            color: isDarkMode ? Colors.white : Colors.black87,
          ),
          decoration: InputDecoration(
            labelText: widget.labelSeparate ? null : widget.label,
            hintText:
                widget.labelSeparate ? (widget.hintText ?? widget.label) : null,
            hintStyle: TextStyle(
              color: isDarkMode ? Colors.white70 : Colors.black26,
              fontSize: 15,
            ),
            labelStyle: TextStyle(
              color: isDarkMode ? Colors.white70 : Colors.black54,
              fontSize: 15,
            ),
            prefixIcon: widget.prefixIcon != null
                ? Icon(widget.prefixIcon, size: 20)
                : null,
            suffixIcon: widget.suffixWidget ?? _buildSuffixIcon(),
            filled: true,
            fillColor: isDarkMode
                ? Colors.white.withOpacity(0.08)
                : Colors.grey.shade50,
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: isDarkMode ? Colors.white24 : Colors.grey.shade300,
                width: 1.0,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: Theme.of(context).primaryColor,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: Colors.red.shade300,
                width: 1.0,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: Colors.red,
                width: 1.5,
              ),
            ),
            contentPadding: widget.contentPadding ??
                const EdgeInsets.symmetric(
                  vertical: 16.0,
                  horizontal: 16.0,
                ),
          ),
        ),
      ],
    );
  }

  Widget? _buildSuffixIcon() {
    if (widget.showDropDown) {
      return const Icon(Icons.arrow_drop_down);
    } else if (widget.isPassword) {
      return IconButton(
        icon: Icon(
          _obscureText ? Icons.visibility_off : Icons.visibility,
          size: 20,
        ),
        onPressed: () {
          setState(() {
            _obscureText = !_obscureText;
          });
        },
      );
    }
    return null;
  }
}
