import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../discover/presentation/screens/discover_screen.dart';
import '../../../history/presentation/screens/trip_history_screen.dart';
import '../../../notifications/data/push_notification_service.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../../routes/presentation/screens/explore_routes_screen.dart';

/// Contenedor principal con navegación inferior de BusTrack.
class MainShellScreen extends StatefulWidget {
  final bool isDemoMode;
  final VoidCallback onLogout;

  const MainShellScreen({
    super.key,
    required this.isDemoMode,
    required this.onLogout,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  int _selectedIndex = 0;
  StreamSubscription<PushMessage>? _foregroundSubscription;
  StreamSubscription<PushMessage>? _openedSubscription;

  @override
  void initState() {
    super.initState();
    final push = PushNotificationService();
    _foregroundSubscription =
        push.foregroundMessages.listen(_showForegroundMessage);
    _openedSubscription = push.openedMessages.listen(_showOpenedMessage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = push.takePendingOpenedMessage();
      if (pending != null) _showOpenedMessage(pending);
    });
  }

  @override
  void dispose() {
    _foregroundSubscription?.cancel();
    _openedSubscription?.cancel();
    super.dispose();
  }

  void _showForegroundMessage(PushMessage message) {
    if (!mounted) return;
    final title = message.title;
    final body = message.body;
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          [if (title != null && title.isNotEmpty) title, body ?? '']
              .where((part) => part.isNotEmpty)
              .join(' · '),
        ),
      ),
    );
  }

  void _showOpenedMessage(PushMessage message) {
    if (!mounted) return;
    final title = message.title;
    final body = message.body;
    if ((title == null || title.isEmpty) && (body == null || body.isEmpty)) {
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title == null || title.isEmpty ? 'Notificación BusTrack' : title,
        ),
        content: Text(body ?? ''),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  void _goToExplore() => setState(() => _selectedIndex = 0);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          const ExploreRoutesScreen(),
          TripHistoryScreen(onExplore: _goToExplore),
          const DiscoverScreen(),
          ProfileScreen(
            isDemoMode: widget.isDemoMode,
            onLogout: widget.onLogout,
            onExplore: _goToExplore,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        backgroundColor: AppColors.surfaceWhite,
        indicatorColor: AppColors.tertiary,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore_rounded, color: AppColors.primary),
            label: 'Explorar',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_rounded),
            selectedIcon: Icon(Icons.history_rounded, color: AppColors.primary),
            label: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon:
                Icon(Icons.storefront_rounded, color: AppColors.primary),
            label: 'Descubrir',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded, color: AppColors.primary),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
