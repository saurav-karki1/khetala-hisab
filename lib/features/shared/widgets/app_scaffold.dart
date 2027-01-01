import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// Application shell containing the bottom navigation bar for top-level destinations.
class AppScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppScaffold({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    return PopScope(
      canPop: navigationShell.currentIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        if (navigationShell.currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: Scaffold(
        body: navigationShell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: navigationShell.currentIndex,
          height: 66,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (index) {
            navigationShell.goBranch(
              index,
              initialLocation: index == navigationShell.currentIndex,
            );
          },
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.dashboard_outlined),
              selectedIcon: const Icon(Icons.dashboard),
              label: l10n.dashboard,
              tooltip: l10n.dashboard,
            ),
            NavigationDestination(
              icon: const Icon(Icons.people_outline),
              selectedIcon: const Icon(Icons.people),
              label: l10n.workers,
              tooltip: l10n.workers,
            ),
            NavigationDestination(
              icon: const Icon(Icons.grass_outlined),
              selectedIcon: const Icon(Icons.grass),
              label: l10n.workTypes,
              tooltip: l10n.workTypesTitle,
            ),
            // Produce Management is temporarily hidden/disabled until its requirements are finalized.
            // NavigationDestination(
            //   icon: const Icon(Icons.eco_outlined),
            //   selectedIcon: const Icon(Icons.eco),
            //   label: l10n.produce,
            //   tooltip: l10n.produceDashboard,
            // ),
            NavigationDestination(
              icon: const Icon(Icons.receipt_long_outlined),
              selectedIcon: const Icon(Icons.receipt_long),
              label: l10n.transactions,
              tooltip: l10n.transactionHistory,
            ),
            NavigationDestination(
              icon: const Icon(Icons.settings_outlined),
              selectedIcon: const Icon(Icons.settings),
              label: l10n.settings,
              tooltip: l10n.settings,
            ),
          ],
        ),
      ),
    );
  }
}
