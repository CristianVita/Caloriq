import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../domain/activity.dart';
import '../domain/preferences.dart';
import '../platform/notifications.dart';
import 'activity_screen.dart';
import 'app_scope.dart';
import 'diary_screen.dart';
import 'progress_screen.dart';
import 'settings_screen.dart';
import 'theme.dart';
import 'today_screen.dart';

class CaloriqApp extends StatelessWidget {
  const CaloriqApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) => AppScope(
    services: services,
    child: DynamicColorBuilder(
      builder: (lightDynamic, darkDynamic) => ValueListenableBuilder(
        valueListenable: services.preferences,
        builder: (context, preferences, _) => MaterialApp(
          title: 'Caloriq',
          debugShowCheckedModeBanner: false,
          theme: caloriqTheme(Brightness.light, preferences.useDynamicColor ? lightDynamic : null),
          darkTheme: caloriqTheme(Brightness.dark, preferences.useDynamicColor ? darkDynamic : null),
          themeMode: switch (preferences.theme) {
            AppTheme.system => ThemeMode.system,
            AppTheme.light => ThemeMode.light,
            AppTheme.dark => ThemeMode.dark,
          },
          // The texts are English; the locale only sets how dates and numbers look.
          supportedLocales: const [Locale('en'), Locale('ro')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: const AppShell(),
        ),
      ),
    ),
  );
}

/// The four tabs. Each keeps its own history; the navigation bar (a rail on
/// wide screens) stays visible above it.
class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _tabs = [
    (label: 'Today', icon: Icons.restaurant_outlined, selected: Icons.restaurant),
    (label: 'Diary', icon: Icons.calendar_month_outlined, selected: Icons.calendar_month),
    (label: 'Progress', icon: Icons.insights_outlined, selected: Icons.insights),
    (label: 'Settings', icon: Icons.settings_outlined, selected: Icons.settings),
  ];

  final _navigators = List.generate(_tabs.length, (_) => GlobalKey<NavigatorState>());
  final _visited = {0};
  var _current = 0;
  late final _observers = List.generate(_tabs.length, (_) => _HistoryObserver(_historyChanged));

  Notifications? _notifications;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_notifications != null) return;
    _notifications = AppScope.of(context).notifications;
    _notifications?.answer.addListener(_answered);
    // The app may have been opened by the answer.
    WidgetsBinding.instance.addPostFrameCallback((_) => _answered());
  }

  @override
  void dispose() {
    _notifications?.answer.removeListener(_answered);
    super.dispose();
  }

  Future<void> _answered() async {
    final answer = _notifications?.answer.value;
    if (answer == null || !mounted) return;
    _notifications!.answer.value = null;
    final activityLog = AppScope.of(context).activities;
    final entry = await activityLog.byId(answer.entryId);
    // Already confirmed or removed in the app.
    final navigator = _navigators[_current].currentState;
    if (entry == null || entry.done || navigator == null) return;
    if (answer.didNotGo) {
      await activityLog.delete(entry.id);
      return;
    }
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => ActivityScreen(
          date: entry.date,
          activity: activities.where((a) => a.id == entry.activityId).firstOrNull,
          entry: entry,
        ),
      ),
    );
  }

  void _historyChanged() {
    // Routes change while widgets are building, so update afterwards.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  void _select(int index) {
    if (index == _current) {
      _navigators[index].currentState?.popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _current = index;
        _visited.add(index);
      });
    }
  }

  /// Back pops the current tab; at a tab's root it returns to Today.
  Future<void> _back() async {
    final popped = await _navigators[_current].currentState?.maybePop() ?? false;
    if (!popped && _current != 0) _select(0);
  }

  // Its own messenger, so a snackbar sits inside the tab and pushes the "+" button up.
  Widget _tab(int index) => ScaffoldMessenger(
    child: Navigator(
      key: _navigators[index],
      observers: [_observers[index]],
      onGenerateRoute: (_) => MaterialPageRoute<void>(
        builder: (_) => switch (index) {
          0 => const TodayScreen(),
          1 => const DiaryScreen(),
          2 => const ProgressScreen(),
          _ => const SettingsScreen(),
        },
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 600;
    final body = IndexedStack(
      index: _current,
      children: [
        for (var i = 0; i < _tabs.length; i++)
          // A hidden tab neither animates nor takes keyboard focus.
          TickerMode(
            enabled: i == _current,
            child: ExcludeFocus(excluding: i != _current, child: _visited.contains(i) ? _tab(i) : const SizedBox()),
          ),
      ],
    );
    final canLeave = _current == 0 && !(_navigators[0].currentState?.canPop() ?? false);
    return PopScope(
      canPop: canLeave,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      // The tabs' own navigators must not decide whether Android hands us "back".
      child: NotificationListener<NavigationNotification>(
        onNotification: (_) => true,
        child: Scaffold(
          body: wide
              ? Row(
                  children: [
                    NavigationRail(
                      selectedIndex: _current,
                      onDestinationSelected: _select,
                      labelType: NavigationRailLabelType.all,
                      destinations: [
                        for (final tab in _tabs)
                          NavigationRailDestination(
                            icon: Icon(tab.icon),
                            selectedIcon: Icon(tab.selected),
                            label: Text(tab.label),
                          ),
                      ],
                    ),
                    Expanded(child: body),
                  ],
                )
              : body,
          bottomNavigationBar: wide
              ? null
              : NavigationBar(
                  selectedIndex: _current,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final tab in _tabs)
                      NavigationDestination(icon: Icon(tab.icon), selectedIcon: Icon(tab.selected), label: tab.label),
                  ],
                ),
        ),
      ),
    );
  }
}

class _HistoryObserver extends NavigatorObserver {
  _HistoryObserver(this.changed);

  final VoidCallback changed;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => changed();

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => changed();

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => changed();
}
