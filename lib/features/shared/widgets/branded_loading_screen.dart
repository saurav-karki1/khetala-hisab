import 'package:flutter/material.dart';

import 'package:digital_khetala_hisab_kitab/features/shared/widgets/branded_logo.dart';
import 'package:digital_khetala_hisab_kitab/l10n/app_localizations.dart';

/// A polished, full-screen or embedded branded loading view for
/// Digital Khetala Hisab-Kitab.
///
/// Combines the animated agricultural bookkeeping emblem with the app title,
/// localized tagline, and an indeterminate green progress track.
///
/// Uses standard Flutter animations and respects OS accessibility / reduced-motion.
class BrandedLoadingScreen extends StatelessWidget {
  /// Optional localized status message (e.g. "Preparing your ledger...").
  /// Defaults to localized [AppLocalizations.preparingLedger].
  final String? message;

  /// Whether this view is embedded inline rather than occupying a full scaffold.
  final bool isInline;

  /// Whether the logo should animate.
  final bool animate;

  const BrandedLoadingScreen({
    super.key,
    this.message,
    this.isInline = false,
    this.animate = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);

    final content = Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 1. Animated Agricultural Emblem
            BrandedLogo(size: 130, animate: animate),
            const SizedBox(height: 20),

            // 2. Application Title
            Text(
              'Digital Khetala Hisab-Kitab',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
                letterSpacing: 0.3,
              ),
            ),
            const SizedBox(height: 6),

            // 3. Localized Tagline
            Text(
              l10n.appTagline,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 28),

            // 4. Subtle, Smooth Progress Track
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: SizedBox(
                width: 150,
                height: 4,
                child: LinearProgressIndicator(
                  color: theme.colorScheme.primary,
                  backgroundColor: theme.colorScheme.primaryContainer
                      .withValues(alpha: 0.4),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 5. Localized Status Message
            Text(
              message ?? l10n.preparingLedger,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    if (isInline) {
      return content;
    }

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(child: content),
    );
  }
}
