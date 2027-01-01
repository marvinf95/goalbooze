import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class ScaffoldWithBottomNav extends StatelessWidget {
  final Widget child;

  const ScaffoldWithBottomNav({super.key, required this.child});

  static const _paths = ['/', '/rules', '/history'];

  @override
  Widget build(BuildContext context) {
    final location = GoRouterState.of(context).uri.path;
    final index = switch (location) {
      _ when location.startsWith('/rules') => 1,
      _ when location.startsWith('/history') => 2,
      _ => 0,
    };

    // Android's back button returns to the start tab before leaving the app.
    return PopScope(
      canPop: location == '/',
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) context.go('/');
      },
      child: Scaffold(
        body: child,
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => context.go(_paths[i]),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.sports_soccer),
              label: 'Spiel',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Regeln',
            ),
            NavigationDestination(icon: Icon(Icons.history), label: 'Verlauf'),
          ],
        ),
      ),
    );
  }
}
