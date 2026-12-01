import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/models.dart';
import '../api/session.dart';
import '../ui/components.dart';
import '../ui/forms.dart';
import '../ui/theme.dart';

enum _AuthMode { login, register, recover }

class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.session,
    required this.onToggleTheme,
  });

  final SessionController session;
  final VoidCallback onToggleTheme;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  final _code = TextEditingController();
  _AuthMode _mode = _AuthMode.login;
  Challenge? _challenge;
  Timer? _expiry;
  Object? _error;
  bool _busy = false;
  bool _hidePassword = true;
  bool _expired = false;

  @override
  void dispose() {
    _expiry?.cancel();
    for (final controller in [_name, _email, _password, _repeat, _code]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _changeMode(_AuthMode mode) {
    _expiry?.cancel();
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _challenge = null;
      _error = null;
      _expired = false;
      _hidePassword = true;
      _code.clear();
      _password.clear();
      _repeat.clear();
    });
  }

  Future<void> _submit() async {
    if (_busy || _expired || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final challenge = _challenge;
      if (challenge != null) {
        if (_mode == _AuthMode.recover) {
          await widget.session.resetPassword(
            challenge,
            _code.text,
            _password.text,
          );
          if (!mounted) return;
          _changeMode(_AuthMode.login);
          showMessage(context, 'Senha atualizada. Entre com a nova senha.');
        } else {
          await widget.session.verify(challenge, _code.text);
        }
        return;
      }
      final email = _email.text.trim();
      final next = await switch (_mode) {
        _AuthMode.login => widget.session.login(email, _password.text),
        _AuthMode.register => widget.session.register(
          _name.text.trim(),
          email,
          _password.text,
        ),
        _AuthMode.recover => widget.session.forgotPassword(email),
      };
      if (!mounted) return;
      final remaining = next.expiresAt.difference(DateTime.now());
      setState(() {
        _password.clear();
        _hidePassword = true;
        _challenge = next;
        _expired = remaining <= Duration.zero;
      });
      _expiry = Timer(remaining, () {
        if (mounted) setState(() => _expired = true);
      });
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _validatePassword(String? value, {required bool isNew}) {
    if (value == null || value.trim().isEmpty) return 'Digite sua senha.';
    if (isNew && value.length < 8) return 'Use pelo menos 8 caracteres.';
    if (utf8.encode(value).length > 72) {
      return 'Use uma senha com até 72 bytes.';
    }
    return null;
  }

  Widget _passwordField({required bool isNew}) => TextFormField(
    key: ValueKey(isNew),
    controller: _password,
    obscureText: _hidePassword,
    autocorrect: false,
    enableSuggestions: false,
    autofillHints: [isNew ? AutofillHints.newPassword : AutofillHints.password],
    decoration: InputDecoration(
      labelText: _challenge != null ? 'Nova senha' : 'Senha',
      suffixIcon: IconButton(
        tooltip: _hidePassword ? 'Mostrar senha' : 'Ocultar senha',
        onPressed: () => setState(() => _hidePassword = !_hidePassword),
        icon: Icon(
          _hidePassword
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: (text) => _validatePassword(text, isNew: isNew),
    onFieldSubmitted: isNew ? null : (_) => _submit(),
  );

  @override
  Widget build(BuildContext context) {
    final challenge = _challenge;
    final isLogin = _mode == _AuthMode.login;
    final isReset = _mode == _AuthMode.recover;
    final isRegister = _mode == _AuthMode.register;
    final primary = challenge != null
        ? (isReset ? 'Alterar senha' : 'Confirmar código')
        : switch (_mode) {
            _AuthMode.login => 'Entrar',
            _AuthMode.register => 'Criar conta',
            _AuthMode.recover => 'Enviar código',
          };
    final title = challenge != null
        ? (isReset ? 'Defina uma nova senha' : 'Confira seu e-mail')
        : switch (_mode) {
            _AuthMode.login => 'Entre na sua conta',
            _AuthMode.register => 'Crie sua conta',
            _AuthMode.recover => 'Recupere sua senha',
          };
    return PopScope(
      canPop: isLogin && challenge == null && !_busy,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !_busy) _changeMode(_AuthMode.login);
      },
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;
              final form = AutofillGroup(
                child: Form(
                  key: _form,
                  child: IgnorePointer(
                    ignoring: _busy,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          title,
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          challenge != null
                              ? 'Digite o código de 6 dígitos enviado para ${challenge.email}.'
                              : isRegister
                              ? 'Confirme o cadastro com o código enviado por e-mail.'
                              : isReset
                              ? 'Enviaremos um código para o e-mail da sua conta.'
                              : 'Vamos confirmar seu acesso com um código por e-mail.',
                        ),
                        const SizedBox(height: 22),
                        if (challenge == null) ...[
                          if (isRegister) ...[
                            InputField(
                              label: 'Nome',
                              controller: _name,
                              required: true,
                              limit: 100,
                            ),
                            const SizedBox(height: 12),
                          ],
                          TextFormField(
                            controller: _email,
                            decoration: const InputDecoration(
                              labelText: 'E-mail',
                            ),
                            keyboardType: TextInputType.emailAddress,
                            autofillHints: const [AutofillHints.email],
                            autocorrect: false,
                            validator: (value) {
                              final email = nonEmpty(value);
                              if (email == null) return 'Informe seu e-mail.';
                              if (email.length > 254) {
                                return 'Use até 254 caracteres.';
                              }
                              return validateEmail(email);
                            },
                          ),
                          if (!isReset) ...[
                            const SizedBox(height: 12),
                            _passwordField(isNew: isRegister),
                          ],
                          if (isLogin)
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed: () => _changeMode(_AuthMode.recover),
                                child: const Text('Esqueci minha senha'),
                              ),
                            ),
                        ] else ...[
                          TextFormField(
                            controller: _code,
                            decoration: const InputDecoration(
                              labelText: 'Código de confirmação',
                              hintText: '000000',
                            ),
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            validator: (value) => value?.length == 6
                                ? null
                                : 'Digite os 6 dígitos.',
                            onFieldSubmitted: isReset ? null : (_) => _submit(),
                          ),
                          if (isReset) ...[
                            const SizedBox(height: 12),
                            _passwordField(isNew: true),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _repeat,
                              obscureText: _hidePassword,
                              decoration: const InputDecoration(
                                labelText: 'Confirme a nova senha',
                              ),
                              validator: (value) => value == _password.text
                                  ? null
                                  : 'As senhas precisam ser iguais.',
                              onFieldSubmitted: (_) => _submit(),
                            ),
                          ],
                          if (_expired)
                            const Padding(
                              padding: EdgeInsets.only(top: 12),
                              child: Text(
                                'O código expirou. Solicite um novo.',
                              ),
                            ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          FailureNotice(error: _error!),
                        ],
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _busy || _expired ? null : _submit,
                          child: Text(_busy ? 'Aguarde…' : primary),
                        ),
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => _changeMode(
                                  challenge != null
                                      ? (isReset
                                            ? _AuthMode.recover
                                            : _AuthMode.login)
                                      : isLogin
                                      ? _AuthMode.register
                                      : _AuthMode.login,
                                ),
                          child: Text(
                            challenge != null
                                ? 'Solicitar outro código'
                                : isLogin
                                ? 'Criar uma conta'
                                : 'Voltar para entrar',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
              final brand = _AuthBrand(
                compact: challenge != null || !isLogin,
                onToggleTheme: widget.onToggleTheme,
              );
              return Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 920 : 460),
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      if (wide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: brand),
                            const SizedBox(width: 40),
                            Expanded(child: form),
                          ],
                        )
                      else ...[
                        brand,
                        const SizedBox(height: 22),
                        form,
                      ],
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _AuthBrand extends StatelessWidget {
  const _AuthBrand({required this.compact, required this.onToggleTheme});

  final bool compact;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: EdgeInsets.all(compact ? 12 : 17),
      decoration: BoxDecoration(
        color: brandPetrol,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const BrandMark(size: 44),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Prumo',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: brandPaper,
                  ),
                ),
              ),
              ThemeToggleButton(
                onPressed: onToggleTheme,
                foregroundColor: brandPaper,
              ),
            ],
          ),
          if (!compact)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 6, 5),
              child: Text(
                'Da vaga ao currículo certo.',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: brandLime,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
