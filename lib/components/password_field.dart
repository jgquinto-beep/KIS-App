import 'package:flutter/material.dart';

class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String labelText;
  final bool requireValidation;
  final TextEditingController? confirmController;
  final bool onlyMatchValidation; // NEW flag for confirm password

  const PasswordField({
    super.key,
    required this.controller,
    required this.labelText,
    this.requireValidation = true,
    this.confirmController,
    this.onlyMatchValidation = false, // default false
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscureText = true;

  final _strongPasswordRegex = RegExp(
    r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]{8,}$',
  );

  InputDecoration _decoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: Colors.grey[700]),
      filled: true,
      fillColor: Colors.grey.shade200,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.blue.shade700, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
    );
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscureText,
      decoration: _decoration(widget.labelText, Icons.lock).copyWith(
        suffixIcon: IconButton(
          icon: Icon(
            _obscureText ? Icons.visibility_off : Icons.visibility,
            color: Colors.grey[700],
          ),
          onPressed: () => setState(() => _obscureText = !_obscureText),
        ),
        errorMaxLines: 6,
      ),
      validator: (value) {
        if (!widget.requireValidation) return null;

        if (value == null || value.isEmpty) return "Please enter a password";

        if (widget.onlyMatchValidation) {
          // Confirm password field: only check match
          if (widget.confirmController != null &&
              widget.confirmController!.text.isNotEmpty &&
              value != widget.confirmController!.text) {
            return "Passwords do not match";
          }
          return null;
        }

        // Main password field: check strong password
        if (!_strongPasswordRegex.hasMatch(value)) {
          return "Password must contain:\n"
              "- At least 8 characters\n"
              "- One uppercase letter\n"
              "- One lowercase letter\n"
              "- One number\n"
              "- One special character";
        }

        // Optional confirm password match check
        if (widget.confirmController != null &&
            widget.confirmController!.text.isNotEmpty &&
            value != widget.confirmController!.text) {
          return "Passwords do not match";
        }

        return null;
      },
    );
  }
}
