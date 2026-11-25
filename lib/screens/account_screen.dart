import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../api/client.dart';
import '../api/models.dart';
import '../ui/android_actions.dart';
import '../ui/components.dart';
import '../ui/forms.dart';
import '../ui/theme.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.api});

  final CandidateApi api;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  late Future<Account> _account = widget.api.account();
  bool _busy = false;

  void _reload() => setState(() => _account = widget.api.account());

  Future<void> _manageKey({bool rotate = false, bool revoke = false}) async {
    if (_busy) return;
    if (rotate || revoke) {
      final confirmed = await confirmAction(
        context,
        title: rotate ? 'Rotacionar a API Key?' : 'Revogar a API Key?',
        description:
            'A chave atual deixará de iniciar novas sessões da integração.',
        action: rotate ? 'Rotacionar chave' : 'Revogar chave',
      );
      if (!confirmed || !mounted || _busy) return;
    }
    setState(() => _busy = true);
    try {
      if (revoke) {
        await widget.api.revokeKey();
        if (mounted) showMessage(context, 'API Key revogada.');
      } else {
        final key = await widget.api.issueKey(rotate: rotate);
        if (mounted) {
          await showDialog<void>(
            context: context,
            useRootNavigator: false,
            barrierDismissible: false,
            builder: (_) => _NewKeyDialog(secret: key),
          );
        }
      }
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    if (_busy) return;
    final confirmed = await confirmAction(
      context,
      title: 'Sair da conta?',
      description: 'Você precisará entrar novamente para acessar seus dados.',
      action: 'Sair da conta',
    );
    if (!mounted || !confirmed || _busy) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.api.session.logout();
    } catch (_) {
      if (mounted && messenger.mounted) {
        showMessage(
          context,
          'Sessão local encerrada. O servidor não confirmou a revogação.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ContentScroll(
    children: [
      const PageHeading(title: 'Conta'),
      const SizedBox(height: 16),
      FutureBuilder<Account>(
        future: _account,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Loading();
          }
          if (snapshot.hasError) {
            return FailureNotice(error: snapshot.error!, onRetry: _reload);
          }
          final account = snapshot.requireData;
          return SurfaceTile(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const BrandMark(size: 44),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        account.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(account.email),
                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () async {
                                final saved = await openPage<bool>(
                                  context,
                                  _EditName(
                                    api: widget.api,
                                    name: account.name,
                                  ),
                                );
                                if (saved == true && mounted) _reload();
                              },
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        label: const Text('Editar nome'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
      const SizedBox(height: 20),
      const SectionTitle('Integração'),
      const Text(
        'A API Key permite conectar o modelo à sua conta. Só uma chave fica ativa por vez.',
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          FilledButton.icon(
            onPressed: _busy ? null : () => _manageKey(),
            icon: const Icon(Icons.key),
            label: const Text('Criar API Key'),
          ),
          OutlinedButton(
            onPressed: _busy ? null : () => _manageKey(rotate: true),
            child: const Text('Rotacionar'),
          ),
          TextButton(
            onPressed: _busy ? null : () => _manageKey(revoke: true),
            child: const Text('Revogar'),
          ),
        ],
      ),
      if (_busy) const Loading(label: 'Operação em andamento'),
      const SizedBox(height: 20),
      const Divider(),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _busy ? null : _logout,
          icon: const Icon(Icons.logout),
          label: const Text('Sair da conta'),
        ),
      ),
    ],
  );
}

class _EditName extends StatefulWidget {
  const _EditName({required this.api, required this.name});

  final CandidateApi api;
  final String name;

  @override
  State<_EditName> createState() => _EditNameState();
}

class _EditNameState extends State<_EditName> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditorPage(
    title: 'Editar nome',
    onSave: () => widget.api.updateAccount(_name.text.trim()),
    fields: [
      InputField(label: 'Nome', controller: _name, required: true, limit: 100),
    ],
  );
}

class _NewKeyDialog extends StatefulWidget {
  const _NewKeyDialog({required this.secret});

  final String secret;

  @override
  State<_NewKeyDialog> createState() => _NewKeyDialogState();
}

class _NewKeyDialogState extends State<_NewKeyDialog> {
  String? _status;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Sua API Key'),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text('Copie e guarde a chave. Ela só é exibida nesta tela.'),
        const SizedBox(height: 14),
        Text(widget.secret, style: const TextStyle(fontFamily: 'monospace')),
        if (_status != null) ...[
          const SizedBox(height: 10),
          Semantics(liveRegion: true, child: Text(_status!)),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Concluir'),
      ),
      FilledButton.icon(
        onPressed: () async {
          try {
            await copySecret(widget.secret);
            if (mounted) setState(() => _status = 'Chave copiada.');
          } catch (_) {
            if (mounted) {
              setState(
                () => _status = 'Não foi possível copiar. Tente novamente.',
              );
            }
          }
        },
        icon: const Icon(Icons.copy),
        label: const Text('Copiar chave'),
      ),
    ],
  );
}
