import 'dart:math' as math;

import 'package:flutter/material.dart';

class SignInScreen extends StatefulWidget {
  const SignInScreen({
    super.key,
    required this.school,
    required this.logo,
    required this.formKey,
    required this.username,
    required this.password,
    required this.busy,
    required this.message,
    required this.onSubmit,
  });

  final String school;
  final Uri? logo;
  final GlobalKey<FormState> formKey;
  final TextEditingController username;
  final TextEditingController password;
  final bool busy;
  final String? message;
  final VoidCallback onSubmit;

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  bool _showPassword = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final fallbackLogo = Icon(Icons.school_outlined, color: colors.primary);
    final logo = widget.logo;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, bounds) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: math.max(0, bounds.maxHeight - 48),
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.primaryContainer,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: SizedBox.square(
                              dimension: 52,
                              child: Padding(
                                padding: const EdgeInsets.all(9),
                                child: logo == null
                                    ? fallbackLogo
                                    : Image.network(
                                        logo.toString(),
                                        fit: BoxFit.contain,
                                        errorBuilder: (_, _, _) => fallbackLogo,
                                      ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Sistem Pengelolaan Layanan dan Infrastruktur IT',
                                  style: theme.textTheme.titleMedium,
                                ),
                                Text(
                                  widget.school,
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Form(
                            key: widget.formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: Text(
                                    'Masuk ke akun',
                                    style: theme.textTheme.headlineSmall,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Gunakan akun sekolah untuk mengakses layanan laboratorium.',
                                  style: TextStyle(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                TextFormField(
                                  controller: widget.username,
                                  enabled: !widget.busy,
                                  textInputAction: TextInputAction.next,
                                  autocorrect: false,
                                  decoration: const InputDecoration(
                                    labelText: 'Nama pengguna',
                                    prefixIcon: Icon(Icons.person_outline),
                                  ),
                                  validator: (value) =>
                                      (value ?? '').trim().isEmpty
                                      ? 'Nama pengguna wajib diisi.'
                                      : null,
                                ),
                                const SizedBox(height: 12),
                                TextFormField(
                                  controller: widget.password,
                                  enabled: !widget.busy,
                                  obscureText: !_showPassword,
                                  autocorrect: false,
                                  enableSuggestions: false,
                                  textInputAction: TextInputAction.done,
                                  onFieldSubmitted: (_) => widget.onSubmit(),
                                  decoration: InputDecoration(
                                    labelText: 'Kata sandi',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      tooltip: _showPassword
                                          ? 'Sembunyikan kata sandi'
                                          : 'Tampilkan kata sandi',
                                      onPressed: widget.busy
                                          ? null
                                          : () => setState(
                                              () => _showPassword =
                                                  !_showPassword,
                                            ),
                                      icon: Icon(
                                        _showPassword
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (value) => (value ?? '').isEmpty
                                      ? 'Kata sandi wajib diisi.'
                                      : null,
                                ),
                                if (widget.message case final message?) ...[
                                  const SizedBox(height: 12),
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      message,
                                      style: TextStyle(color: colors.error),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: widget.busy
                                      ? null
                                      : widget.onSubmit,
                                  child: Text(
                                    widget.busy ? 'Memproses...' : 'Masuk',
                                  ),
                                ),
                              ],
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
        ),
      ),
    );
  }
}
