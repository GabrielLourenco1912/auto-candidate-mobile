import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../api/client.dart';
import '../api/models.dart';
import '../ui/android_actions.dart';
import '../ui/components.dart';
import '../ui/forms.dart';
import '../ui/paged_feed.dart';
import 'profile_screen.dart';

class ResumesScreen extends StatelessWidget {
  const ResumesScreen({
    super.key,
    required this.api,
    required this.showProfile,
  });

  final CandidateApi api;
  final VoidCallback showProfile;

  @override
  Widget build(BuildContext context) =>
      _ResumeFeed(api: api, showProfile: showProfile);
}

class ResumePicker extends StatelessWidget {
  const ResumePicker({super.key, required this.api});

  final CandidateApi api;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Currículo indicado')),
    body: _ResumeFeed(api: api, picking: true),
  );
}

class _ResumeFeed extends StatefulWidget {
  const _ResumeFeed({
    required this.api,
    this.picking = false,
    this.showProfile,
  });

  final CandidateApi api;
  final bool picking;
  final VoidCallback? showProfile;

  @override
  State<_ResumeFeed> createState() => _ResumeFeedState();
}

class _ResumeFeedState extends State<_ResumeFeed> {
  late final _feed = PagedFeedController<Resume>(widget.api.resumes);

  @override
  void initState() {
    super.initState();
    _feed.refresh();
  }

  @override
  void dispose() {
    _feed.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    final saved = await openPage<bool>(context, _NewResume(api: widget.api));
    if (saved == true && mounted) {
      showMessage(context, 'Currículo salvo.');
      await _feed.refresh();
    }
  }

  Future<void> _open(Resume resume) async {
    if (widget.picking) {
      Navigator.of(context).pop(resume);
      return;
    }
    await openPage<void>(
      context,
      ResumeDetails(api: widget.api, id: resume.id),
    );
    if (mounted) await _feed.refresh();
  }

  @override
  Widget build(BuildContext context) => PagedFeed<Resume>(
    controller: _feed,
    columns: !widget.picking,
    header: (_) => widget.picking
        ? OutlinedButton.icon(
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: const Text('Enviar currículo'),
          )
        : PageHeading(
            title: 'Currículos',
            description: 'PDFs salvos para suas candidaturas',
            action: FilledButton.icon(
              onPressed: _create,
              icon: const Icon(Icons.add),
              label: const Text('Enviar currículo'),
            ),
          ),
    empty: Notice(
      icon: Icons.description_outlined,
      title: 'Nenhum currículo salvo',
      description: 'Anexe um PDF pronto para usar em uma vaga.',
      action: widget.showProfile == null
          ? null
          : TextButton(
              onPressed: widget.showProfile,
              child: const Text('Ver perfil'),
            ),
    ),
    itemBuilder: (context, resume, _) => SurfaceTile(
      onTap: () => _open(resume),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.picture_as_pdf_outlined,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  resume.objective,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  resume.fileName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Text(
                  'Criado em ${formatDate(context, resume.createdAt.toLocal())}',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    ),
  );
}

class _NewResume extends StatelessWidget {
  const _NewResume({required this.api});

  final CandidateApi api;

  @override
  Widget build(BuildContext context) => ResourceScreen<Profile?>(
    title: 'Enviar currículo',
    load: api.profile,
    wrapLoaded: false,
    builder: (context, profile, reload) => profile != null
        ? _ResumeEditor(api: api)
        : Scaffold(
            appBar: AppBar(title: const Text('Enviar currículo')),
            body: ContentScroll(
              children: [
                Notice(
                  icon: Icons.badge_outlined,
                  title: 'Crie o perfil para enviar um currículo',
                  action: FilledButton(
                    onPressed: () async {
                      final result = await openPage<bool>(
                        context,
                        ProfileEditor(api: api),
                      );
                      if (result == true && context.mounted) reload();
                    },
                    child: const Text('Criar perfil'),
                  ),
                ),
              ],
            ),
          ),
  );
}

class ResumeDetails extends StatelessWidget {
  const ResumeDetails({super.key, required this.api, required this.id});

  final CandidateApi api;
  final String id;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: 'Excluir currículo?',
      description:
          'O PDF será removido. Se alguma vaga indicar este currículo, troque a indicação antes de excluir.',
      action: 'Excluir currículo',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await api.deleteResume(id);
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) => ResourceScreen<Resume>(
    title: 'Currículo',
    load: () => api.resume(id),
    builder: (context, resume, reload) => ContentScroll(
      children: [
        PageHeading(
          title: resume.objective,
          description:
              'Criado em ${formatDate(context, resume.createdAt.toLocal())}',
        ),
        const SizedBox(height: 18),
        SurfaceTile(
          featured: true,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.picture_as_pdf_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  resume.fileName,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _PdfActions(api: api, resume: resume),
        const SizedBox(height: 16),
        const SectionTitle('Descrição'),
        SelectableText(resume.description),
        const SizedBox(height: 18),
        const Divider(),
        Wrap(
          spacing: 4,
          children: [
            TextButton.icon(
              onPressed: () async {
                final saved = await openPage<bool>(
                  context,
                  _ResumeEditor(api: api, resume: resume),
                );
                if (saved == true && context.mounted) reload();
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Editar currículo'),
            ),
            TextButton(
              onPressed: () => _delete(context),
              child: const Text('Excluir currículo'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _PdfActions extends StatefulWidget {
  const _PdfActions({required this.api, required this.resume});

  final CandidateApi api;
  final Resume resume;

  @override
  State<_PdfActions> createState() => _PdfActionsState();
}

class _PdfActionsState extends State<_PdfActions> {
  PdfAction? _working;

  Future<void> _action(PdfAction action) async {
    if (_working != null) return;
    setState(() => _working = action);
    try {
      final bytes = await widget.api.resumePdf(widget.resume.id);
      if (!mounted) return;
      final saved = await exportPdf(bytes, widget.resume.fileName, action);
      if (mounted && action == PdfAction.save && saved) {
        showMessage(context, 'PDF salvo.');
      }
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    } finally {
      if (mounted) setState(() => _working = null);
    }
  }

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      FilledButton.icon(
        onPressed: _working == null ? () => _action(PdfAction.open) : null,
        icon: const Icon(Icons.open_in_new),
        label: Text(_working == PdfAction.open ? 'Abrindo…' : 'Abrir PDF'),
      ),
      OutlinedButton.icon(
        onPressed: _working == null ? () => _action(PdfAction.save) : null,
        icon: const Icon(Icons.download_outlined),
        label: Text(_working == PdfAction.save ? 'Baixando…' : 'Baixar PDF'),
      ),
      TextButton.icon(
        onPressed: _working == null ? () => _action(PdfAction.share) : null,
        icon: const Icon(Icons.share_outlined),
        label: Text(
          _working == PdfAction.share ? 'Preparando…' : 'Compartilhar',
        ),
      ),
    ],
  );
}

class _ResumeEditor extends StatefulWidget {
  const _ResumeEditor({required this.api, this.resume});

  final CandidateApi api;
  final Resume? resume;

  @override
  State<_ResumeEditor> createState() => _ResumeEditorState();
}

class _ResumeEditorState extends State<_ResumeEditor> {
  late final _name = TextEditingController(text: widget.resume?.fileName);
  late final _objective = TextEditingController(text: widget.resume?.objective);
  late final _description = TextEditingController(
    text: widget.resume?.description,
  );
  PickedPdf? _pdf;
  Object? _pickError;
  bool _picking = false;

  @override
  void dispose() {
    for (final field in [_name, _objective, _description]) {
      field.dispose();
    }
    super.dispose();
  }

  String _withExtension(String name) =>
      name.toLowerCase().endsWith('.pdf') ? name : '$name.pdf';

  String? _validateName(String? name) {
    if (name == null) return null;
    if (RegExp(r'[/\\\x00-\x1f\x7f-\x9f]').hasMatch(name) ||
        name.toLowerCase() == '.pdf') {
      return 'Use um nome de arquivo válido.';
    }
    return _withExtension(name).length <= 255
        ? null
        : 'Use até 255 caracteres com a extensão .pdf.';
  }

  Future<void> _pick(FormFieldState<PickedPdf> field) async {
    if (_picking) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _picking = true;
      _pickError = null;
    });
    try {
      final file = await pickPdf();
      if (file == null || !mounted || !field.mounted) return;
      if (_name.text.trim().isEmpty || _name.text == _pdf?.name) {
        _name.text = file.name;
      }
      field.didChange(file);
      setState(() => _pdf = file);
    } catch (error) {
      if (mounted) setState(() => _pickError = error);
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() {
    if (_picking) {
      throw const ApiException('Aguarde a leitura do PDF.');
    }
    return widget.api.saveResume(
      {
        'nome_arquivo': _withExtension(_name.text.trim()),
        'objetivo': _objective.text.trim(),
        'descricao': _description.text.trim(),
      },
      id: widget.resume?.id,
      pdf: _pdf?.bytes,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.resume == null;
    return EditorPage(
      title: isNew ? 'Novo currículo' : 'Editar currículo',
      saveLabel: isNew ? 'Enviar currículo' : 'Salvar currículo',
      onSave: _save,
      fields: [
        FormField<PickedPdf>(
          initialValue: _pdf,
          validator: (file) =>
              isNew && file == null ? 'Selecione o arquivo PDF.' : null,
          builder: (field) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_pdf case final file?) ...[
                Text(file.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
              ],
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  OutlinedButton.icon(
                    onPressed: _picking ? null : () => _pick(field),
                    icon: const Icon(Icons.attach_file),
                    label: Text(
                      _picking
                          ? 'Lendo PDF…'
                          : _pdf != null
                          ? 'Trocar PDF'
                          : isNew
                          ? 'Selecionar PDF'
                          : 'Substituir PDF',
                    ),
                  ),
                  if (!isNew && _pdf != null)
                    TextButton(
                      onPressed: _picking
                          ? null
                          : () {
                              field.didChange(null);
                              setState(() {
                                _pdf = null;
                                _pickError = null;
                              });
                            },
                      child: const Text('Manter PDF atual'),
                    ),
                ],
              ),
              if (field.hasError)
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    field.errorText!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_pickError != null) ...[
                const SizedBox(height: 8),
                FailureNotice(error: _pickError!),
              ],
            ],
          ),
        ),
        InputField(
          label: 'Objetivo',
          controller: _objective,
          required: true,
          limit: 255,
          hint: 'Ex. Engenharia de software',
        ),
        InputField(
          label: 'Nome do arquivo',
          controller: _name,
          required: true,
          limit: 255,
          hint: 'curriculo.pdf',
          validator: _validateName,
        ),
        InputField(
          label: 'Descrição do currículo',
          controller: _description,
          required: true,
          limit: 12000,
          lines: 3,
        ),
      ],
    );
  }
}
