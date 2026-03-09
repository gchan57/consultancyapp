import 'package:flutter/material.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _carCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _carCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      final name = _nameCtrl.text.trim();
      final car = _carCtrl.text.trim();
      Navigator.of(
        context,
      ).pushReplacementNamed('/home', arguments: {'name': name, 'car': car});
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 40),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // ── Brand header ────────────────────────────────────
                  Text(
                    "Garage Sense",
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.5,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "by CAG Auto Garage",
                    style: textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 48),

                  // ── Name field ──────────────────────────────────────
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _label(context, "Your Name"),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDecor(
                      cs,
                      hint: "e.g. Ravi Kumar",
                      icon: Icons.person_outline_rounded,
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? "Please enter your name"
                        : null,
                  ),
                  const SizedBox(height: 20),

                  // ── Car name field ──────────────────────────────────
                  Align(
                    alignment: Alignment.centerLeft,
                    child: _label(context, "Car Name / Model"),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _carCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDecor(
                      cs,
                      hint: "e.g. Swift Dzire",
                      icon: Icons.directions_car_outlined,
                    ),
                    validator: (v) => v == null || v.trim().isEmpty
                        ? "Please enter car name"
                        : null,
                  ),

                  const SizedBox(height: 36),

                  // ── Submit button ───────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submit,
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text(
                        "Get Started",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(BuildContext context, String text) {
    return Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface,
      ),
    );
  }

  InputDecoration _inputDecor(
    ColorScheme cs, {
    required String hint,
    required IconData icon,
  }) {
    final isDark = cs.brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, size: 20, color: cs.onSurfaceVariant),
      filled: true,
      fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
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
        borderSide: BorderSide(color: cs.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: cs.error, width: 1.5),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    );
  }
}
