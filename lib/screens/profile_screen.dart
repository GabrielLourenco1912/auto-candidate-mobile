import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../api/client.dart';
import '../api/models.dart';
import '../ui/components.dart';
import '../ui/forms.dart';
import '../ui/paged_feed.dart';
import 'items_picker.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.api});

  final CandidateApi api;

  @override
  Widget build(BuildContext context) => ResourceScreen<Profile?>(
    load: api.profile,
    builder: (context, profile, reload) {
      if (profile == null) {
        return ContentScroll(
          children: [
            const PageHeading(title: 'Perfil'),
            const SizedBox(height: 20),
            Notice(
              icon: Icons.badge_outlined,
              title: 'Crie seu perfil profissional',
              description:
                  'Reúna seus dados, experiências e habilidades para o modelo adaptar seus currículos.',
              action: FilledButton(
                onPressed: () async {
                  final saved = await openPage<bool>(
                    context,
                    ProfileEditor(api: api),
                  );
                  if (saved == true && context.mounted) reload();
                },
                child: const Text('Criar perfil'),
              ),
            ),
          ],
        );
      }
      return _ProfileContent(api: api, profile: profile, reload: reload);
    },
  );
}

class _ProfileContent extends StatefulWidget {
  const _ProfileContent({
    required this.api,
    required this.profile,
    required this.reload,
  });

  final CandidateApi api;
  final Profile profile;
  final VoidCallback reload;

  @override
  State<_ProfileContent> createState() => _ProfileContentState();
}

class _ProfileContentState extends State<_ProfileContent> {
  ItemType? _type;
  late final _items = PagedFeedController<ProfileItem>(
    (page) => widget.api.items(page, type: _type),
  );

  @override
  void initState() {
    super.initState();
    _items.refresh();
  }

  @override
  void dispose() {
    _items.dispose();
    super.dispose();
  }

  Future<void> _editProfile() async {
    final saved = await openPage<bool>(
      context,
      ProfileEditor(api: widget.api, profile: widget.profile),
    );
    if (mounted && saved == true) widget.reload();
  }

  Future<void> _deleteProfile() async {
    final confirmed = await confirmAction(
      context,
      title: 'Excluir perfil profissional?',
      description:
          'Os itens do perfil também serão excluídos. Currículos vinculados precisam ser removidos primeiro.',
      action: 'Excluir perfil',
    );
    if (!mounted || !confirmed) return;
    try {
      await widget.api.deleteProfile();
      if (mounted) widget.reload();
    } catch (error) {
      if (mounted) showMessage(context, errorMessage(error));
    }
  }

  Future<void> _addItem() async {
    final saved = await openPage<bool>(
      context,
      _ItemEditor(api: widget.api, defaultType: _type ?? ItemType.skill),
    );
    if (mounted && saved == true) await _items.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final contacts = [
      profile.location,
      profile.email,
      profile.phone,
    ].whereType<String>().where((text) => text.isNotEmpty);
    return PagedFeed<ProfileItem>(
      controller: _items,
      header: (_) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeading(title: 'Perfil'),
          const SizedBox(height: 14),
          SurfaceTile(
            featured: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.name,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (final contact in contacts)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(contact),
                  ),
                if (nonEmpty(profile.summary) case final summary?) ...[
                  const SizedBox(height: 10),
                  Text(summary, maxLines: 4, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    TextButton.icon(
                      onPressed: _editProfile,
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Editar perfil'),
                    ),
                    PopupMenuButton<String>(
                      tooltip: 'Opções do perfil',
                      onSelected: (_) => _deleteProfile(),
                      itemBuilder: (_) => const [
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Excluir perfil'),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const SectionTitle('Itens do perfil'),
          ItemTypeFilter(
            current: _type,
            onChanged: (type) {
              setState(() => _type = type);
              _items.refresh(clear: true);
            },
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _addItem,
            icon: const Icon(Icons.add),
            label: const Text('Novo item'),
          ),
        ],
      ),
      empty: Notice(
        icon: Icons.list_alt_outlined,
        title: _type == null
            ? 'Seu perfil ainda está sem itens'
            : 'Nenhum item deste tipo',
        description: _type == null
            ? 'Adicione habilidades, experiências, formações, projetos, certificações ou idiomas.'
            : null,
      ),
      itemBuilder: (context, item, _) => SurfaceTile(
        onTap: () async {
          await openPage<void>(
            context,
            _ItemDetails(api: widget.api, id: item.id),
          );
          if (mounted) await _items.refresh();
        },
        child: Row(
          children: [
            Icon(
              itemIcon(item.type),
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.type.label,
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  Text(
                    item.title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (nonEmpty(item.subtitle) case final subtitle?)
                    Text(subtitle),
                ],
              ),
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key, required this.api, this.profile});

  final CandidateApi api;
  final Profile? profile;

  @override
  State<ProfileEditor> createState() => _ProfileEditorState();
}

class _ProfileEditorState extends State<ProfileEditor> {
  late final _name = TextEditingController(text: widget.profile?.name);
  late final _email = TextEditingController(text: widget.profile?.email);
  late final _phone = TextEditingController(text: widget.profile?.phone);
  late final _location = TextEditingController(text: widget.profile?.location);
  late final _summary = TextEditingController(text: widget.profile?.summary);

  @override
  void dispose() {
    for (final field in [_name, _email, _phone, _location, _summary]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => EditorPage(
    title: widget.profile == null ? 'Criar perfil' : 'Editar perfil',
    saveLabel: 'Salvar perfil',
    onSave: () => widget.api.saveProfile({
      'nome': _name.text.trim(),
      'email_contato': nonEmpty(_email.text),
      'telefone': nonEmpty(_phone.text),
      'localizacao': nonEmpty(_location.text),
      'resumo_base': nonEmpty(_summary.text),
    }),
    fields: [
      InputField(
        label: 'Nome profissional',
        controller: _name,
        required: true,
        limit: 150,
      ),
      InputField(
        label: 'E-mail de contato',
        controller: _email,
        limit: 254,
        keyboard: TextInputType.emailAddress,
        validator: validateEmail,
      ),
      InputField(
        label: 'Telefone',
        controller: _phone,
        limit: 32,
        keyboard: TextInputType.phone,
      ),
      InputField(label: 'Localização', controller: _location, limit: 255),
      InputField(
        label: 'Resumo profissional',
        controller: _summary,
        limit: 12000,
        lines: 4,
      ),
    ],
  );
}

class _ItemDetails extends StatelessWidget {
  const _ItemDetails({required this.api, required this.id});

  final CandidateApi api;
  final String id;

  Future<void> _skills(BuildContext context) async {
    await openPage<List<String>>(
      context,
      ResourceScreen<List<String>>(
        load: () => api.experienceSkills(id),
        wrapLoaded: false,
        builder: (context, selected, _) => ItemPicker(
          api: api,
          title: 'Habilidades da experiência',
          selected: selected,
          fixedType: ItemType.skill,
          onSave: (ids) => api.saveExperienceSkills(id, ids),
        ),
        title: 'Selecionar habilidades',
      ),
    );
  }

  Future<void> _delete(BuildContext context, ProfileItem item) async {
    final confirmed = await confirmAction(
      context,
      title: 'Excluir item do perfil?',
      description: '“${item.title}” e seus vínculos serão removidos do perfil.',
      action: 'Excluir item',
    );
    if (!confirmed || !context.mounted) return;
    try {
      await api.deleteItem(id);
      if (context.mounted) Navigator.of(context).pop();
    } catch (error) {
      if (context.mounted) showMessage(context, errorMessage(error));
    }
  }

  @override
  Widget build(BuildContext context) => ResourceScreen<ProfileItem>(
    title: 'Item do perfil',
    load: () => api.item(id),
    builder: (context, item, reload) => ContentScroll(
      children: [
        PageHeading(title: item.title, description: item.type.label),
        const SizedBox(height: 14),
        for (final field in _schemas[item.type]!)
          if (item.data[field.key] case final String value
              when !field.isTitle && value.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    field.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    field.date
                        ? formatDate(context, DateTime.parse(value))
                        : value,
                  ),
                ],
              ),
            ),
        const SizedBox(height: 8),
        if (item.type == ItemType.experience)
          OutlinedButton.icon(
            onPressed: () => _skills(context),
            icon: const Icon(Icons.link),
            label: const Text('Vincular habilidades'),
          ),
        FilledButton.icon(
          onPressed: () async {
            final saved = await openPage<bool>(
              context,
              _ItemEditor(api: api, item: item),
            );
            if (saved == true && context.mounted) reload();
          },
          icon: const Icon(Icons.edit_outlined),
          label: const Text('Editar item'),
        ),
        TextButton(
          onPressed: () => _delete(context, item),
          child: const Text('Excluir item'),
        ),
      ],
    ),
  );
}

class _ItemField {
  const _ItemField(
    this.key,
    this.label, {
    this.limit,
    this.required = false,
    this.date = false,
    this.link = false,
    this.isTitle = false,
    this.multiline = false,
  });

  final String key;
  final String label;
  final int? limit;
  final bool required;
  final bool date;
  final bool link;
  final bool isTitle;
  final bool multiline;
}

const _schemas = <ItemType, List<_ItemField>>{
  ItemType.skill: [
    _ItemField('nome', 'Habilidade', limit: 150, required: true, isTitle: true),
    _ItemField('categoria', 'Categoria', limit: 100),
    _ItemField('nivel', 'Nível', limit: 50),
  ],
  ItemType.experience: [
    _ItemField('cargo', 'Cargo', limit: 150, required: true, isTitle: true),
    _ItemField('empresa', 'Empresa', limit: 150, required: true),
    _ItemField('inicio', 'Início', date: true, required: true),
    _ItemField('fim', 'Fim', date: true),
    _ItemField('descricao', 'Descrição', limit: 12000, multiline: true),
    _ItemField('realizacoes', 'Realizações', limit: 12000, multiline: true),
  ],
  ItemType.education: [
    _ItemField('curso', 'Curso', limit: 150, required: true, isTitle: true),
    _ItemField('instituicao', 'Instituição', limit: 150, required: true),
    _ItemField('grau', 'Grau', limit: 80),
    _ItemField('inicio', 'Início', date: true),
    _ItemField('fim', 'Fim', date: true),
  ],
  ItemType.project: [
    _ItemField(
      'nome',
      'Nome do projeto',
      limit: 150,
      required: true,
      isTitle: true,
    ),
    _ItemField('descricao', 'Descrição', limit: 12000, multiline: true),
    _ItemField('url', 'Link do projeto', limit: 2048, link: true),
  ],
  ItemType.certificate: [
    _ItemField(
      'nome',
      'Certificação',
      limit: 150,
      required: true,
      isTitle: true,
    ),
    _ItemField('emissor', 'Emissor', limit: 150, required: true),
    _ItemField('emitida_em', 'Emissão', date: true),
    _ItemField('expira_em', 'Expiração', date: true),
    _ItemField('url_credencial', 'Link da credencial', limit: 2048, link: true),
  ],
  ItemType.language: [
    _ItemField('nome', 'Idioma', limit: 80, required: true, isTitle: true),
    _ItemField('nivel', 'Nível', limit: 50),
  ],
};

class _ItemEditor extends StatefulWidget {
  const _ItemEditor({
    required this.api,
    this.item,
    this.defaultType = ItemType.skill,
  });

  final CandidateApi api;
  final ProfileItem? item;
  final ItemType defaultType;

  @override
  State<_ItemEditor> createState() => _ItemEditorState();
}

class _ItemEditorState extends State<_ItemEditor> {
  late ItemType _type = widget.item?.type ?? widget.defaultType;
  final _texts = <(ItemType, String), TextEditingController>{};
  final _dates = <(ItemType, String), DateTime?>{};

  @override
  void dispose() {
    for (final text in _texts.values) {
      text.dispose();
    }
    super.dispose();
  }

  TextEditingController _text(String key) => _texts.putIfAbsent((
    _type,
    key,
  ), () => TextEditingController(text: widget.item?.data[key] as String?));

  DateTime? _date(String key) =>
      _dates.putIfAbsent((_type, key), () => parseDate(widget.item?.data[key]));

  Future<void> _save() {
    if (_type == ItemType.experience || _type == ItemType.education) {
      validatePeriod(
        _date('inicio'),
        _date('fim'),
        'O fim deve ser igual ou posterior ao início.',
      );
    }
    if (_type == ItemType.certificate) {
      validatePeriod(
        _date('emitida_em'),
        _date('expira_em'),
        'A expiração deve ser igual ou posterior à emissão.',
      );
    }
    return widget.api.saveItem(_type, {
      for (final field in _schemas[_type]!)
        field.key: field.date
            ? isoDate(_date(field.key))
            : nonEmpty(_text(field.key).text),
    }, id: widget.item?.id);
  }

  @override
  Widget build(BuildContext context) => EditorPage(
    title: widget.item == null
        ? 'Novo item'
        : 'Editar ${_type.label.toLowerCase()}',
    saveLabel: 'Salvar item',
    onSave: _save,
    fields: [
      if (widget.item == null)
        DropdownButtonFormField<ItemType>(
          initialValue: _type,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Tipo de item'),
          items: [
            for (final type in ItemType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          onChanged: (type) {
            if (type != null) setState(() => _type = type);
          },
        ),
      for (final field in _schemas[_type]!)
        if (field.date)
          DateInput(
            key: ValueKey((_type, field.key)),
            label: field.label,
            value: _date(field.key),
            onChanged: (date) =>
                setState(() => _dates[(_type, field.key)] = date),
            required: field.required,
          )
        else
          InputField(
            key: ValueKey((_type, field.key)),
            label: field.label,
            controller: _text(field.key),
            required: field.required,
            limit: field.limit,
            lines: field.multiline ? 3 : 1,
            keyboard: field.link ? TextInputType.url : null,
            validator: field.link ? validateLink : null,
          ),
    ],
  );
}
