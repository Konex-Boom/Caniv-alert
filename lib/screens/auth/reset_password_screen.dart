import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../services/supabase_service.dart';

class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key});
  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_password.text.length < 8 || _password.text != _confirm.text) {
      setState(
        () => _error =
            'Saisissez deux mots de passe identiques d’au moins 8 caractères.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final sb = SupabaseService.instance.client;
      if (sb == null || sb.auth.currentSession == null)
        throw StateError('Session expirée');
      await sb.auth.updateUser(UserAttributes(password: _password.text));
      SupabaseService.instance.passwordRecoveryPending = false;
      await sb.auth.signOut(scope: SignOutScope.local);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Mot de passe modifié. Connectez-vous avec votre nouveau mot de passe.',
          ),
        ),
      );
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Impossible de modifier le mot de passe. Demandez un nouveau lien.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Nouveau mot de passe')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Nouveau mot de passe',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _confirm,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmer le mot de passe',
              ),
            ),
            if (_error != null)
              Padding(padding: const EdgeInsets.all(12), child: Text(_error!)),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(
                _busy ? 'Enregistrement…' : 'Modifier le mot de passe',
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
