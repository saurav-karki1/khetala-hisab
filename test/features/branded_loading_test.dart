import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_khetala_hisab_kitab/core/theme/app_theme.dart';
import 'package:digital_khetala_hisab_kitab/data/local/app_database.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_loading_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_logo.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/loading_error_views.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';
import 'package:digital_khetala_hisab_kitab/main.dart';

void main() {
  group('BrandedLogo Widget Tests', () {
    testWidgets('renders BrandedLogo with custom painter', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(child: BrandedLogo(size: 100, animate: false)),
          ),
        ),
      );

      expect(find.byType(BrandedLogo), findsOneWidget);
      expect(find.byType(CustomPaint), findsWidgets);
    });

    testWidgets(
      'respects reduced-motion preference (disableAnimations = true)',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                body: Center(child: BrandedLogo(size: 120, animate: true)),
              ),
            ),
          ),
        );

        expect(find.byType(BrandedLogo), findsOneWidget);
        // Pump a frame to verify no active ticking or crashes occur
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byType(BrandedLogo), findsOneWidget);
      },
    );
  });

  group('BrandedLoadingScreen Widget Tests', () {
    testWidgets('displays title, tagline, progress bar, and default message', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: BrandedLoadingScreen(animate: false),
        ),
      );

      await tester.pump();

      expect(find.text('Digital Khetala Hisab-Kitab'), findsOneWidget);
      expect(find.text('Offline Agricultural Accounting'), findsOneWidget);
      expect(find.text('Preparing your ledger...'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.byType(BrandedLogo), findsOneWidget);
    });

    testWidgets('displays Nepali localization when locale is ne', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('ne'),
          home: BrandedLoadingScreen(animate: false),
        ),
      );

      await tester.pump();

      expect(find.text('Digital Khetala Hisab-Kitab'), findsOneWidget);
      expect(find.text('अफलाइन कृषि हिसाब-किताब'), findsOneWidget);
      expect(find.text('खाता तयार हुँदैछ...'), findsOneWidget);
    });

    testWidgets('displays custom status message when provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: BrandedLoadingScreen(
            message: 'Synchronizing records with cloud...',
            animate: false,
          ),
        ),
      );

      await tester.pump();

      expect(find.text('Synchronizing records with cloud...'), findsOneWidget);
    });

    testWidgets('renders properly under dark theme', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const BrandedLoadingScreen(animate: false),
        ),
      );

      await tester.pump();

      expect(find.text('Digital Khetala Hisab-Kitab'), findsOneWidget);
      expect(find.byType(BrandedLoadingScreen), findsOneWidget);
    });
  });

  group('Themed LoadingView Tests', () {
    testWidgets(
      'renders branded CircularProgressIndicator with localized text',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: Locale('en'),
            home: Scaffold(body: LoadingView()),
          ),
        );

        expect(find.byType(LoadingView), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Loading data...'), findsOneWidget);
      },
    );

    testWidgets('renders custom message in LoadingView', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale('en'),
          home: Scaffold(
            body: LoadingView(message: 'Restoring from JSON backup...'),
          ),
        ),
      );

      expect(find.text('Restoring from JSON backup...'), findsOneWidget);
    });
  });

  group('Application Startup Transition Tests', () {
    testWidgets('app transitions from startup loading state to dashboard', (
      tester,
    ) async {
      final db = AppDatabase.inMemory();
      addTearDown(db.close);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWith((ref) async {
              ref.onDispose(db.close);
              return db;
            }),
            hasCompletedOnboardingProvider.overrideWith((ref) => true),
            localeProvider.overrideWith((ref) => const Locale('en')),
          ],
          child: const DigitalKhetalaApp(),
        ),
      );

      // Wait for async database initialization and household stream to resolve
      await tester.pumpAndSettle();

      // Dashboard elements must be visible
      expect(find.text('Digital Khetala Hisab Kitab'), findsWidgets);
      expect(find.text('Active Workers'), findsOneWidget);
      expect(find.text('Quick Actions'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
    });
  });
}
