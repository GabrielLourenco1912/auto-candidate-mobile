import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/candidate_api.dart';
import '../api/client.dart';
import '../api/models.dart';
import '../ui/components.dart';
import '../ui/forms.dart';
import '../ui/paged_feed.dart';
import '../ui/theme.dart';
import 'resumes_screen.dart';

const _sourcePlatformLimit = 150;

class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key, required this.api, required this.showResumes});

  final CandidateApi api;
  final VoidCallback showResumes;

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  static final _toolbarButtonStyle = OutlinedButton.styleFrom(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  );

  Map<String, String> _filters = {};
  JobOrder _order = JobOrder.published;
  late final _feed = PagedFeedController<Job>(
    (page) => widget.api.jobs(page, _filters, order: _order),
  );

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

  void _apply(Map<String, String> filters) {
    setState(() => _filters = filters);
    _feed.refresh(clear: true);
  }

  void _sort(JobOrder order) {
    if (order == _order) return;
    setState(() => _order = order);
    _feed.refresh(clear: true);
  }

  Future<void> _newJob() async {
    final saved = await openPage<bool>(context, JobEditor(api: widget.api));
    if (saved == true && mounted) {
      showMessage(context, 'Vagas salvas.');
      await _feed.refresh();
    }
  }

  Future<void> _openJob(Job job) async {
    await openPage<void>(context, JobDetails(api: widget.api, id: job.id));
    if (mounted) await _feed.refresh();
  }

  @override
  Widget build(BuildContext context) => PagedFeed<Job>(
    controller: _feed,
    columns: true,
    header: (total) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeading(
          title: 'Vagas',
          description: [
            if (total != null) total == 1 ? '1 vaga salva' : '$total vagas',
            _order.label,
          ].join(' · '),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.icon(
              onPressed: _newJob,
              icon: const Icon(Icons.add),
              label: const Text('Nova vaga'),
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                OutlinedButton.icon(
                  style: _toolbarButtonStyle,
                  onPressed: () => openPage<bool>(
                    context,
                    _FiltersEditor(filters: _filters, onApply: _apply),
                  ),
                  icon: const Icon(Icons.tune, size: 18),
                  label: Text(
                    _filters.isEmpty
                        ? 'Filtros'
                        : 'Filtros (${_filters.length})',
                  ),
                ),
                MenuAnchor(
                  alignmentOffset: const Offset(0, 4),
                  reservedPadding: const EdgeInsets.all(8),
                  crossAxisUnconstrained: false,
                  style: MenuStyle(
                    shape: WidgetStatePropertyAll(
                      RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    side: WidgetStatePropertyAll(
                      BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                  menuChildren: [
                    for (final order in JobOrder.values)
                      RadioMenuButton<JobOrder>(
                        value: order,
                        groupValue: _order,
                        onChanged: (_) => _sort(order),
                        child: Text(order.label),
                      ),
                  ],
                  builder: (context, controller, child) => OutlinedButton.icon(
                    style: _toolbarButtonStyle,
                    onPressed: () => controller.isOpen
                        ? controller.close()
                        : controller.open(),
                    icon: const Icon(Icons.sort, size: 18),
                    label: const Text('Ordenar'),
                  ),
                ),
              ],
            ),
            if (_filters.isNotEmpty)
              TextButton(
                onPressed: () => _apply({}),
                child: const Text('Limpar filtros'),
              ),
          ],
        ),
      ],
    ),
    empty: _filters.isNotEmpty
        ? Notice(
            icon: Icons.filter_alt_off_outlined,
            title: 'Nenhuma vaga com esses filtros',
            action: TextButton(
              onPressed: () => _apply({}),
              child: const Text('Limpar filtros'),
            ),
          )
        : Notice(
            icon: Icons.work_outline,
            title: 'Suas vagas salvas aparecem aqui',
            description: 'Cada vaga precisa de um currículo indicado.',
            action: TextButton(
              onPressed: widget.showResumes,
              child: const Text('Ver currículos'),
            ),
          ),
    itemBuilder: (context, item, index) =>
        _JobTile(job: item, onTap: () => _openJob(item)),
  );
}

class _JobTile extends StatelessWidget {
  const _JobTile({required this.job, required this.onTap});

  final Job job;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SurfaceTile(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      job.company,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      job.title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 5,
            children: [
              Text(
                'Origem · ${job.sourcePlatform ?? 'Desconhecida'}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (job.mode case final mode?) Text(mode.label),
              if (nonEmpty(job.location) case final location?) Text(location),
              Text(
                job.closed
                    ? 'Encerrada'
                    : 'Publicada em ${formatDate(context, job.published)}',
              ),
              if (job.applied case final date?)
                Text(
                  'Candidatura em ${formatDate(context, date)}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                  ),
                ),
            ],
          ),
          if (job.fit != null || job.interview != null) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (job.fit case final score?)
                  _ScoreTag(
                    label: 'Compatibilidade',
                    score: score,
                    highlight: true,
                  ),
                if (job.interview case final score?)
                  _ScoreTag(label: 'Entrevista', score: score),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ScoreTag extends StatelessWidget {
  const _ScoreTag({
    required this.label,
    required this.score,
    this.highlight = false,
  });

  final String label;
  final int score;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? colors.primaryContainer : colors.surfaceContainer,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        '$label $score/100',
        style: theme.textTheme.labelMedium?.copyWith(
          color: highlight ? colors.onPrimaryContainer : colors.onSurface,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class JobDetails extends StatelessWidget {
  const JobDetails({super.key, required this.api, required this.id});

  final CandidateApi api;
  final String id;

  Future<void> _delete(BuildContext context) async {
    final confirmed = await confirmAction(
      context,
      title: 'Excluir vaga?',
      description: 'A vaga será removida da sua lista.',
      action: 'Excluir vaga',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await api.deleteJob(id);
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) showMessage(context, errorMessage(error));
    }
  }

  Future<void> _visit(BuildContext context, Job job) async {
    try {
      if (isWebLink(job.sourceUrl) &&
          await launchUrl(
            Uri.parse(job.sourceUrl),
            mode: LaunchMode.externalApplication,
          )) {
        return;
      }
    } catch (_) {
      // Report an unavailable browser or link through the same action.
    }
    if (context.mounted) {
      showMessage(context, 'Não foi possível abrir o anúncio.');
    }
  }

  Future<void> _editApplication(
    BuildContext context,
    Job job,
    VoidCallback reload,
  ) async {
    final saved = await openPage<bool>(
      context,
      _ApplicationEditor(api: api, job: job),
    );
    if (saved == true && context.mounted) reload();
  }

  @override
  Widget build(BuildContext context) => ResourceScreen<Job>(
    title: 'Oportunidade',
    load: () => api.job(id),
    builder: (context, job, reload) => ContentScroll(
      children: [
        PageHeading(title: job.title, description: job.company),
        const SizedBox(height: 12),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            Text('Origem · ${job.sourcePlatform ?? 'Desconhecida'}'),
            if (job.mode case final mode?) Text(mode.label),
            if (nonEmpty(job.location) case final location?) Text(location),
            if (job.closed) const Text('Encerrada'),
          ],
        ),
        const SizedBox(height: 18),
        if (job.fit != null || job.interview != null) ...[
          _ScoreBoard(job: job),
          const SizedBox(height: 16),
        ],
        FilledButton.icon(
          onPressed: () => _visit(context, job),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Abrir anúncio original'),
        ),
        TextButton.icon(
          onPressed: () => _editApplication(context, job, reload),
          icon: const Icon(Icons.event_available_outlined),
          label: Text(
            job.applied == null
                ? 'Registrar candidatura'
                : 'Editar candidatura',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => openPage<void>(
            context,
            ResumeDetails(api: api, id: job.resumeId),
          ),
          icon: const Icon(Icons.picture_as_pdf_outlined),
          label: const Text('Ver currículo indicado'),
        ),
        const SizedBox(height: 18),
        const SectionTitle('Datas'),
        Text('Publicação · ${formatDate(context, job.published)}'),
        const SizedBox(height: 4),
        Text(
          job.closes == null
              ? 'Sem prazo de encerramento informado'
              : 'Encerramento · ${formatDate(context, job.closes!)}',
        ),
        const SizedBox(height: 4),
        Text(
          job.applied == null
              ? 'Sem candidatura registrada'
              : 'Candidatura · ${formatDate(context, job.applied!)}',
        ),
        const SizedBox(height: 18),
        const SectionTitle('Descrição'),
        SelectableText(job.description),
        if (job.requirements.isNotEmpty) ...[
          const SizedBox(height: 18),
          const SectionTitle('Requisitos'),
          for (final requirement in job.requirements)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Icon(Icons.check, size: 16),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(requirement)),
                ],
              ),
            ),
        ],
        const SizedBox(height: 18),
        const Divider(),
        Wrap(
          children: [
            TextButton.icon(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final saved = await openPage<bool>(
                  context,
                  JobEditor(api: api, job: job),
                );
                if (saved == true && context.mounted) reload();
              },
              label: const Text('Editar vaga'),
            ),
            TextButton(
              onPressed: () => _delete(context),
              child: const Text('Excluir vaga'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _ApplicationEditor extends StatefulWidget {
  const _ApplicationEditor({required this.api, required this.job});

  final CandidateApi api;
  final Job job;

  @override
  State<_ApplicationEditor> createState() => _ApplicationEditorState();
}

class _ApplicationEditorState extends State<_ApplicationEditor> {
  late DateTime? _date =
      widget.job.applied ?? DateUtils.dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final isNew = widget.job.applied == null;
    return EditorPage(
      title: isNew ? 'Registrar candidatura' : 'Editar candidatura',
      saveLabel: 'Salvar candidatura',
      onSave: () => widget.api.updateJob(widget.job.id, {
        'candidatado_em': isoDate(_date),
      }),
      fields: [
        DateInput(
          label: 'Data da candidatura',
          value: _date,
          required: isNew,
          onChanged: (date) => setState(() => _date = date),
        ),
      ],
    );
  }
}

class _ScoreBoard extends StatelessWidget {
  const _ScoreBoard({required this.job});

  final Job job;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: brandPetrol,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Estimativas da vaga',
            style: type.labelLarge?.copyWith(color: brandPaper),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 12,
            children: [
              if (job.fit case final score?)
                _metric(type, score, 'Compatibilidade'),
              if (job.interview case final score?)
                _metric(type, score, 'Chance de entrevista'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _metric(TextTheme type, int score, String label) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '$score/100',
        style: type.headlineMedium?.copyWith(color: brandLime),
      ),
      Text(label, style: type.bodyMedium?.copyWith(color: brandPaper)),
    ],
  );
}

String? _normalizedLocation(String? text) {
  if (text == null) return null;
  final match = RegExp(
    r'^(\S(?:[^\r\n]*\S)?)\s*-\s*([A-Za-z]{2})$',
  ).firstMatch(text);
  return match == null
      ? null
      : '${match[1]!.trim()} - ${match[2]!.toUpperCase()}';
}

String? _validateLocation(String? text) =>
    text != null && _normalizedLocation(text) == null
    ? 'Use Cidade - UF.'
    : null;

String? _validateScore(String? text) {
  if (text == null) return null;
  final score = int.tryParse(text);
  return score != null && score >= 0 && score <= 100
      ? null
      : 'Informe um número inteiro de 0 a 100.';
}

class JobEditor extends StatefulWidget {
  const JobEditor({super.key, required this.api, this.job});

  final CandidateApi api;
  final Job? job;

  @override
  State<JobEditor> createState() => _JobEditorState();
}

class _JobEditorState extends State<JobEditor> {
  late final _fields = <String, TextEditingController>{
    'cargo': TextEditingController(text: widget.job?.title),
    'empresa': TextEditingController(text: widget.job?.company),
    'origem': TextEditingController(text: widget.job?.sourcePlatform),
    'url_origem': TextEditingController(text: widget.job?.sourceUrl),
    'endereco': TextEditingController(text: widget.job?.location),
    'descricao': TextEditingController(text: widget.job?.description),
    'requisitos': TextEditingController(
      text: widget.job?.requirements.join('\n'),
    ),
    'score_compatibilidade': TextEditingController(
      text: widget.job?.fit?.toString(),
    ),
    'score_chance_entrevista': TextEditingController(
      text: widget.job?.interview?.toString(),
    ),
  };
  late DateTime? _published = widget.job?.published;
  late DateTime? _closes = widget.job?.closes;
  late DateTime? _applied = widget.job?.applied;
  late String _mode = widget.job?.mode?.code ?? '';
  late String? _resumeId = widget.job?.resumeId;
  String? _resumeLabel;
  final _drafts = <Json>[];
  int _entry = 0;

  @override
  void initState() {
    super.initState();
    final id = widget.job?.resumeId;
    if (id != null) _loadResumeLabel(id);
  }

  Future<void> _loadResumeLabel(String id) async {
    try {
      final resume = await widget.api.resume(id);
      if (mounted && _resumeId == id) {
        setState(() => _resumeLabel = resume.objective);
      }
    } catch (_) {
      // Keep the previously saved reference and allow selecting another résumé.
    }
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  String? _value(String key) => nonEmpty(_fields[key]!.text);

  Json _data() {
    validatePeriod(
      _published,
      _closes,
      'O encerramento deve ser igual ou posterior à publicação.',
    );
    return {
      'cargo': _value('cargo'),
      'empresa': _value('empresa'),
      'origem': _value('origem'),
      'url_origem': _value('url_origem'),
      'endereco': _normalizedLocation(_value('endereco')),
      'publicada_em': isoDate(_published),
      'encerra_em': isoDate(_closes),
      if (widget.job == null || _applied != widget.job!.applied)
        'candidatado_em': isoDate(_applied),
      'modalidade': nonEmpty(_mode),
      'descricao': _value('descricao'),
      'requisitos': _fields['requisitos']!.text
          .split('\n')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .toList(),
      'score_compatibilidade': int.tryParse(
        _fields['score_compatibilidade']!.text.trim(),
      ),
      'score_chance_entrevista': int.tryParse(
        _fields['score_chance_entrevista']!.text.trim(),
      ),
      'id_curriculo_indicado': _resumeId,
    };
  }

  void _addDraft() {
    final data = _data();
    setState(() {
      _drafts.add(data);
      for (final field in _fields.values) {
        field.clear();
      }
      _published = null;
      _closes = null;
      _applied = null;
      _mode = '';
      _entry++;
    });
  }

  Future<void> _save() async {
    final data = _data();
    final job = widget.job;
    if (job == null) {
      await widget.api.createJobs([..._drafts, data]);
    } else {
      await widget.api.updateJob(job.id, data);
    }
  }

  Widget _text(
    String key,
    String label,
    int? limit, {
    bool required = false,
    int lines = 1,
    String? hint,
    TextInputType? keyboard,
    String? Function(String?)? validator,
  }) => InputField(
    controller: _fields[key]!,
    label: label,
    limit: limit,
    required: required,
    lines: lines,
    hint: hint,
    keyboard: keyboard,
    validator: validator,
  );

  @override
  Widget build(BuildContext context) => EditorPage(
    key: ValueKey(_entry),
    title: widget.job == null ? 'Nova vaga' : 'Editar vaga',
    onSave: _save,
    onAddAnother: widget.job == null ? _addDraft : null,
    saveLabel: _drafts.isEmpty
        ? 'Salvar vaga'
        : 'Salvar ${_drafts.length + 1} vagas',
    before: _drafts.isEmpty
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SectionTitle('Vagas no lote'),
              for (final (index, draft) in _drafts.indexed)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(draft['cargo'] as String),
                  subtitle: Text('${draft['empresa']} · ${draft['origem']}'),
                  trailing: IconButton(
                    tooltip: 'Remover vaga do lote',
                    onPressed: () => setState(() => _drafts.removeAt(index)),
                    icon: const Icon(Icons.close),
                  ),
                ),
            ],
          ),
    fields: [
      _text('cargo', 'Cargo', 150, required: true),
      _text('empresa', 'Empresa', 150, required: true),
      _text(
        'origem',
        'Plataforma de origem',
        _sourcePlatformLimit,
        required: widget.job == null,
        hint: 'Gupy ou LinkedIn',
      ),
      _text(
        'url_origem',
        'Link do anúncio',
        2048,
        required: true,
        keyboard: TextInputType.url,
        validator: validateLink,
      ),
      FormField<String>(
        key: ValueKey(_resumeId),
        initialValue: _resumeId,
        validator: (id) =>
            id == null ? 'Selecione o currículo indicado.' : null,
        builder: (field) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            OutlinedButton.icon(
              onPressed: () async {
                FocusScope.of(context).unfocus();
                final resume = await openPage<Resume>(
                  context,
                  ResumePicker(api: widget.api),
                );
                if (resume != null && mounted) {
                  setState(() {
                    _resumeId = resume.id;
                    _resumeLabel = resume.objective;
                  });
                }
              },
              icon: const Icon(Icons.description_outlined),
              label: Text(
                _resumeLabel ??
                    (_resumeId == null
                        ? 'Selecionar currículo indicado'
                        : 'Trocar currículo indicado'),
              ),
            ),
            if (field.hasError)
              Text(
                field.errorText!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      _modeSelect(_mode, (mode) => _mode = mode, key: ValueKey(_entry)),
      _text(
        'endereco',
        'Endereço',
        255,
        hint: 'Cidade - UF',
        validator: _validateLocation,
      ),
      DateInput(
        label: 'Data de publicação',
        value: _published,
        onChanged: (date) => setState(() => _published = date),
        required: true,
      ),
      DateInput(
        label: 'Data de encerramento',
        value: _closes,
        onChanged: (date) => setState(() => _closes = date),
      ),
      DateInput(
        label: 'Data da candidatura',
        value: _applied,
        onChanged: (date) => setState(() => _applied = date),
      ),
      _text('descricao', 'Descrição', 12000, required: true, lines: 3),
      _text(
        'requisitos',
        'Requisitos',
        null,
        lines: 3,
        hint: 'Um requisito por linha',
        validator: (_) =>
            _fields['requisitos']!.text
                .split('\n')
                .any((line) => line.trim().length > 12000)
            ? 'Use até 12.000 caracteres por requisito.'
            : null,
      ),
      _text(
        'score_compatibilidade',
        'Compatibilidade (0 a 100)',
        3,
        keyboard: TextInputType.number,
        validator: _validateScore,
      ),
      _text(
        'score_chance_entrevista',
        'Chance de entrevista (0 a 100)',
        3,
        keyboard: TextInputType.number,
        validator: _validateScore,
      ),
    ],
  );
}

Widget _modeSelect(
  String value,
  ValueChanged<String> onChanged, {
  Key? key,
  bool filter = false,
}) => DropdownButtonFormField<String>(
  key: key,
  initialValue: value,
  isExpanded: true,
  decoration: const InputDecoration(labelText: 'Modalidade'),
  items: [
    DropdownMenuItem(
      value: '',
      child: Text(filter ? 'Todas' : 'Não informada'),
    ),
    for (final mode in WorkMode.values)
      DropdownMenuItem(value: mode.code, child: Text(mode.label)),
  ],
  onChanged: (mode) => onChanged(mode ?? ''),
);

class _FiltersEditor extends StatefulWidget {
  const _FiltersEditor({required this.filters, required this.onApply});

  final Map<String, String> filters;
  final ValueChanged<Map<String, String>> onApply;

  @override
  State<_FiltersEditor> createState() => _FiltersEditorState();
}

class _FiltersEditorState extends State<_FiltersEditor> {
  late final _source = TextEditingController(text: widget.filters['origem']);
  late final _address = TextEditingController(text: widget.filters['endereco']);
  late final _fit = TextEditingController(
    text: widget.filters['compatibilidade_minima'],
  );
  late final _interview = TextEditingController(
    text: widget.filters['chance_entrevista_minima'],
  );
  late String _mode = widget.filters['modalidade'] ?? '';
  late String _open = widget.filters['aberta'] ?? '';
  late String _applied = widget.filters['candidatada'] ?? '';
  late final _dates = <String, DateTime?>{
    for (final key in [..._dateLabels.keys, ..._applicationDates.keys])
      key: parseDate(widget.filters[key]),
  };

  static const _dateLabels = {
    'publicada_desde': 'Publicada a partir de',
    'publicada_ate': 'Publicada até',
    'encerra_desde': 'Encerra a partir de',
    'encerra_ate': 'Encerra até',
  };
  static const _applicationDates = {
    'candidatado_desde': 'Candidatura a partir de',
    'candidatado_ate': 'Candidatura até',
  };

  @override
  void dispose() {
    _source.dispose();
    _address.dispose();
    _fit.dispose();
    _interview.dispose();
    super.dispose();
  }

  void _apply() {
    validatePeriod(
      _dates['publicada_desde'],
      _dates['publicada_ate'],
      'Confira o intervalo de publicação.',
    );
    validatePeriod(
      _dates['encerra_desde'],
      _dates['encerra_ate'],
      'Confira o intervalo de encerramento.',
    );
    validatePeriod(
      _dates['candidatado_desde'],
      _dates['candidatado_ate'],
      'Confira o intervalo de candidatura.',
    );
    widget.onApply({
      'origem': ?nonEmpty(_source.text),
      'endereco': ?_normalizedLocation(nonEmpty(_address.text)),
      if (_mode.isNotEmpty) 'modalidade': _mode,
      if (_open.isNotEmpty) 'aberta': _open,
      if (_applied.isNotEmpty) 'candidatada': _applied,
      'compatibilidade_minima': ?nonEmpty(_fit.text),
      'chance_entrevista_minima': ?nonEmpty(_interview.text),
      for (final entry in _dates.entries) entry.key: ?isoDate(entry.value),
    });
  }

  Widget _date(MapEntry<String, String> entry) => DateInput(
    key: ValueKey(entry.key),
    label: entry.value,
    value: _dates[entry.key],
    onChanged: (date) => setState(() => _dates[entry.key] = date),
  );

  @override
  Widget build(BuildContext context) => EditorPage(
    title: 'Filtros de vagas',
    saveLabel: 'Aplicar filtros',
    onSave: () async => _apply(),
    fields: [
      InputField(
        label: 'Plataforma de origem',
        controller: _source,
        hint: 'Nome completo da plataforma',
        limit: _sourcePlatformLimit,
      ),
      _modeSelect(_mode, (mode) => _mode = mode, filter: true),
      InputField(
        label: 'Endereço',
        controller: _address,
        hint: 'Cidade - UF',
        limit: 255,
        validator: _validateLocation,
      ),
      DropdownButtonFormField<String>(
        initialValue: _open,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Situação'),
        items: const [
          DropdownMenuItem(value: '', child: Text('Todas')),
          DropdownMenuItem(value: 'true', child: Text('Abertas')),
          DropdownMenuItem(value: 'false', child: Text('Encerradas')),
        ],
        onChanged: (value) => _open = value ?? '',
      ),
      DropdownButtonFormField<String>(
        initialValue: _applied,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Candidatura'),
        items: const [
          DropdownMenuItem(value: '', child: Text('Todas')),
          DropdownMenuItem(value: 'true', child: Text('Com candidatura')),
          DropdownMenuItem(value: 'false', child: Text('Sem candidatura')),
        ],
        onChanged: (value) => setState(() {
          _applied = value ?? '';
          if (_applied == 'false') {
            for (final key in _applicationDates.keys) {
              _dates[key] = null;
            }
          }
        }),
      ),
      if (_applied != 'false')
        for (final entry in _applicationDates.entries) _date(entry),
      InputField(
        label: 'Compatibilidade mínima',
        controller: _fit,
        keyboard: TextInputType.number,
        validator: _validateScore,
      ),
      InputField(
        label: 'Chance mínima de entrevista',
        controller: _interview,
        keyboard: TextInputType.number,
        validator: _validateScore,
      ),
      for (final entry in _dateLabels.entries) _date(entry),
    ],
  );
}
