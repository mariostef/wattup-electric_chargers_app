import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

// ------------------ Auth ------------------
import '../features/auth/login_page.dart';
import '../features/auth/sign_in_page.dart';
import '../features/auth/create_account_page.dart';

// ------------------ Station search ------------------
import '../features/station_selection/station_selection.dart';

// ------------------ Tabs ------------------
import '../features/map/map.dart';
import '../features/saved/saved_screen.dart';
import '../features/transaction_history/transaction_history.dart';
import '../data/transactions/tx.dart';
import '../features/profile/profile_page.dart';

// ------------------ Charging / Booking (flows) ------------------
import '../features/charging_session/charging_session_screen.dart';
import '../features/charging_complete/charging_complete_screen.dart';
import '../features/booking/booking_screen.dart';
import '../features/booking/booking_success_screen.dart';
import '../features/payment/payment_screen.dart';
import '../features/rating/rating_screen.dart';
import '../features/bookings/my_bookings_screen.dart';

// ------------------ History details / stats ------------------
import '../features/transaction_details/transaction_details.dart';
import '../features/statistics/statistics.dart';

// ------------------ Profile subpages ------------------
import '../features/profile/help_page.dart';
import '../features/profile/contact_support_page.dart';

// Bottom nav widget (used by TabsScaffold)
import '../shared/widgets/app_bottom_nav.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/login',
  routes: [
    // ✅ FIX: handle "/" so it never crashes
    GoRoute(path: '/', redirect: (_, __) => '/login'),

    // ------------------ AUTH (no bottom nav) ------------------
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: LoginPage()),
    ),
    GoRoute(
      path: '/sign-in',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: SignInPage()),
    ),
    GoRoute(
      path: '/create-account',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: CreateAccountPage()),
    ),

    // ------------------ TABS SHELL (keeps state, instant) ------------------
    StatefulShellRoute.indexedStack(
      builder: (context, state, navigationShell) {
        return _TabsScaffold(navigationShell: navigationShell);
      },
      branches: [
        // 0) MAP
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/map',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: MapPage()),
              routes: [
                GoRoute(
                  path: 'stations', // => /map/stations
                  pageBuilder: (context, state) =>
                      const NoTransitionPage(child: StationSelection()),
                ),
              ],
            ),
          ],
        ),

        // 1) SAVED
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/saved',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: SavedScreen()),
            ),
          ],
        ),

        // 2) HISTORY
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/history',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: TransactionHistoryPage()),
            ),
          ],
        ),

        // 3) PROFILE
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: '/profile',
              pageBuilder: (context, state) =>
                  const NoTransitionPage(child: ProfilePage()),
            ),
          ],
        ),
      ],
    ),

    // ------------------ FLOWS (outside tabs) ------------------
    GoRoute(
      path: '/booking',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: BookingScreen()),
    ),
    GoRoute(
      path: '/my-bookings',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: MyBookingsScreen()),
    ),
    GoRoute(
      path: '/booking_success',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: BookingSuccessScreen()),
    ),
    GoRoute(
      path: '/session',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: ChargingSessionScreen()),
    ),
    GoRoute(
      path: '/charging_complete',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: ChargingCompleteScreen()),
    ),
    GoRoute(
      path: '/payment',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: PaymentScreen()),
    ),
    GoRoute(
      path: '/rating',
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: RatingScreen()),
    ),

    // ------------------ HISTORY DETAILS / STATS (outside tabs) ------------------
    GoRoute(
      path: '/transaction-details',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) {
        final extra = state.extra;
        if (extra is Tx) {
          return NoTransitionPage(child: TransactionDetailsPage(tx: extra));
        }
        return const NoTransitionPage(
          child: Scaffold(
            body: Center(child: Text('Error: No transaction data')),
          ),
        );
      },
    ),
    GoRoute(
      path: '/statistics',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) {
        final extra = state.extra;
        final initial = (extra is TxFilter) ? extra : TxFilter.thisMonth();
        return NoTransitionPage(child: StatisticsPage(initialFilter: initial));
      },
    ),

    // ------------------ PROFILE SUBPAGES (outside tabs) ------------------
    GoRoute(
      path: '/help',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: HelpPage()),
    ),
    GoRoute(
      path: '/contact-support',
      parentNavigatorKey: _rootNavigatorKey,
      pageBuilder: (context, state) =>
          const NoTransitionPage(child: ContactSupportPage()),
    ),
  ],
);

class _TabsScaffold extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const _TabsScaffold({required this.navigationShell});

  int _currentIndexFromLocation(BuildContext context) {
    final loc = GoRouterState.of(context).uri.toString();
    if (loc.startsWith('/saved')) return 1;
    if (loc.startsWith('/history')) return 2;
    if (loc.startsWith('/profile')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final idx = _currentIndexFromLocation(context);

    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: AppBottomNav(
        currentIndex: idx,
        onTap: (i) {
          navigationShell.goBranch(
            i,
            initialLocation: i == navigationShell.currentIndex,
          );
        },
      ),
    );
  }
}
