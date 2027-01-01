import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../utils/app_colors.dart';
import '../utils/app_styles.dart';
import '../widgets/auth_components.dart';
import 'forgot_password_screen.dart';
import 'home_screen.dart';
import 'sign_up_screen.dart';

/// Authentication entry screen where returning users sign in with email and password.
class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    this.onSignUpTap,
    this.onForgotPasswordTap,
    this.onLoginSuccess,
  });

  final VoidCallback? onSignUpTap;
  final VoidCallback? onForgotPasswordTap;
  final VoidCallback? onLoginSuccess;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _handleSignUpTap() {
    if (widget.onSignUpTap != null) {
      widget.onSignUpTap!();
      return;
    }
    // Use `push` instead of `pushReplacement` so AuthGate remains at route.isFirst.
    Navigator.of(context).push(authFadeRoute(const SignUpScreen()));
  }

  void _handleForgotPasswordTap() {
    if (widget.onForgotPasswordTap != null) {
      widget.onForgotPasswordTap!();
      return;
    }
    Navigator.of(context).push(authFadeRoute(const ForgotPasswordScreen()));
  }

  Future<void> _submitLogin() async {
    FocusScope.of(context).unfocus();
    setState(() => _errorMessage = null);

    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    if (widget.onLoginSuccess != null) {
      widget.onLoginSuccess!();
      return;
    }

    // Read AuthProvider as nullable so isolated widget tests without Provider
    // can still exercise the UI flow.
    final AuthProvider? auth = context.read<AuthProvider?>();
    if (auth == null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const HomeScreen()),
        (Route<dynamic> route) => false,
      );
      return;
    }

    final bool ok = await auth.signIn(
      email: _emailController.text.trim(),
      password: _passwordController.text,
    );

    // Guard against using `context` if the screen was disposed while awaiting Firebase.
    if (!mounted) return;

    if (ok) {
      // Collapse any pushed auth screens so the root AuthGate (Home) is shown.
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((Route<dynamic> route) => route.isFirst);
      }
      return;
    }

    setState(() {
      _errorMessage = auth.errorMessage ?? 'Could not sign in. Please try again.';
    });
  }

  @override
  Widget build(BuildContext context) {
    // Only rebuild this screen when `isBusy` changes.
    final bool isBusy = context.select<AuthProvider?, bool>(
      (AuthProvider? auth) => auth?.isBusy ?? false,
    );

    return AuthScreenShell(
      formKey: _formKey,
      title: 'Login to CineDeb',
      subtitle: 'Structured cinema criticism & verified film chambers',
      children: <Widget>[
        AuthModeSwitch(
          selectedMode: AuthMode.login,
          onModeSelected: (AuthMode mode) {
            if (!isBusy && mode == AuthMode.signUp) {
              _handleSignUpTap();
            }
          },
        ),
        const SizedBox(height: AppSpacing.l),

        // Email Address field
        const AuthFieldHeader(label: 'Email Address*'),
        const SizedBox(height: AppSpacing.s),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          autocorrect: false,
          enabled: !isBusy,
          style: AppText.body,
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.email_outlined),
            hintText: 'Enter your email',
          ),
          validator: (String? value) {
            final String trimmed = value?.trim() ?? '';
            if (trimmed.isEmpty) {
              return 'Please enter your email address';
            }
            if (!trimmed.contains('@') || !trimmed.contains('.')) {
              return 'Please enter a valid email address';
            }
            return null;
          },
        ),
        const SizedBox(height: AppSpacing.m),

        // Password field + Forgot Password link
        AuthFieldHeader(
          label: 'Password*',
          trailing: TextButton(
            onPressed: isBusy ? null : _handleForgotPasswordTap,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Forgot Password?',
              style: AppText.caption.copyWith(
                color: AppColors.red,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.s),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textInputAction: TextInputAction.done,
          enabled: !isBusy,
          onFieldSubmitted: (_) {
            if (!isBusy) _submitLogin();
          },
          style: AppText.body,
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.lock_outline),
            hintText: 'Enter your password',
            suffixIcon: IconButton(
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              tooltip: _obscurePassword ? 'Show password' : 'Hide password',
              icon: Icon(
                _obscurePassword
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
          ),
          validator: (String? value) {
            if (value == null || value.isEmpty) {
              return 'Please enter your password';
            }
            return null;
          },
        ),
        if (_errorMessage != null) ...<Widget>[
          const SizedBox(height: AppSpacing.m),
          AuthErrorBanner(message: _errorMessage!),
        ],
        const SizedBox(height: AppSpacing.l),

        // Primary Login CTA
        ElevatedButton(
          onPressed: isBusy ? null : _submitLogin,
          child: isBusy
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.white,
                  ),
                )
              : const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Text('Login'),
                    SizedBox(width: AppSpacing.s),
                    Icon(Icons.arrow_forward_rounded, size: 18),
                  ],
                ),
        ),
        const SizedBox(height: AppSpacing.l),

        // Create an account prompt
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.xs,
          children: <Widget>[
            const Text(
              'New to CineDeb?',
              style: AppText.bodySecondary,
            ),
            TextButton(
              onPressed: isBusy ? null : _handleSignUpTap,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text('Create an account'),
                  SizedBox(width: AppSpacing.xs),
                  Icon(Icons.chevron_right_rounded, size: 18),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
