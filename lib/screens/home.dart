import 'package:flutter/material.dart';

import '../api/candidate_api.dart';
import '../ui/theme.dart';
import 'account_screen.dart';
import 'dashboard_screen.dart';
import 'jobs_screen.dart';
import 'profile_screen.dart';
import 'resumes_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.onToggleTheme});

  final CandidateApi api;
  final VoidCallback onToggleTheme;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  final _visited = {0};

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.home_outlined),
      selectedIcon: Icon(Icons.home),
      label: 'Início',
    ),
    NavigationDestination(
      icon: Icon(Icons.work_outline),
      selectedIcon: Icon(Icons.work),
      label: 'Vagas',
    ),
    NavigationDestination(
      icon: Icon(Icons.description_outlined),
      selectedIcon: Icon(Icons.description),
      label: 'Currículos',
    ),
    NavigationDestination(
      icon: Icon(Icons.badge_outlined),
      selectedIcon: Icon(Icons.badge),
      label: 'Perfil',
    ),
    NavigationDestination(
      icon: Icon(Icons.person_outline),
      selectedIcon: Icon(Icons.person),
      label: 'Conta',
    ),
  ];

  void _select(int index) => setState(() {
    _visited.add(index);
    _index = index;
  });

  Widget _screen(int index) {
    if (!_visited.contains(index)) return const SizedBox.shrink();
    final api = widget.api;
    return switch (index) {
      0 => DashboardScreen(
        api: api,
        active: _index == 0,
        showJobs: () => _select(1),
      ),
      1 => JobsScreen(api: api, showResumes: () => _select(2)),
      2 => ResumesScreen(api: api, showProfile: () => _select(3)),
      3 => ProfileScreen(api: api),
      _ => AccountScreen(api: api),
    };
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 860;
      final stack = IndexedStack(
        index: _index,
        children: List.generate(
          _destinations.length,
          (index) => _screen(index),
        ),
      );
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const BrandMark(size: 34),
              const SizedBox(width: 10),
              Text('Prumo', style: Theme.of(context).textTheme.titleLarge),
            ],
          ),
          actions: [ThemeToggleButton(onPressed: widget.onToggleTheme)],
        ),
        body: Row(
          children: [
            if (wide) ...[
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                scrollable: true,
                backgroundColor: Theme.of(context).colorScheme.surface,
                destinations: [
                  for (final item in _destinations)
                    NavigationRailDestination(
                      icon: item.icon,
                      selectedIcon: item.selectedIcon,
                      label: Text(item.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(child: stack),
          ],
        ),
        bottomNavigationBar: wide
            ? null
            : NavigationBar(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelBehavior: MediaQuery.textScalerOf(context).scale(12) > 17
                    ? NavigationDestinationLabelBehavior.onlyShowSelected
                    : NavigationDestinationLabelBehavior.alwaysShow,
                destinations: _destinations,
              ),
      );
    },
  );
}
