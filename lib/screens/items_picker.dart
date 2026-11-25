import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../api/models.dart';
import '../ui/components.dart';
import '../ui/paged_feed.dart';

IconData itemIcon(ItemType type) => switch (type) {
  ItemType.skill => Icons.auto_awesome_outlined,
  ItemType.experience => Icons.work_outline,
  ItemType.education => Icons.school_outlined,
  ItemType.project => Icons.folder_open_outlined,
  ItemType.certificate => Icons.verified_outlined,
  ItemType.language => Icons.translate,
};

class ItemPicker extends StatefulWidget {
  const ItemPicker({
    super.key,
    required this.api,
    required this.title,
    this.selected = const [],
    this.fixedType,
    this.onSave,
  });

  final CandidateApi api;
  final String title;
  final List<String> selected;
  final ItemType? fixedType;
  final Future<void> Function(List<String>)? onSave;

  @override
  State<ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<ItemPicker> {
  late final _selected = widget.selected.toSet();
  late ItemType? _type = widget.fixedType;
  late final _feed = PagedFeedController<ProfileItem>(
    (page) => widget.api.items(page, type: _type),
  );
  bool _saving = false;
  Object? _error;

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

  Future<void> _finish() async {
    if (_saving) return;
    final selected = _selected.toList();
    final save = widget.onSave;
    if (save == null) {
      Navigator.of(context).pop(selected);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await save(selected);
      if (mounted) Navigator.of(context).pop(selected);
    } catch (error) {
      if (mounted) setState(() => _error = error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _change(ProfileItem item, bool selected) {
    if (selected && _selected.length >= 100) {
      showMessage(context, 'Selecione até 100 itens.');
      return;
    }
    setState(() {
      if (selected) {
        _selected.add(item.id);
      } else {
        _selected.remove(item.id);
      }
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: PagedFeed<ProfileItem>(
        controller: _feed,
        header: (_) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (widget.fixedType == null)
              ItemTypeFilter(
                current: _type,
                onChanged: (type) {
                  setState(() => _type = type);
                  _feed.refresh(clear: true);
                },
              ),
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Text(
                _selected.length == 1
                    ? '1 item selecionado'
                    : '${_selected.length} itens selecionados',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              FailureNotice(error: _error!),
            ],
          ],
        ),
        empty: const Notice(
          icon: Icons.list_alt_outlined,
          title: 'Nenhum item disponível neste filtro',
        ),
        itemBuilder: (context, item, _) => CheckboxListTile(
          value: _selected.contains(item.id),
          onChanged: _saving ? null : (value) => _change(item, value == true),
          secondary: Icon(itemIcon(item.type)),
          title: Text(item.title),
          subtitle: Text(
            item.subtitle == null
                ? item.type.label
                : '${item.type.label} · ${item.subtitle}',
          ),
          controlAffinity: ListTileControlAffinity.trailing,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Center(
            heightFactor: 1,
            child: FilledButton(
              onPressed: _saving ? null : _finish,
              child: Text(
                _saving
                    ? 'Salvando…'
                    : widget.onSave == null
                    ? 'Usar seleção'
                    : 'Salvar habilidades',
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class ItemTypeFilter extends StatelessWidget {
  const ItemTypeFilter({
    super.key,
    required this.current,
    required this.onChanged,
  });

  final ItemType? current;
  final ValueChanged<ItemType?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: current?.code ?? '',
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Tipo de item'),
    items: [
      const DropdownMenuItem(value: '', child: Text('Todos')),
      for (final type in ItemType.values)
        DropdownMenuItem(value: type.code, child: Text(type.plural)),
    ],
    onChanged: (value) => onChanged(
      value == null || value.isEmpty ? null : ItemType.parse(value),
    ),
  );
}
