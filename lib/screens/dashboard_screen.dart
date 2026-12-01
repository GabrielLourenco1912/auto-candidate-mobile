import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../api/models.dart';
import '../ui/components.dart';
import '../ui/theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({
    super.key,
    required this.api,
    required this.active,
    required this.showJobs,
  });

  final CandidateApi api;
  final bool active;
  final VoidCallback showJobs;

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late Future<JobSummary> _summary = widget.api.jobSummary();

  @override
  void didUpdateWidget(DashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _refresh();
  }

  Future<void> _refresh() async {
    final request = widget.api.jobSummary();
    setState(() {
      _summary = request;
    });
    try {
      await request;
    } catch (_) {
      // A falha é apresentada pelo FutureBuilder.
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<JobSummary>(
    future: _summary,
    builder: (context, snapshot) {
      final summary = snapshot.data;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
              children: [
                PageHeading(
                  title: 'Visão geral',
                  action: summary == null || summary.total == 0
                      ? null
                      : OutlinedButton.icon(
                          onPressed: widget.showJobs,
                          icon: const Icon(Icons.work_outline, size: 18),
                          label: const Text('Ver vagas'),
                        ),
                ),
                const SizedBox(height: 20),
                if (snapshot.connectionState == ConnectionState.done &&
                    snapshot.hasError)
                  FailureNotice(error: snapshot.error!, onRetry: _refresh)
                else if (summary == null)
                  const Loading(label: 'Carregando indicadores')
                else if (summary.total == 0)
                  Notice(
                    icon: Icons.work_outline,
                    title: 'Nenhuma vaga salva',
                    description:
                        'Salve uma vaga para acompanhar suas candidaturas aqui.',
                    action: FilledButton(
                      onPressed: widget.showJobs,
                      child: const Text('Ver vagas'),
                    ),
                  )
                else
                  _DashboardIndicators(summary: summary),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _DashboardIndicators extends StatelessWidget {
  const _DashboardIndicators({required this.summary});

  final JobSummary summary;

  @override
  Widget build(BuildContext context) {
    final decimal = MaterialLocalizations.of(context).formatDecimal;
    final average = summary.averageFit;
    final applicationProgress = _ApplicationProgress(summary: summary);
    final details = SurfaceTile(
      child: Column(
        children: [
          _Indicator(
            icon: Icons.work_outline,
            label: 'Vagas abertas sem candidatura',
            value: decimal(summary.openWithoutApplication),
          ),
          const Divider(),
          _Indicator(
            icon: Icons.date_range_outlined,
            label: 'Candidaturas nos últimos 7 dias',
            value: decimal(summary.recentApplications),
          ),
          const Divider(),
          _Indicator(
            icon: Icons.insights_outlined,
            label: 'Compatibilidade média',
            value: average == null
                ? '—'
                : '${average.toStringAsFixed(1).replaceFirst('.', ',')}/100',
            valueLabel: average == null ? 'Sem avaliações' : null,
          ),
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 700) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: applicationProgress),
              const SizedBox(width: 16),
              Expanded(child: details),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [applicationProgress, const SizedBox(height: 14), details],
        );
      },
    );
  }
}

class _ApplicationProgress extends StatelessWidget {
  const _ApplicationProgress({required this.summary});

  final JobSummary summary;

  @override
  Widget build(BuildContext context) {
    final type = Theme.of(context).textTheme;
    final decimal = MaterialLocalizations.of(context).formatDecimal;
    final progress = summary.applications / summary.total;
    final percentage = '${(progress * 100).round()}%';
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: brandPetrol,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Candidaturas registradas',
            style: type.titleMedium?.copyWith(color: brandPaper),
          ),
          const SizedBox(height: 8),
          Text(
            decimal(summary.applications),
            style: type.displayMedium?.copyWith(
              color: brandLime,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            summary.total == 1
                ? 'de 1 vaga salva'
                : 'de ${decimal(summary.total)} vagas salvas',
            style: type.bodyLarge?.copyWith(color: brandPaper),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: ExcludeSemantics(
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                    color: brandLime,
                    backgroundColor: brandPaper.withValues(alpha: .24),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                percentage,
                semanticsLabel: '$percentage das vagas com candidatura',
                style: type.labelLarge?.copyWith(color: brandPaper),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.icon,
    required this.label,
    required this.value,
    this.valueLabel,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? valueLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final caption = Text(label, style: theme.textTheme.bodyLarge);
    final reading = Text(
      value,
      semanticsLabel: valueLabel,
      style: theme.textTheme.titleLarge,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final stacked = constraints.maxWidth < 265 * scale;
          return Row(
            crossAxisAlignment: stacked
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.center,
            children: [
              Icon(icon, size: 22, color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              if (stacked)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [caption, const SizedBox(height: 4), reading],
                  ),
                )
              else ...[
                Expanded(flex: 3, child: caption),
                const SizedBox(width: 12),
                Flexible(
                  flex: 2,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: reading,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
