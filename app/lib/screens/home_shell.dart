import 'package:flutter/material.dart';

import '../core/config.dart';
import '../core/format.dart';
import '../core/session.dart';
import '../core/theme.dart';
import '../widgets/ui.dart';
import 'plans/plan_list_screen.dart';
import 'subscriptions/subscription_list_screen.dart';

/// Bottom navigation on phones, navigation rail on tablets/desktop.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  static const _destinations = [
    (Icons.restaurant_menu_outlined, Icons.restaurant_menu, 'Plans'),
    (Icons.receipt_long_outlined, Icons.receipt_long, 'Subscriptions'),
    (Icons.person_outline, Icons.person, 'Account'),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = [const PlanListScreen(), const SubscriptionListScreen(), const AccountScreen()];
    final body = IndexedStack(index: _index, children: pages);

    return LayoutBuilder(builder: (context, c) {
      if (c.maxWidth >= 840) {
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Icon(Icons.lunch_dining_outlined, color: AppColors.accent, size: 28),
              ),
              destinations: [
                for (final d in _destinations)
                  NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: body),
          ]),
        );
      }
      return Scaffold(
        body: body,
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
          child: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final d in _destinations)
                NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
            ],
          ),
        ),
      );
    });
  }
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = session.user!;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: Constrained(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Panel(
            child: Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: AppColors.accentSoft,
                child: Text(user.fullName[0].toUpperCase(),
                    style: const TextStyle(color: AppColors.accent, fontWeight: FontWeight.w600, fontSize: 20)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(user.fullName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  Text(user.email, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                ]),
              ),
              Pill(label(user.role)),
            ]),
          ),
          const SectionLabel('Details'),
          Panel(
            child: Column(children: [
              InfoRow('Phone', user.phone ?? '—'),
              InfoRow('Server', AppConfig.apiUrl),
            ]),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () async {
              if (await confirmDialog(context, title: 'Sign out?', message: 'You can sign back in anytime.', confirm: 'Sign out')) {
                session.logout();
              }
            },
            icon: const Icon(Icons.logout, size: 18),
            label: const Text('Sign out'),
          ),
        ]),
      ),
    );
  }
}
