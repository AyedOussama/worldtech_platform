import 'package:material_ui/material_ui.dart';

import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_shell.dart';
import '../widgets/illustrations.dart';
import '../widgets/primary_button.dart';
import 'missions_screen.dart';
import 'signup_screen.dart';
import 'technician_profile_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  static const String route = '/login';

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _busy = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      final session = SessionScope.of(context);
      await session.login(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        session.canDiscover
            ? MissionsScreen.route
            : TechnicianProfileScreen.route,
      );
    } on SessionExpiredException {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Votre session a expiré. Reconnectez-vous.';
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = switch (error.statusCode) {
          401 => 'E-mail ou mot de passe incorrect.',
          403 => "Ce compte n'a pas accès à l'application technicien.",
          _ => error.message,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Connexion impossible. Réessayez dans un instant.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _comingSoon(String feature) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$feature bientôt disponible.')));
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      eyebrow: 'CONNEXION SÉCURISÉE',
      title: 'Connexion',
      subtitle:
          'Bon retour parmi nous. Retrouvez vos missions, votre statut et '
          'les interventions proches de vous.',
      footer: _LoginFooter(
        onGoogle: () => _comingSoon('La connexion Google'),
        onSignup: () =>
            Navigator.of(context).pushReplacementNamed(SignupScreen.route),
      ),
      child: AutofillGroup(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthFieldLabel(label: 'Adresse e-mail'),
              const SizedBox(height: 8),
              AppTextField(
                controller: _emailController,
                hint: 'vous@exemple.fr',
                icon: Icons.mail_outline_rounded,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                enabled: !_busy,
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Veuillez saisir votre adresse e-mail';
                  }
                  final regex = RegExp(r'^[\w.\-]+@[\w\-]+\.[\w.\-]+$');
                  if (!regex.hasMatch(value.trim())) {
                    return 'Adresse e-mail invalide';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              const AuthFieldLabel(label: 'Mot de passe'),
              const SizedBox(height: 8),
              AppTextField(
                controller: _passwordController,
                hint: 'Votre mot de passe',
                icon: Icons.lock_outline_rounded,
                obscure: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                enabled: !_busy,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez saisir votre mot de passe';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      _comingSoon('La réinitialisation du mot de passe'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    'Mot de passe oublié ?',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.blue,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (_errorMessage != null) ...[
                AuthInlineError(message: _errorMessage!),
                const SizedBox(height: 14),
              ],
              PrimaryButton(
                label: _busy ? 'Connexion…' : 'Se connecter',
                icon: _busy
                    ? Icons.hourglass_top_rounded
                    : Icons.arrow_forward_rounded,
                onPressed: _busy ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoginFooter extends StatelessWidget {
  const _LoginFooter({required this.onGoogle, required this.onSignup});

  final VoidCallback onGoogle;
  final VoidCallback onSignup;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider(color: AppColors.border)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                'ou',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.muted.withValues(alpha: 0.9),
                ),
              ),
            ),
            const Expanded(child: Divider(color: AppColors.border)),
          ],
        ),
        const SizedBox(height: 18),
        _GoogleButton(onPressed: onGoogle),
        const SizedBox(height: 22),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Nouveau sur WorldTech ?',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.muted.withValues(alpha: 0.95),
              ),
            ),
            TextButton(
              onPressed: onSignup,
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: const Text(
                'Créer mon compte',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.blue,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(16);
    return Container(
      height: 54,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: radius,
        border: Border.all(color: AppColors.border, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: AppColors.navy.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onPressed,
          borderRadius: radius,
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GoogleLogo(size: 19),
              SizedBox(width: 11),
              Flexible(
                child: Text(
                  'Continuer avec Google',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
