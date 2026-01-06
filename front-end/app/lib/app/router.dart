import 'package:go_router/go_router.dart';
import '../features/location/location_permission_screen.dart';
import '../features/map/map_screen.dart';

final GoRouter appRouter = GoRouter(
  initialLocation: '/location',
  routes: [
    GoRoute(
      path: '/location',
      builder: (context, state) => const LocationPermissionScreen(),
    ),
    GoRoute(
      path: '/map',
      builder: (context, state) => const MapScreen(),
    ),
  ],
);
