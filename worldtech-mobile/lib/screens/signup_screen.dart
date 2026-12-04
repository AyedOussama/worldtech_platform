import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../data/mobile_models.dart';
import '../session_scope.dart';
import '../theme/app_colors.dart';
import '../widgets/app_text_field.dart';
import '../widgets/auth_shell.dart';
import '../widgets/primary_button.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  static const String route = '/signup';

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _accepted = true;
  bool _busy = false;
  String? _errorMessage;

  late final TapGestureRecognizer _termsRecognizer;
  late final TapGestureRecognizer _privacyRecognizer;

  @override
  void initState() {
    super.initState();
    _termsRecognizer = TapGestureRecognizer()
      ..onTap = () => _comingSoon("Les conditions d'utilisation");
    _privacyRecognizer = TapGestureRecognizer()
      ..onTap = () => _comingSoon('La politique de confidentialité');
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    _termsRecognizer.dispose();
    _privacyRecognizer.dispose();
    super.dispose();
  }

  void _comingSoon(String feature) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('$feature bientôt disponible.')));
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!_accepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Veuillez accepter les conditions d'utilisation."),
        ),
      );
      return;
    }

    setState(() {
      _busy = true;
      _errorMessage = null;
    });

    try {
      await SessionScope.of(context).registerTechnician(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Demande enregistrée'),
          content: const Text(
            'Consultez votre boîte e-mail pour vérifier votre adresse. '
            'WorldTech validera ensuite votre compte technicien.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Se connecter'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(LoginScreen.route);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _errorMessage = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _errorMessage =
            'Inscription impossible. Réessayez dans un instant.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthShell(
      eyebrow: 'INSCRIPTION TECHNICIEN',
      title: 'Créer mon compte',
      subtitle:
          'Quelques informations suffisent pour rejoindre le réseau '
          'WorldTech. Votre dossier sera vérifié avant activation.',
      brandTitle: 'Rejoignez le réseau\ndes techniciens WorldTech.',
      brandSubtitle:
          'Choisissez les missions qui vous correspondent et développez '
          'votre activité avec des interventions vérifiées.',
      onBack: () => Navigator.of(context).maybePop(),
      footer: _SignupFooter(
        onLogin: () =>
            Navigator.of(context).pushReplacementNamed(LoginScreen.route),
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
                hint: '15 caractères minimum',
                icon: Icons.lock_outline_rounded,
                obscure: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !_busy,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez saisir un mot de passe';
                  }
                  if (value.length < 15) {
                    return 'Le mot de passe doit contenir au moins 15 caractères';
                  }
                  if (value.length > 128) {
                    return 'Le mot de passe ne peut pas dépasser 128 caractères';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 7),
              const _PasswordHint(),
              const SizedBox(height: 13),
              const AuthFieldLabel(label: 'Confirmer le mot de passe'),
              const SizedBox(height: 8),
              AppTextField(
                controller: _confirmController,
                hint: 'Répétez votre mot de passe',
                icon: Icons.lock_outline_rounded,
                obscure: true,
                textInputAction: TextInputAction.done,
                enabled: !_busy,
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez confirmer votre mot de passe';
                  }
                  if (value != _passwordController.text) {
                    return 'Les mots de passe ne correspondent pas';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: Checkbox(
                      value: _accepted,
                      onChanged: (value) =>
                          setState(() => _accepted = value ?? false),
                      activeColor: AppColors.blue,
                      side: const BorderSide(
                        color: AppColors.border,
                        width: 1.4,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5),
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        style: TextStyle(
                          fontFamily: 'Poppins',
                          fontSize: 11,
                          height: 1.55,
                          color: AppColors.muted.withValues(alpha: 0.95),
                        ),
                        children: [
                          const TextSpan(text: "J'accepte les "),
                          TextSpan(
                            text: "Conditions d'utilisation",
                            recognizer: _termsRecognizer,
                            style: const TextStyle(
                              color: AppColors.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const TextSpan(text: ' et la '),
                          TextSpan(
                            text: 'Politique de confidentialité',
                            recognizer: _privacyRecognizer,
                            style: const TextStyle(
                              color: AppColors.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const TextSpan(text: ' de WorldTech.'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_errorMessage != null) ...[
                AuthInlineError(message: _errorMessage!),
                const SizedBox(height: 14),
              ],
              PrimaryButton(
                label: _busy ? 'Envoi…' : 'Créer mon compte',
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

class _PasswordHint extends StatelessWidget {
  const _PasswordHint();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 13,
          color: AppColors.muted,
        ),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            'Utilisez une phrase de passe longue et unique.',
            style: TextStyle(
              fontSize: 10.5,
              color: AppColors.muted.withValues(alpha: 0.9),
            ),
          ),
        ),
      ],
    );
  }
}

class _SignupFooter extends StatelessWidget {
  const _SignupFooter({required this.onLogin});

  final VoidCallback onLogin;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Déjà inscrit ?',
          style: TextStyle(
            fontSize: 12.5,
            color: AppColors.muted.withValues(alpha: 0.95),
          ),
        ),
        TextButton(
          onPressed: onLogin,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: const Text(
            'Se connecter',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppColors.blue,
            ),
          ),
        ),
      ],
    );
  }
}
