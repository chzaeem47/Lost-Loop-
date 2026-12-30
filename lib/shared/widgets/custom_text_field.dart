import 'package:flutter/material.dart';

class SignupTextField extends StatefulWidget {
  final String hintText;
  final IconData prefixIcon;
  final IconData? postfixIcon;
  final bool obscureText;
  final TextEditingController? controller;

  const SignupTextField({
    super.key,
    required this.hintText,
    required this.prefixIcon,
    this.postfixIcon,
    this.obscureText = false,
    this.controller,
  });

  @override
  State<SignupTextField> createState() => _SignupTextFieldState();
}

class _SignupTextFieldState extends State<SignupTextField> {
  bool _isPasswordVisible = false;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 380,
      child: TextField(
        controller: widget.controller,

        obscureText: widget.obscureText && !_isPasswordVisible,

        decoration: InputDecoration(
          hintText: widget.hintText,

          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 16),

          prefixIcon: Padding(
            padding: EdgeInsets.all(4),
            child: Container(
              decoration: BoxDecoration(
                color: Color(0xff143df4),
                borderRadius: BorderRadius.circular(40),
              ),
              child: Icon(widget.prefixIcon, color: Colors.white),
            ),
          ),

          suffixIcon: widget.obscureText
              ? IconButton(
                  onPressed: () {
                    setState(() {
                      _isPasswordVisible = !_isPasswordVisible;
                    });
                  },
                  icon: Icon(
                    _isPasswordVisible
                        ? Icons.visibility_off
                        : Icons.visibility,
                    color: Color(0xff143df4),
                  ),
                )
              : widget.postfixIcon != null
              ? Padding(
                  padding: EdgeInsets.only(right: 5),
                  child: Icon(widget.postfixIcon, color: Color(0xff143df4)),
                )
              : null,

          filled: true,
          fillColor: Colors.white,

          contentPadding: EdgeInsets.symmetric(horizontal: 30, vertical: 18),

          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(40),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),

          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(40),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),

          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(40),
            borderSide: BorderSide(color: Color(0xFF143DF4), width: 1.5),
          ),
        ),
      ),
    );
  }
}
