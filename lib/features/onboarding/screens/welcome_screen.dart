import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/core/services/app_settings_service.dart';
import 'package:digital_khetala_hisab_kitab/di/providers.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_logo.dart';

/// First-time onboarding / welcome screen.
///
/// Welcomes the user, explains the application's core capabilities,
/// and allows setting:
/// 1. Language (English vs Nepali)
/// 2. Date format / Calendar system (Bikram Sambat BS vs Gregorian AD)
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  late String _selectedLanguage;
  late CalendarSystem _selectedCalendar;

  @override
  void initState() {
    super.initState();
    _selectedLanguage = ref.read(localeProvider).languageCode;
    _selectedCalendar = ref.read(calendarSystemProvider);
  }

  Future<void> _handleGetStarted() async {
    final settingsService = ref.read(appSettingsServiceProvider);
    final newSettings = AppSettings(
      hasCompletedOnboarding: true,
      languageCode: _selectedLanguage,
      calendarSystem: _selectedCalendar,
    );

    await settingsService.saveSettings(newSettings);
    ref.read(hasCompletedOnboardingProvider.notifier).state = true;
    ref.read(localeProvider.notifier).state = Locale(_selectedLanguage);
    ref.read(calendarSystemProvider.notifier).state = _selectedCalendar;

    if (mounted) {
      context.go('/');
    }
  }

  void _handleSignIn() {
    context.push('/login');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isNepali = _selectedLanguage == 'ne';

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),

              // 1. Branded Header
              Center(
                child: Column(
                  children: [
                    const BrandedLogo(size: 84),
                    const SizedBox(height: 16),
                    Text(
                      'Hisab Kitab',
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      isNepali
                          ? 'डिजिटल खेतला हिसाब-किताब'
                          : 'Digital Farm Labor Accounting',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        isNepali ? '१००% अफलाइन खाता' : '100% Offline-First',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // 2. Guidelines Card
              Card(
                elevation: 0,
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isNepali ? 'यो एपले के गर्छ?' : 'What this app does:',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _FeatureRow(
                        icon: Icons.people_alt_outlined,
                        title: isNepali
                            ? 'खेतला (मजदुर) व्यवस्थापन'
                            : 'Agricultural Worker Ledger',
                        subtitle: isNepali
                            ? 'मजदुरहरूको नाम, सम्पर्क, र व्यक्तिगत हिसाब-किताब'
                            : 'Maintain worker records, phone numbers, and ledgers',
                      ),
                      const SizedBox(height: 10),
                      _FeatureRow(
                        icon: Icons.edit_calendar_outlined,
                        title: isNepali
                            ? 'दैनिक काम र ज्याला दर्ता'
                            : 'Record Work & Daily Attendance',
                        subtitle: isNepali
                            ? 'दिन, आधा दिन वा परिमाणको आधारमा स्वतः आम्दानी हिसाब'
                            : 'Full-day, half-day, or piece-rate with exact earnings',
                      ),
                      const SizedBox(height: 10),
                      _FeatureRow(
                        icon: Icons.payments_outlined,
                        title: isNepali
                            ? 'भुक्तानी र पेस्की हिसाब'
                            : 'Track Payments & Advances',
                        subtitle: isNepali
                            ? 'नगद भुक्तानी, पेस्की, र बाँकी रकमको स्पष्ट सारांश'
                            : 'Log cash advances, payments, and net balances',
                      ),
                      const SizedBox(height: 10),
                      _FeatureRow(
                        icon: Icons.cloud_sync_outlined,
                        title: isNepali
                            ? 'स्वतः क्लाउड ब्याकअप'
                            : 'Automatic Cloud Sync',
                        subtitle: isNepali
                            ? 'इन्टरनेट हुँदा स्वतः क्लाउडमा सुरक्षित हुन्छ'
                            : 'Direct cloud backup whenever connected',
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // 3. Option 1: Choose Language
              Text(
                isNepali ? '१. भाषा छान्नुहोस् (Language)' : '1. Choose Language',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(
                    value: 'ne',
                    label: Text('नेपाली (Nepali)'),
                    icon: Icon(Icons.language),
                  ),
                  ButtonSegment(
                    value: 'en',
                    label: Text('English'),
                    icon: Icon(Icons.language_outlined),
                  ),
                ],
                selected: {_selectedLanguage},
                onSelectionChanged: (selected) {
                  setState(() {
                    _selectedLanguage = selected.first;
                  });
                  ref.read(localeProvider.notifier).state =
                      Locale(_selectedLanguage);
                },
              ),

              const SizedBox(height: 20),

              // 4. Option 2: Choose Date / Calendar System
              Text(
                isNepali
                    ? '२. मिति प्रणाली छान्नुहोस् (Calendar System)'
                    : '2. Choose Date System',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<CalendarSystem>(
                segments: [
                  ButtonSegment(
                    value: CalendarSystem.bs,
                    label: Text(
                      isNepali
                          ? 'वि.सं. (नेपाली क्यालेन्डर)'
                          : 'Bikram Sambat (BS)',
                    ),
                    icon: const Icon(Icons.calendar_month),
                  ),
                  ButtonSegment(
                    value: CalendarSystem.ad,
                    label: Text(
                      isNepali ? 'ई.सं. (अंग्रेजी मिति)' : 'Gregorian (AD)',
                    ),
                    icon: const Icon(Icons.calendar_today_outlined),
                  ),
                ],
                selected: {_selectedCalendar},
                onSelectionChanged: (selected) {
                  setState(() {
                    _selectedCalendar = selected.first;
                  });
                  ref.read(calendarSystemProvider.notifier).state =
                      _selectedCalendar;
                },
              ),

              const SizedBox(height: 32),

              // 5. Action Buttons
              FilledButton.icon(
                onPressed: _handleGetStarted,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.arrow_forward),
                label: Text(
                  isNepali ? 'सुरु गर्नुहोस्' : 'Get Started',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // 6. Sign-in link for existing users
              Center(
                child: TextButton(
                  onPressed: _handleSignIn,
                  child: Text(
                    isNepali
                        ? 'पहिले नै खाता छ? साइन इन गर्नुहोस्'
                        : 'Already have an account? Sign In',
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;

  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
