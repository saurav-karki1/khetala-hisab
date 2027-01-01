import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';


import 'package:digital_khetala_hisab_kitab/core/theme/app_theme.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/domain/entities/auth_user.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_loading_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/firebase_options.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const ProviderScope(child: DigitalKhetalaApp()));
}

/// Root widget for Digital Khetala Hisab-Kitab.
class DigitalKhetalaApp extends ConsumerWidget {
  final GoRouter? router;

  const DigitalKhetalaApp({super.key, this.router});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Initialize sync only once the database is ready
    final dbAsync = ref.watch(appDatabaseProvider);
    if (dbAsync.hasValue) {
      final syncCoordinator = ref.watch(syncCoordinatorProvider);
      final bindingService = ref.watch(householdBindingServiceProvider);
      final deviceIdService = ref.watch(deviceIdServiceProvider);
      final householdDao = ref.watch(householdDaoProvider);

      void invalidateAllHouseholdProviders() {
        ref.invalidate(activeHouseholdProvider);
        ref.invalidate(workersStreamProvider);
        ref.invalidate(workTypesStreamProvider);
        ref.invalidate(workEntriesStreamProvider);
        ref.invalidate(paymentEntriesStreamProvider);
        ref.invalidate(allHouseholdTransactionsProvider);
        ref.invalidate(dashboardStatsProvider);
        ref.invalidate(recentActivityProvider);
        ref.invalidate(cloudHouseholdsProvider);
        ref.invalidate(pendingConflictsProvider);
      }

      // Trigger automatic binding and synchronization on sign-in / sign-out
      ref.listen<AsyncValue<AuthUser?>>(authStateProvider, (prev, next) {
        final user = next.value;
        if (user != null) {
          syncCoordinator.resolveAndSyncForUser(
            user: user,
            householdDao: householdDao,
            bindingService: bindingService,
            deviceIdService: deviceIdService,
            onHouseholdResolved: (resolvedHhId) {
              ref.read(activeHouseholdIdProvider.notifier).state = resolvedHhId;
              invalidateAllHouseholdProviders();
            },
          );
        } else {
          // User signed out -> switch active household to unlinked offline household
          householdDao.getUnlinkedOfflineHousehold().then((unlinked) {
            ref.read(activeHouseholdIdProvider.notifier).state =
                unlinked?.id ?? kDefaultHouseholdId;
            invalidateAllHouseholdProviders();
          });
        }
      });
    }

    final startupAsync = ref.watch(appStartupProvider);

    return MaterialApp.router(
      title: 'Digital Khetala Hisab-Kitab',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router ?? ref.watch(appRouterProvider),
      builder: (context, child) {
        if (startupAsync.isLoading) {
          return const BrandedLoadingScreen();
        }
        if (startupAsync.hasError) {
          return Scaffold(
            body: ErrorView(
              message: 'Initialization failed: ${startupAsync.error}',
              onRetry: () => ref.invalidate(appStartupProvider),
            ),
          );
        }
        return child ?? const SizedBox.shrink();
      },
    );
  }
}
