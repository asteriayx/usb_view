import 'package:flutter/material.dart';

class WifiPasswordField extends StatefulWidget {
  const WifiPasswordField({super.key, required this.controller});
  final TextEditingController controller;

  @override
  State<WifiPasswordField> createState() => _WifiPasswordFieldState();
}

class _WifiPasswordFieldState extends State<WifiPasswordField> {
  bool _obscured = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    obscureText: _obscured,
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: 'Wi-Fi 密码',
      prefixIcon: const Icon(Icons.lock_outline),
      suffixIcon: IconButton(
        tooltip: _obscured ? '显示密码' : '隐藏密码',
        onPressed: () => setState(() => _obscured = !_obscured),
        icon: Icon(
          _obscured ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}
