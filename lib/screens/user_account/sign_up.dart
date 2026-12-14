import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../utils/validators.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key, this.isGuestUpgrade = false});

  final bool isGuestUpgrade;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final nicknameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool _hidePassword = true;
  bool _hideConfirmPassword = true;

  @override
  void dispose() {
    nicknameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = context.read<AuthViewModel>();
    if (auth.isLoading || !_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final email = emailController.text.trim();
    final password = passwordController.text;
    final success = widget.isGuestUpgrade
        ? await auth.upgradeGuestAccount(
            nickname: nicknameController.text.trim(),
            email: email,
            password: password,
          )
        : await auth.register(
            nickname: nicknameController.text.trim(),
            email: email,
            password: password,
          );

    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;

    if (success && widget.isGuestUpgrade) {
      Navigator.pop(context, true);
      return;
    }

    final message = auth.errorMessage;
    if (!success && message != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthViewModel>().isLoading;
    final isGuestUpgrade = widget.isGuestUpgrade;
    final theme = Theme.of(context);
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
    );

    final screen = Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isGuestUpgrade
                            ? 'Upgrade Your Account'
                            : 'Create Account',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isGuestUpgrade
                            ? 'Keep your existing progress'
                            : 'Join Quiz Arena',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: nicknameController,
                        validator: validateNickname,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Nickname',
                          helperText: '3–15 characters',
                          border: fieldBorder,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: emailController,
                        validator: validateEmail,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          border: fieldBorder,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: passwordController,
                        validator: validatePassword,
                        obscureText: _hidePassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: 'Password',
                          border: fieldBorder,
                          suffixIcon: IconButton(
                            tooltip: _hidePassword
                                ? 'Show password'
                                : 'Hide password',
                            icon: Icon(
                              _hidePassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(() => _hidePassword = !_hidePassword);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: confirmPasswordController,
                        validator: (value) => validateConfirmPassword(
                          value,
                          passwordController.text,
                        ),
                        obscureText: _hideConfirmPassword,
                        autocorrect: false,
                        enableSuggestions: false,
                        decoration: InputDecoration(
                          labelText: 'Confirm Password',
                          border: fieldBorder,
                          suffixIcon: IconButton(
                            tooltip: _hideConfirmPassword
                                ? 'Show confirm password'
                                : 'Hide confirm password',
                            icon: Icon(
                              _hideConfirmPassword
                                  ? Icons.visibility
                                  : Icons.visibility_off,
                            ),
                            onPressed: () {
                              setState(
                                () => _hideConfirmPassword =
                                    !_hideConfirmPassword,
                              );
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: isLoading ? null : _submit,
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: isLoading
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  semanticsLabel: isGuestUpgrade
                                      ? 'Upgrading account'
                                      : 'Creating account',
                                ),
                              )
                            : Text(
                                isGuestUpgrade
                                    ? 'Upgrade Account'
                                    : 'Create Account',
                              ),
                      ),
                      TextButton(
                        onPressed: isGuestUpgrade && isLoading
                            ? null
                            : () => Navigator.pop(context),
                        child: Text(
                          isGuestUpgrade ? 'Cancel' : 'Back to Login',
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
    return PopScope(canPop: !isGuestUpgrade || !isLoading, child: screen);
  }
}
