import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:digital_khetala_hisab_kitab/features/auth/screens/register_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/auth/screens/sign_in_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/conflicts/screens/conflict_resolution_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/dashboard/screens/dashboard_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/onboarding/screens/welcome_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/payments/screens/record_payment_screen.dart';
// Produce Management is temporarily disabled/commented out until its requirements are finalized.
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/add_edit_delivery_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/add_edit_merchant_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/merchant_detail_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/merchant_list_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/produce_dashboard_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/produce_reports_screen.dart';
// import 'package:digital_khetala_hisab_kitab/features/produce/screens/settlement_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/reports/screens/worker_statement_preview_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/settings/screens/audit_log_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/settings/screens/settings_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/shared/widgets/app_scaffold.dart';
import 'package:digital_khetala_hisab_kitab/features/transactions/screens/transaction_history_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/work_entries/screens/record_work_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/work_types/screens/add_edit_work_type_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/work_types/screens/manage_rate_overrides_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/work_types/screens/work_types_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/screens/add_edit_worker_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/screens/worker_details_screen.dart';
import 'package:digital_khetala_hisab_kitab/features/workers/screens/worker_list_screen.dart';

/// Factory creating a GoRouter instance. Allows isolated routers per test.
GoRouter createAppRouter({
  String initialLocation = '/',
  GlobalKey<NavigatorState>? rootNavigatorKey,
  bool Function()? checkHasCompletedOnboarding,
}) {
  final rootNavKey =
      rootNavigatorKey ?? GlobalKey<NavigatorState>(debugLabel: 'root');

  return GoRouter(
    navigatorKey: rootNavKey,
    initialLocation: initialLocation,
    redirect: (context, state) {
      if (checkHasCompletedOnboarding != null &&
          !checkHasCompletedOnboarding()) {
        final loc = state.matchedLocation;
        if (loc != '/welcome' && loc != '/login' && loc != '/register') {
          return '/welcome';
        }
      }
      return null;
    },
    routes: [
      // -------------------------------------------------------------------------
      // Main Tabbed Shell
      // -------------------------------------------------------------------------
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return AppScaffold(navigationShell: navigationShell);
        },
        branches: [
          // Tab 0: Dashboard
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const DashboardScreen(),
              ),
            ],
          ),

          // Tab 1: Workers
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/workers',
                builder: (context, state) => const WorkerListScreen(),
              ),
            ],
          ),

          // Tab 2: Work Types
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/work-types',
                builder: (context, state) => const WorkTypesScreen(),
              ),
            ],
          ),

          // Tab 3: Transactions (Produce Management is temporarily commented out)
          // StatefulShellBranch(
          //   routes: [
          //     GoRoute(
          //       path: '/produce',
          //       builder: (context, state) => const ProduceDashboardScreen(),
          //     ),
          //   ],
          // ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/transactions',
                builder: (context, state) {
                  final workerId = state.uri.queryParameters['workerId'];
                  return TransactionHistoryScreen(initialWorkerId: workerId);
                },
              ),
            ],
          ),

          // Tab 4: Settings
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),

      // -------------------------------------------------------------------------
      // Pushed Screens (on top of bottom nav)
      // -------------------------------------------------------------------------

      // Add Worker
      GoRoute(
        path: '/workers/add',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const AddEditWorkerScreen(),
      ),

      // Worker Details
      GoRoute(
        path: '/workers/:id',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return WorkerDetailsScreen(workerId: id);
        },
      ),

      // Edit Worker
      GoRoute(
        path: '/workers/:id/edit',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return AddEditWorkerScreen(workerId: id);
        },
      ),

      // Worker Statement PDF Preview & Export
      GoRoute(
        path: '/workers/:id/statement',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return WorkerStatementPreviewScreen(workerId: id);
        },
      ),

      // Record Work
      GoRoute(
        path: '/work-entries/record',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final workerId = state.uri.queryParameters['workerId'];
          return RecordWorkScreen(initialWorkerId: workerId);
        },
      ),

      // Record Payment
      GoRoute(
        path: '/payments/record',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final workerId = state.uri.queryParameters['workerId'];
          return RecordPaymentScreen(initialWorkerId: workerId);
        },
      ),

      // Add Work Type
      GoRoute(
        path: '/work-types/add',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const AddEditWorkTypeScreen(),
      ),

      // Edit Work Type
      GoRoute(
        path: '/work-types/:id/edit',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return AddEditWorkTypeScreen(workTypeId: id);
        },
      ),

      // Manage Rate Overrides
      GoRoute(
        path: '/work-types/:id/overrides',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final name = state.uri.queryParameters['name'] ?? 'Work Type';
          return ManageRateOverridesScreen(workTypeId: id, workTypeName: name);
        },
      ),

      // Audit Trail Log
      GoRoute(
        path: '/audit-logs',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const AuditLogScreen(),
      ),

      // Conflict Resolution Screen
      GoRoute(
        path: '/conflicts',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const ConflictResolutionScreen(),
      ),

      // Auth: Sign In
      GoRoute(
        path: '/login',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const SignInScreen(),
      ),

      // Auth: Register
      GoRoute(
        path: '/register',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const RegisterScreen(),
      ),

      // Welcome / Onboarding
      GoRoute(
        path: '/welcome',
        parentNavigatorKey: rootNavKey,
        builder: (context, state) => const WelcomeScreen(),
      ),

      // Transaction History route moved back to Tab 3 in the bottom navigation shell above.
      // GoRoute(
      //   path: '/transactions',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final workerId = state.uri.queryParameters['workerId'];
      //     return TransactionHistoryScreen(initialWorkerId: workerId);
      //   },
      // ),

      // Produce Management routes are temporarily commented out until its requirements are finalized.
      // // Produce Merchants List
      // GoRoute(
      //   path: '/produce/merchants',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) => const MerchantListScreen(),
      // ),
      //
      // // Add Produce Merchant
      // GoRoute(
      //   path: '/produce/merchants/add',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) => const AddEditMerchantScreen(),
      // ),
      //
      // // Produce Merchant Details
      // GoRoute(
      //   path: '/produce/merchants/:id',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final id = state.pathParameters['id']!;
      //     return MerchantDetailScreen(merchantId: id);
      //   },
      // ),
      //
      // // Edit Produce Merchant
      // GoRoute(
      //   path: '/produce/merchants/:id/edit',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final id = state.pathParameters['id']!;
      //     return AddEditMerchantScreen(merchantId: id);
      //   },
      // ),
      //
      // // Record Produce Delivery
      // GoRoute(
      //   path: '/produce/deliveries/add',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final merchantId = state.uri.queryParameters['merchantId'];
      //     return AddEditDeliveryScreen(initialMerchantId: merchantId);
      //   },
      // ),
      //
      // // Produce Settlement
      // GoRoute(
      //   path: '/produce/settlement',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final merchantId = state.uri.queryParameters['merchantId'];
      //     return SettlementScreen(initialMerchantId: merchantId);
      //   },
      // ),
      //
      // // Produce Reports
      // GoRoute(
      //   path: '/produce/reports',
      //   parentNavigatorKey: rootNavKey,
      //   builder: (context, state) {
      //     final merchantId = state.uri.queryParameters['merchantId'];
      //     return ProduceReportsScreen(initialMerchantId: merchantId);
      //   },
      // ),
    ],
  );
}

/// Global GoRouter instance used in production runtime.
final GoRouter appRouter = createAppRouter();
