import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Text field with the app's look. Validation messages show under the field.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.validator,
    this.keyboardType,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
    this.obscureText = false,
    this.autofillHints,
    this.inputFormatters,
    this.suffix,
    this.suffixText,
    this.helperText,
    this.enabled = true,
    this.autofocus = false,
    this.focusNode,
    this.onChanged,
  });

  final String label;
  final TextEditingController? controller;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool obscureText;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final Widget? suffix;
  final String? suffixText;
  final String? helperText;
  final bool enabled;
  final bool autofocus;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      validator: validator,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      onFieldSubmitted: onSubmitted,
      onChanged: onChanged,
      obscureText: obscureText,
      autofillHints: autofillHints,
      inputFormatters: inputFormatters,
      enabled: enabled,
      autofocus: autofocus,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      scrollPadding: const EdgeInsets.only(
        bottom: 120,
      ), // keeps the field above the keyboard
      decoration: InputDecoration(
        labelText: label,
        helperText: helperText,
        suffixIcon: suffix,
        suffixText: suffixText,
      ),
    );
  }
}
