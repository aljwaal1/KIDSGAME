import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'games/letter_bubbles_page.dart';
import 'games/sliding_puzzle_page.dart';
import 'games/tic_tac_toe_page.dart';
import 'screens/developer_page.dart';
import 'screens/home_page.dart';
import 'services/score_service.dart';
import 'services/sound_service.dart';
import 'theme/app_theme.dart';
import 'widgets/sound_level_button.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait(<Future<void>>[
    SoundService.instance.init(),
    ScoreService.instance.init(),
  ]);
  runApp(const KidsGamesArenaApp());
}

class KidsGamesArenaApp extends StatefulWidget {
  const KidsGamesArenaApp({super.key});

  @override
  State<KidsGamesArenaApp> createState() => _KidsGamesArenaAppState();
}

class _KidsGamesArenaAppState extends State<KidsGamesArenaApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    final state = binding.lifecycleState;
    unawaited(SoundService.instance
        .setForeground(state == null || state == AppLifecycleState.resumed));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(SoundService.instance
        .setForeground(state == AppLifecycleState.resumed));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(SoundService.instance.setForeground(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'ملعب الأطفال',
      locale: const Locale('ar'),
      supportedLocales: const <Locale>[Locale('ar'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: buildAppTheme(),
      home: const Directionality(
        textDirection: TextDirection.rtl,
        child: GamesHome(),
      ),
    );
  }
}

class GamesHome extends StatefulWidget {
  const GamesHome({super.key});

  @override
  State<GamesHome> createState() => _GamesHomeState();
}

class _GamesHomeState extends State<GamesHome> {
  int tab = 0;

  void _selectTab(int index) {
    SoundService.instance.play('click.wav');
    setState(() => tab = index);
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> pages = <Widget>[
      HomeGamesPage(onSelectGame: _selectTab),
      const TicTacToePage(),
      const SlidingPuzzlePage(),
      const BubbleLettersPage(),
      const DeveloperPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('ملعب الأطفال'),
        actions: const <Widget>[
          SoundLevelButton(),
          SizedBox(width: 4),
        ],
      ),
      body: pages[tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: _selectTab,
        destinations: const <NavigationDestination>[
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'الرئيسية'),
          NavigationDestination(
              icon: Icon(Icons.grid_3x3_outlined),
              selectedIcon: Icon(Icons.grid_3x3_rounded),
              label: 'إكس أو'),
          NavigationDestination(
              icon: Icon(Icons.extension_outlined),
              selectedIcon: Icon(Icons.extension_rounded),
              label: 'البزل'),
          NavigationDestination(
              icon: Icon(Icons.bubble_chart_outlined),
              selectedIcon: Icon(Icons.bubble_chart_rounded),
              label: 'الحروف'),
          NavigationDestination(
              icon: Icon(Icons.build_outlined),
              selectedIcon: Icon(Icons.build_rounded),
              label: 'الفحص'),
        ],
      ),
    );
  }
}
