import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:digital_khetala_hisab_kitab/core/theme/app_theme.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/onboarding/screens/welcome_screen.dart';

void main() {
  testWidgets('WelcomeScreen renders branded header, guidelines, and options', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify title and subtitle
    expect(find.text('Hisab Kitab'), findsOneWidget);
    expect(find.text('१००% अफलाइन खाता'), findsOneWidget);

    // Verify guideline rows
    expect(find.text('यो एपले के गर्छ?'), findsOneWidget);
    expect(find.text('खेतला (मजदुर) व्यवस्थापन'), findsOneWidget);
    expect(find.text('दैनिक काम र ज्याला दर्ता'), findsOneWidget);
    expect(find.text('स्वतः क्लाउड ब्याकअप'), findsOneWidget);

    // Verify language option
    expect(find.text('१. भाषा छान्नुहोस् (Language)'), findsOneWidget);
    expect(find.text('नेपाली (Nepali)'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    // Verify date system option
    expect(find.text('२. मिति प्रणाली छान्नुहोस् (Calendar System)'), findsOneWidget);
    expect(find.text('वि.सं. (नेपाली क्यालेन्डर)'), findsOneWidget);
    expect(find.text('ई.सं. (अंग्रेजी मिति)'), findsOneWidget);

    // Verify Get Started CTA
    expect(find.text('सुरु गर्नुहोस्'), findsOneWidget);
  });

  testWidgets('Switching language updates UI text immediately', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const WelcomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap English
    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    // UI text should now be English
    expect(find.text('What this app does:'), findsOneWidget);
    expect(find.text('1. Choose Language'), findsOneWidget);
    expect(find.text('2. Choose Date System'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);
  });
}
