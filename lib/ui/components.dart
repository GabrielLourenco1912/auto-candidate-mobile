import 'package:flutter/material.dart';

import '../api/client.dart';

Future<T?> openPage<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String description,
  required String action,
}) async =>
    await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(description),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

String? nonEmpty(String? value) {
  final text = value?.trim();
  return text == null || text.isEmpty ? null : text;
}

String formatDate(BuildContext context, DateTime value) =>
    MaterialLocalizations.of(context).formatCompactDate(value);

bool isWebLink(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      uri.hasAuthority &&
      uri.host.isNotEmpty &&
      uri.userInfo.isEmpty &&
      (uri.scheme == 'http' || uri.scheme == 'https');
}

class ContentScroll extends StatelessWidget {
  const ContentScroll({
    super.key,
    required this.children,
    this.maxWidth = 680,
    this.keepChildrenMounted = false,
  });

  final List<Widget> children;
  final double maxWidth;
  final bool keepChildrenMounted;

  static const _padding = EdgeInsets.fromLTRB(20, 14, 20, 32);

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: keepChildrenMounted
            ? SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: _padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              )
            : ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: _padding,
                children: children,
              ),
      ),
    ),
  );
}

class PageHeading extends StatelessWidget {
  const PageHeading({
    super.key,
    required this.title,
    this.description,
    this.action,
  });

  final String title;
  final String? description;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.headlineLarge),
            ),
            if (description != null) ...[
              const SizedBox(height: 6),
              Text(
                description!,
                style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
              ),
            ],
          ],
        );
        if (action == null) return heading;
        if (constraints.maxWidth >= 510) {
          return Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: 24),
              Flexible(
                child: Align(alignment: Alignment.centerRight, child: action),
              ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [heading, const SizedBox(height: 14), action!],
        );
      },
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(title, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.icon,
    required this.title,
    this.description,
    this.action,
    this.isError = false,
  });

  final IconData icon;
  final String title;
  final String? description;
  final Widget? action;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = isError ? colors.onErrorContainer : colors.onSurface;
    return Semantics(
      liveRegion: isError,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: isError ? colors.errorContainer : colors.surfaceContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: isError ? foreground : colors.primary),
            const SizedBox(height: 8),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(color: foreground),
            ),
            if (description != null) ...[
              const SizedBox(height: 4),
              Text(description!, style: TextStyle(color: foreground)),
            ],
            if (action != null) ...[const SizedBox(height: 10), action!],
          ],
        ),
      ),
    );
  }
}

class FailureNotice extends StatelessWidget {
  const FailureNotice({super.key, required this.error, this.onRetry});

  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Notice(
    icon: Icons.error_outline,
    title: errorMessage(error),
    isError: true,
    action: onRetry == null
        ? null
        : OutlinedButton(
            onPressed: onRetry,
            child: const Text('Tentar novamente'),
          ),
  );
}

class Loading extends StatelessWidget {
  const Loading({super.key, this.label = 'Carregando'});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator(semanticsLabel: label)),
  );
}

class SurfaceTile extends StatelessWidget {
  const SurfaceTile({
    super.key,
    required this.child,
    this.onTap,
    this.featured = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: featured ? colors.primaryContainer : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: featured ? Colors.transparent : colors.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      ),
    );
  }
}

class ResourceScreen<T> extends StatefulWidget {
  const ResourceScreen({
    super.key,
    required this.load,
    required this.builder,
    this.title,
    this.wrapLoaded = true,
  });

  final Future<T> Function() load;
  final Widget Function(BuildContext, T, VoidCallback reload) builder;
  final String? title;
  final bool wrapLoaded;

  @override
  State<ResourceScreen<T>> createState() => _ResourceScreenState<T>();
}

class _ResourceScreenState<T> extends State<ResourceScreen<T>> {
  late Future<T> _resource = widget.load();

  void _reload() {
    final resource = widget.load();
    setState(() {
      _resource = resource;
    });
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _resource,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return _scaffold(const Loading());
      }
      if (snapshot.hasError) {
        return _scaffold(
          ContentScroll(
            children: [FailureNotice(error: snapshot.error!, onRetry: _reload)],
          ),
        );
      }
      final content = widget.builder(context, snapshot.data as T, _reload);
      return widget.wrapLoaded ? _scaffold(content) : content;
    },
  );

  Widget _scaffold(Widget body) => widget.title == null
      ? body
      : Scaffold(
          appBar: AppBar(title: Text(widget.title!)),
          body: body,
        );
}
