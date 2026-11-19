import 'package:flutter/material.dart';
import 'package:focus_website/ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import 'screens.dart';
import 'tasks_screen.dart';
import 'sound.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = AppStore();
  await store.load();
  runApp(ChangeNotifierProvider.value(value: store, child: const App()));
}

// ---------------------------------------------------------------------
// Pure black & white theme (dark by default, light available)
// ---------------------------------------------------------------------
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final bg = dark ? Colors.black : Colors.white;
  final fg = dark ? Colors.white : Colors.black;
  final muted = dark ? const Color(0xFF8A8A8A) : const Color(0xFF737373);
  final line = dark ? const Color(0xFF262626) : const Color(0xFFE5E5E5);
  final panel = dark ? const Color(0xFF0D0D0D) : const Color(0xFFF7F7F7);

  final scheme = ColorScheme(
    brightness: b,
    primary: fg,
    onPrimary: bg,
    secondary: muted,
    onSecondary: bg,
    error: fg,
    onError: bg,
    surface: bg,
    onSurface: fg,
    onSurfaceVariant: muted,
    outline: line,
    outlineVariant: line,
    surfaceContainerLowest: bg,
    surfaceContainerLow: panel,
    surfaceContainer: panel,
    surfaceContainerHigh: panel,
    surfaceContainerHighest: panel,
  );

  final base = ThemeData(brightness: b);
  final radius = BorderRadius.circular(14);

  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    canvasColor: bg,
    dividerColor: line,
    splashColor: Colors.transparent,
    highlightColor: fg.withValues(alpha: 0.05),
    hoverColor: fg.withValues(alpha: 0.04),
    textTheme: base.textTheme.apply(
      fontFamily: GoogleFonts.inter().fontFamily,
      bodyColor: fg,
      displayColor: fg,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: line),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: panel,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      labelStyle: TextStyle(color: muted),
      hintStyle: TextStyle(color: muted),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide(color: fg, width: 1.4),
      ),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: fg),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: fg,
        foregroundColor: bg,
        shape: RoundedRectangleBorder(borderRadius: radius),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: fg),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(foregroundColor: fg),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 68,
      indicatorColor: fg,
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected) ? bg : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: states.contains(WidgetState.selected) ? fg : muted,
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: fg,
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(color: bg, fontSize: 12),
    ),
  );
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.select<AppStore, bool>((s) => s.dark);
    return MaterialApp(
      title: 'Focus',
      debugShowCheckedModeBanner: false,
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      builder: (context, child) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) => primeAudio(),
        child: child,
      ),
      home: const Shell(),
    );
  }
}

// ---------------------------------------------------------------------
// Responsive shell: sidebar on wide screens, bottom bar on narrow ones
// ---------------------------------------------------------------------
class _Nav {
  const _Nav(this.label, this.icon, this.activeIcon, this.title, this.subtitle);
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String title;
  final String subtitle;
}

const _navs = [
  _Nav('Timer', Icons.timer_outlined, Icons.timer_rounded, 'Focus',
      'Deep work, one session at a time.'),
  _Nav('Path', Icons.route_outlined, Icons.route_rounded, 'Learning Path',
      'Everything you plan to master.'),
  _Nav('Tasks', Icons.checklist_outlined, Icons.checklist_rounded, 'To-Do',
      'Plan each day and tick it off.'),
  _Nav('Dashboard', Icons.bar_chart_outlined, Icons.bar_chart_rounded,
      'Dashboard', 'Your time, visualised.'),
  _Nav('History', Icons.history_outlined, Icons.history_rounded, 'History',
      'Every session, from start to finish.'),
];

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int index = 0;

  static const pages = [
    TimerScreen(),
    PathScreen(),
    TasksScreen(),
    DashboardScreen(),
    HistoryScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final store = context.watch<AppStore>();
    final wide = MediaQuery.sizeOf(context).width >= 880;
    final nav = _navs[index];
    final compact = MediaQuery.sizeOf(context).height < 640;

    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(24, compact ? 12 : 28, 12, compact ? 8 : 16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          nav.title,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: compact ? 24 : 32,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.5,
                            color: c.onSurface,
                          ),
                        ),
                        if (!compact) ...[
                          const SizedBox(height: 4),
                          Text(
                            nav.subtitle,
                            style: TextStyle(color: c.onSurfaceVariant),
                          ),
                        ],
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: store.dark ? 'Light mode' : 'Dark mode',
                    onPressed: store.toggleTheme,
                    icon: Icon(
                      store.dark
                          ? Icons.light_mode_outlined
                          : Icons.dark_mode_outlined,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: IndexedStack(index: index, children: pages)),
          ],
        ),
      ),
    );

    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Container(
              width: 248,
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 24),
              decoration: BoxDecoration(
                border: Border(right: BorderSide(color: c.outline)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: c.primary,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Icon(Icons.circle, size: 10, color: c.onPrimary),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'FOCUS',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 4,
                          color: c.onSurface,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 40),
                  for (var i = 0; i < _navs.length; i++)
                    _SideTile(
                      nav: _navs[i],
                      selected: i == index,
                      onTap: () => setState(() => index = i),
                    ),
                  const Spacer(),
                  Divider(height: 1, color: c.outline),
                  const SizedBox(height: 20),
                  const Credit(),
                  const SizedBox(height: 18),
                  Text(
                    'Private  ·  stored on this device',
                    style: TextStyle(fontSize: 11, color: c.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            Expanded(child: SafeArea(child: content)),
          ],
        ),
      );
    }

    return Scaffold(
      body: SafeArea(child: content),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: c.outline)),
        ),
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => setState(() => index = i),
          destinations: [
            for (final n in _navs)
              NavigationDestination(
                icon: Icon(n.icon),
                selectedIcon: Icon(n.activeIcon),
                label: n.label,
              ),
          ],
        ),
      ),
    );
  }
}

class _SideTile extends StatelessWidget {
  const _SideTile({
    required this.nav,
    required this.selected,
    required this.onTap,
  });

  final _Nav nav;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final fg = selected ? c.onPrimary : c.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? c.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Icon(selected ? nav.activeIcon : nav.icon, size: 20, color: fg),
                const SizedBox(width: 12),
                Text(
                  nav.label,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}