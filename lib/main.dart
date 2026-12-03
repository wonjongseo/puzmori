import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';

import 'core/ads.dart';
import 'core/feedback.dart';
import 'core/garden_art.dart';
import 'core/store.dart';
import 'core/progression.dart';
import 'core/support.dart';
import 'core/text.dart';
import 'games/catalog.dart';
import 'games/guide.dart';
import 'games/play_screen.dart';
import 'multiplayer/multiplayer_screen.dart';

import 'package:google_mobile_ads/google_mobile_ads.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Get.put(PlayerStore(), permanent: true);
  await store.open();
  final ads = Get.put(Ads(), permanent: true);
  runApp(Puzmori(store: store, ads: ads));
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => unawaited(ads.initialize()),
  );
}

const accents = [Color(0xffb4ec9d), Color(0xffffb48b), Color(0xff8ce1ef)];
const backgrounds = [Color(0xff10231e), Color(0xff271d28), Color(0xff101f30)];
const surfaces = [Color(0xff1c332b), Color(0xff3a2934), Color(0xff1d3346)];
const genreIcons = [
  Icons.auto_awesome_mosaic_rounded,
  Icons.psychology_alt_rounded,
  Icons.grid_view_rounded,
  Icons.sports_esports_rounded,
];
const genreColors = [
  Color(0xffffc28a),
  Color(0xffb6e9a8),
  Color(0xffbdb5ff),
  Color(0xff9be4ed),
];
const genres = ['match', 'logic', 'board', 'action'];

class Puzmori extends StatelessWidget {
  const Puzmori({super.key, required this.store, required this.ads});
  final PlayerStore store;
  final Ads ads;
  @override
  Widget build(BuildContext context) => Obx(() {
    final t = store.theme.value, lang = store.language.value;
    final palette =
        ColorScheme.fromSeed(
          seedColor: accents[t],
          brightness: Brightness.dark,
          surface: surfaces[t],
        ).copyWith(
          primary: accents[t],
          onPrimary: backgrounds[t],
          surface: surfaces[t],
        );
    return GetMaterialApp(
      title: 'Puzmori',
      debugShowCheckedModeBanner: false,
      locale: supportedLocales[lang],
      supportedLocales: supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: palette,
        scaffoldBackgroundColor: backgrounds[t],
        fontFamilyFallback: const ['Noto Sans', 'sans-serif'],
        appBarTheme: AppBarTheme(
          backgroundColor: backgrounds[t],
          surfaceTintColor: Colors.transparent,
          centerTitle: false,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(48, 48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        cardTheme: CardThemeData(
          color: surfaces[t],
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: surfaces[t],
          indicatorColor: accents[t].withValues(alpha: .20),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: surfaces[t],
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide.none,
          ),
        ),
      ),
      home: GardenHome(store: store, ads: ads),
    );
  });
}

class GardenHome extends StatefulWidget {
  const GardenHome({super.key, required this.store, required this.ads});
  final PlayerStore store;
  final Ads ads;
  @override
  State<GardenHome> createState() => _GardenHomeState();
}

class _GardenHomeState extends State<GardenHome> {
  int tab = 0, filter = -1;
  String query = '';
  bool favoriteOnly = false;
  bool openingGame = false;
  PlayerStore get s => widget.store;
  Ads get ads => widget.ads;
  String t(String k) => tr(k, s.language.value);
  Color get accent => Theme.of(context).colorScheme.primary;
  Future<bool> _confirm(String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('confirm')),
            ),
          ],
        ),
      ) ??
      false;
  Future<void> launch(GameInfo info, {String? day, bool fresh = false}) async {
    if (openingGame) return;
    openingGame = true;
    try {
      if (!s.seenGuides.contains(info.id)) {
        final accepted = await showGameGuide(
          context,
          info,
          s.language.value,
          intro: true,
        );
        if (!accepted || !mounted) return;
        await s.markGuideSeen(info.id);
      }
      if (!mounted) return;
      final key = day == null ? info.id : '$day:${info.id}';
      var session = s.resume(key);
      if (fresh && session != null) {
        if (!await _confirm(t('restartConfirm'))) return;
        session = null;
      }
      var difficulty = 1;
      if (session == null &&
          (info.id == 'sudoku' || info.id == 'minesweeper') &&
          day == null) {
        if (!mounted) return;
        final value = await showDialog<int>(
          context: context,
          builder: (c) => SimpleDialog(
            title: Text(t('difficulty')),
            children: [
              for (var i = 0; i < 3; i++)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, i),
                  child: Text(t(['easy', 'normal', 'hard'][i])),
                ),
            ],
          ),
        );
        if (value == null) return;
        difficulty = value;
      }
      session ??= s.start(info, daily: day, difficulty: difficulty);
      await s.visit(info.id);
      await s.save(session);
      if (!mounted) return;
      await Get.to<void>(
        () => PlayScreen(session: session!, store: s, ads: ads),
      );
    } finally {
      openingGame = false;
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final lang = s.language.value;
    final names = ['home', 'games', 'daily', 'profile'];
    final date = dayKey(DateTime.now());
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(
                Icons.spa_rounded,
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
            const SizedBox(width: 11),
            const Flexible(
              child: Text(
                'puzmori',
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.4,
                  fontSize: 26,
                ),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: t('language'),
            onPressed: _settings,
            icon: const Icon(Icons.language_rounded),
          ),
          TextButton.icon(
            onPressed: () => setState(() => tab = 3),
            icon: Icon(Icons.eco_rounded, color: accent, size: 20),
            label: Text('${s.xp.value} XP'),
          ),
          IconButton(
            onPressed: _settings,
            icon: const Icon(Icons.settings_outlined),
            tooltip: t('settings'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (s.storageWarning.value)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  t('storage'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 880),
                  child: switch (tab) {
                    0 => _home(date),
                    1 => _catalog(),
                    2 => _daily(date),
                    _ => _profile(),
                  },
                ),
              ),
            ),
            if (tab == 0 || tab == 2) AdBanner(ads: ads),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (v) => setState(() => tab = v),
        destinations: [
          for (var i = 0; i < 4; i++)
            NavigationDestination(
              icon: Icon(
                [
                  Icons.home_outlined,
                  Icons.grid_view_rounded,
                  Icons.calendar_today_outlined,
                  Icons.local_florist_outlined,
                ][i],
              ),
              selectedIcon: Icon(
                [
                  Icons.home_rounded,
                  Icons.dashboard_rounded,
                  Icons.calendar_month_rounded,
                  Icons.local_florist_rounded,
                ][i],
              ),
              label: tr(names[i], lang),
            ),
        ],
      ),
    );
  });
  Widget _section(String title, {VoidCallback? more}) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -.5,
          ),
        ),
      ),
      if (more != null) TextButton(onPressed: more, child: Text(t('all'))),
    ],
  );
  Widget _home(String date) {
    final hero = games[daySeed(date) % games.length];
    final rec = s.recent
        .where((id) => games.any((g) => g.id == id))
        .take(4)
        .map(gameById)
        .toList();
    final cont = s.progress.keys
        .where((k) => !k.contains(':') && games.any((g) => g.id == k))
        .take(3)
        .map(gameById)
        .toList();
    return ListView(
      key: const PageStorageKey('home'),
      padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
      children: [
        Text(
          t('hello'),
          style: const TextStyle(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          t('subtitle'),
          style: TextStyle(color: Colors.white.withValues(alpha: .65)),
        ),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(30),
            gradient: LinearGradient(
              colors: [
                accent,
                Color.lerp(accent, const Color(0xff67ae96), .55)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('featured').toUpperCase(),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                        letterSpacing: 1.5,
                        color: Colors.black.withValues(alpha: .65),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hero.name(s.language.value),
                      style: const TextStyle(
                        fontSize: 29,
                        color: Color(0xff10231e),
                        fontWeight: FontWeight.w900,
                        height: 1.1,
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xff10231e),
                        foregroundColor: Colors.white,
                      ),
                      onPressed: () => launch(hero),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(t('play')),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 100,
                height: 110,
                child: GardenHero(kind: games.indexOf(hero), celebrate: true),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: const GardenArt(kind: 5, size: 54),
            title: Text(
              t('mpTitle'),
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
            ),
            subtitle: Text(t('mpSubtitle')),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => MultiplayerScreen(store: s, ads: ads),
              ),
            ),
          ),
        ),
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.all(16),
            leading: Icon(
              Icons.calendar_month_rounded,
              color: accent,
              size: 34,
            ),
            title: Text(
              t('today'),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${dailyGames(date).where((g) => s.challenges.contains('$date:${g.id}')).length} / 3  ·  +300 XP',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => setState(() => tab = 2),
          ),
        ),
        const SizedBox(height: 10),
        _rewardPanel(),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () {
            final candidates = games.where((g) => !g.twoPlayers).toList();
            final pool = candidates.where((g) => !s.recent.contains(g.id)).toList();
            final choices = pool.isEmpty ? candidates : pool;
            launch(choices[math.Random().nextInt(choices.length)]);
          },
          icon: const Icon(Icons.shuffle_rounded),
          label: Text(t('randomGame')),
        ),
        if (cont.isNotEmpty) ...[
          const SizedBox(height: 22),
          _section(t('resume')),
          ...cont.map((g) => _listGame(g)),
        ],
        if (rec.isNotEmpty) ...[
          const SizedBox(height: 22),
          _section(t('recent')),
          ...rec.map((g) => _listGame(g)),
        ],
        const SizedBox(height: 22),
        _section(
          '${games.length} ${t('games')}',
          more: () => setState(() => tab = 1),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (c, b) => GridView.count(
            crossAxisCount: b.maxWidth > 600 ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.3,
            children: [
              for (var i = 0; i < 4; i++)
                InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => setState(() {
                    tab = 1;
                    filter = i;
                  }),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(genreIcons[i], size: 31, color: genreColors[i]),
                          Text(
                            t(genres[i]),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          Text(
                            '${games.where((g) => g.genre.index == i).length} ${t('games')}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white60,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _listGame(GameInfo g, {String? day}) {
    final done = day != null && s.challenges.contains('$day:${g.id}');
    final key = day == null ? g.id : '$day:${g.id}';
    return Card(
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: Container(
          width: 50,
          height: 50,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: genreColors[g.genre.index].withValues(alpha: .16),
            borderRadius: BorderRadius.circular(16),
          ),
          child: GardenArt(kind: games.indexOf(g), glyph: g.icon, size: 48),
        ),
        title: Text(
          g.name(s.language.value),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          done
              ? t('complete')
              : day != null
              ? t('dailyBonus')
              : s.progress.containsKey(key)
              ? t('resume')
              : g.twoPlayers
              ? t('localTwo')
              : t(genres[g.genre.index]),
        ),
        trailing: day != null
            ? Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.play_circle_outline_rounded,
                color: accent,
              )
            : IconButton(
                onPressed: () => unawaited(s.favorite(g.id)),
                icon: Icon(
                  s.favorites.contains(g.id)
                      ? Icons.favorite_rounded
                      : Icons.favorite_border,
                  color: s.favorites.contains(g.id)
                      ? const Color(0xffffa6a9)
                      : Colors.white60,
                ),
                tooltip: t('favorites'),
              ),
        onTap: () => launch(g, day: day),
        onLongPress: () => launch(g, day: day, fresh: true),
      ),
    );
  }

  Widget _catalog() {
    final items = games
        .where(
          (g) =>
              (filter < 0 || g.genre.index == filter) &&
              (!favoriteOnly || s.favorites.contains(g.id)) &&
              (query.isEmpty ||
                  g.names.any(
                    (n) => n.toLowerCase().contains(query.toLowerCase()),
                  ) ||
                  g.id.contains(query.toLowerCase())),
        )
        .toList();
    return ListView(
      key: const PageStorageKey('catalog'),
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          onChanged: (v) => setState(() => query = v),
          controller: null,
          decoration: InputDecoration(
            hintText: t('search'),
            prefixIcon: const Icon(Icons.search_rounded),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [
            for (var i = -1; i < 4; i++)
              ChoiceChip(
                label: Text(i == -1 ? t('all') : t(genres[i])),
                selected: filter == i,
                onSelected: (_) => setState(() => filter = i),
              ),
            FilterChip(
              avatar: const Icon(Icons.favorite_border, size: 16),
              label: Text(t('favorites')),
              selected: favoriteOnly,
              onSelected: (v) => setState(() => favoriteOnly = v),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          '${items.length} / ${games.length}',
          style: const TextStyle(color: Colors.white54),
        ),
        if (items.isEmpty)
          Padding(padding: const EdgeInsets.all(24), child: Text(t('empty'))),
        ...items.map((g) => _listGame(g)),
      ],
    );
  }

  Widget _daily(String date) {
    final items = dailyGames(date);
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          t('today'),
          style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 5),
        Text(
          date,
          style: TextStyle(
            color: accent,
            letterSpacing: 2,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 16),
        Text(t('dailyHint')),
        const SizedBox(height: 18),
        _rewardPanel(),
        const SizedBox(height: 16),
        ...items.map((g) => _listGame(g, day: date)),
      ],
    );
  }

  Future<void> _collectReward({required bool weekly}) async {
    final earned = weekly ? await s.claimWeek() : await s.checkIn();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(earned > 0 ? '+$earned XP' : t('rewardUnavailable'))),
    );
  }

  Widget _rewardPanel() {
    final weekly = s.week;
    final checked = s.attendance.containsKey(s.today);
    final claimed = s.weeklyClaims.contains(weekStart(s.today));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(Icons.event_available_rounded, color: accent),
              const SizedBox(width: 8),
              Expanded(child: Text(t('attendance'), style: const TextStyle(fontWeight: FontWeight.w800))),
              Text('${s.streak} / 7', style: TextStyle(color: accent)),
            ]),
            const SizedBox(height: 8),
            Text('${t('streak')}: ${s.streak}'),
            const SizedBox(height: 8),
            Row(children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Expanded(child: Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: i < (s.streak == 0 ? 0 : (s.streak - 1) % 7 + 1) ? accent : Theme.of(context).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                )),
              ],
            ]),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: s.canCheckIn ? () => _collectReward(weekly: false) : null,
              icon: Icon(checked ? Icons.check_circle_outline_rounded : Icons.card_giftcard_rounded),
              label: Text(checked ? t('attendanceDone') : '${t('claimReward')} +${attendanceReward(s.streak + 1)} XP'),
            ),
            const Divider(height: 28),
            Text(t('weekly'), style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text('${t('played')}  ${weekly.rounds}/15'),
            LinearProgressIndicator(value: (weekly.rounds / 15).clamp(0.0, 1.0).toDouble()),
            const SizedBox(height: 8),
            Text('${t('wins')}  ${weekly.wins}/5'),
            LinearProgressIndicator(value: (weekly.wins / 5).clamp(0.0, 1.0).toDouble()),
            const SizedBox(height: 8),
            FilledButton.tonal(
              onPressed: s.canClaimWeek ? () => _collectReward(weekly: true) : null,
              child: Text(claimed ? t('rewardClaimed') : '${t('claimReward')} +150 XP'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _achievement(String label, bool earned) => ListTile(
    dense: true,
    leading: Icon(earned ? Icons.emoji_events_rounded : Icons.lock_outline_rounded, color: earned ? accent : null),
    title: Text(label),
    trailing: Icon(earned ? Icons.check_circle_rounded : Icons.circle_outlined, color: earned ? accent : null),
  );

  Widget _profile() {
    final lv = s.level;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: accent,
                      foregroundColor: Theme.of(
                        context,
                      ).scaffoldBackgroundColor,
                      child: const Icon(Icons.spa_rounded, size: 34),
                    ),
                    const SizedBox(width: 15),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${t('level')} $lv',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 26,
                            ),
                          ),
                          Text('${s.xp.value} XP'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                LinearProgressIndicator(
                  value: (s.xp.value % 250) / 250,
                  borderRadius: BorderRadius.circular(20),
                  minHeight: 9,
                ),
                const SizedBox(height: 15),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _stat(t('played'), s.total.value),
                    _stat(t('wins'), s.wins.value),
                    _stat('XP', s.xp.value),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
        _section(t('collection')),
        const SizedBox(height: 8),
        for (var i = 0; i < 3; i++)
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: accents[i],
                child: Icon(Icons.spa_rounded, color: backgrounds[i]),
              ),
              title: Text(t(['forest', 'sunset', 'ocean'][i])),
              subtitle: Text(
                i == 0
                    ? '0 XP'
                    : i == 1
                    ? '250 XP'
                    : '750 XP',
              ),
              trailing: Icon(
                s.xp.value < [0, 250, 750][i]
                    ? Icons.lock_outline
                    : s.theme.value == i
                    ? Icons.check_circle
                    : Icons.circle_outlined,
              ),
              enabled: s.xp.value >= [0, 250, 750][i],
              onTap: () {
                s.theme.value = i;
                unawaited(s.setting('theme', '$i'));
              },
            ),
          ),
        const SizedBox(height: 24),
        _section(t('achievements')),
        Card(child: Column(children: [
          _achievement(t('firstWin'), s.wins.value >= 1),
          _achievement(t('tenWins'), s.wins.value >= 10),
          _achievement(t('explorer'), s.records.length >= 10),
          _achievement(t('hundredRounds'), s.total.value >= 100),
          _achievement(t('weekStreak'), s.attendance.values.contains(100)),
        ])),
        const SizedBox(height: 24),
        _section(t('performance')),
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(t('performanceNote')),
            const SizedBox(height: 12),
            for (final genre in Genre.values) ...[
              Builder(builder: (_) {
                var played = 0, won = 0;
                for (final g in games.where((g) => g.genre == genre && !g.twoPlayers)) {
                  played += s.records[g.id]?['played'] ?? 0;
                  won += s.records[g.id]?['wins'] ?? 0;
                }
                final rate = performancePercent(played, won);
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${t(genres[genre.index])} · ${played == 0 ? '—' : '
        for (final g in games.where((g) => s.records.containsKey(g.id)))
          Card(
            child: ListTile(
              title: Text(g.name(s.language.value)),
              subtitle: Text(
                '${t('played')} ${s.records[g.id]!['played']} · ${t('wins')} ${s.records[g.id]!['wins']} · ${t('mastery')} ${masteryLevel(s.records[g.id]!['wins'] ?? 0)}',
              ),
              trailing: Text(
                '${s.records[g.id]!['best']}',
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }

  Widget _stat(String label, int value) => Column(
    children: [
      Text(
        '$value',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 23),
      ),
      Text(label, style: const TextStyle(fontSize: 12, color: Colors.white60)),
    ],
  );
  Future<void> _settings() async {
    final musicPreview = false.obs;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Obx(
          () => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  t('settings'),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Text(t('language')),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < languageNames.length; i++)
                      ChoiceChip(
                        label: Text(languageNames[i]),
                        selected: s.language.value == i,
                        onSelected: (_) {
                          s.language.value = i;
                          unawaited(s.setting('language', '$i'));
                        },
                      ),
                  ],
                ),
                SwitchListTile(
                  title: Text(t('sound')),
                  value: s.sound.value,
                  onChanged: (v) {
                    s.sound.value = v;
                    if (!v) unawaited(GameFeedback.stopEffects());
                    unawaited(s.setting('sound', '$v'));
                  },
                ),
                SwitchListTile(
                  title: Text(t('music')),
                  value: s.music.value,
                  onChanged: (v) {
                    s.music.value = v;
                    if (!v) {
                      musicPreview.value = false;
                      unawaited(GameFeedback.stopMusic());
                    }
                    unawaited(s.setting('music', '$v'));
                  },
                ),
                if (Theme.of(c).platform == TargetPlatform.iOS)
                  SwitchListTile(
                    title: Text(t('soundInSilent')),
                    value: s.soundInSilent.value,
                    onChanged: (v) {
                      s.soundInSilent.value = v;
                      if (musicPreview.value) {
                        unawaited(
                          GameFeedback.startMusic(
                            arcade: false,
                            playInSilent: v,
                          ),
                        );
                      }
                      unawaited(s.setting('soundInSilent', '$v'));
                    },
                  ),
                SwitchListTile(
                  title: Text(t('haptic')),
                  value: s.haptic.value,
                  onChanged: (v) {
                    s.haptic.value = v;
                    unawaited(s.setting('haptic', '$v'));
                  },
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: s.sound.value
                          ? () => unawaited(
                              GameFeedback.play(
                                GameCue.match,
                                sound: true,
                                haptic: false,
                                playInSilent: s.soundInSilent.value,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.volume_up_rounded),
                      label: Text(t('testSound')),
                    ),
                    OutlinedButton.icon(
                      onPressed: s.music.value
                          ? () {
                              musicPreview.value = !musicPreview.value;
                              if (musicPreview.value) {
                                unawaited(
                                  GameFeedback.startMusic(
                                    arcade: false,
                                    playInSilent: s.soundInSilent.value,
                                  ),
                                );
                              } else {
                                unawaited(GameFeedback.stopMusic());
                              }
                            }
                          : null,
                      icon: Icon(
                        musicPreview.value
                            ? Icons.stop_rounded
                            : Icons.music_note_rounded,
                      ),
                      label: Text(
                        t(musicPreview.value ? 'stopMusic' : 'testMusic'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: s.haptic.value
                          ? () => unawaited(
                              GameFeedback.play(
                                GameCue.match,
                                sound: false,
                                haptic: true,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.vibration),
                      label: Text(t('testHaptic')),
                    ),
                  ],
                ),
                const Divider(),
                Text(
                  t('supportTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(t('supportBug')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSupport(c, s.language.value, bug: true),
                ),
                ListTile(
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: Text(t('supportInquiry')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSupport(c, s.language.value, bug: false),
                ),
                const Divider(),
                Text(
                  t('privacyNote'),
                  style: const TextStyle(color: Colors.white70),
                ),
                if (ads.privacyRequired.value)
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(t('privacy')),
                    onTap: () => unawaited(ads.privacy()),
                  ),
                const Divider(),
                TextButton.icon(
                  onPressed: () async {
                    if (await _confirm(t('confirmReset'))) {
                      await s.clearAll();
                      if (c.mounted) Navigator.pop(c);
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(t('reset')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (musicPreview.value) await GameFeedback.stopMusic();
  }
}

class AdBanner extends StatefulWidget {
  const AdBanner({super.key, required this.ads});
  final Ads ads;
  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? ad;
  bool loaded = false;
  Worker? worker;
  @override
  void initState() {
    super.initState();
    worker = ever(widget.ads.allowed, (_) => _sync());
    _sync();
  }

  void _sync() {
    if (!widget.ads.allowed.value) {
      ad?.dispose();
      ad = null;
      if (mounted) setState(() => loaded = false);
      return;
    }
    if (ad != null) return;
    final banner = BannerAd(
      adUnitId: widget.ads.bannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (a) {
          if (mounted && ad == a) {
            setState(() => loaded = true);
          } else {
            a.dispose();
          }
        },
        onAdFailedToLoad: (a, e) {
          a.dispose();
          if (ad == a) {
            ad = null;
            if (mounted) setState(() => loaded = false);
          }
        },
      ),
    );
    ad = banner;
    unawaited(banner.load());
  }

  @override
  void dispose() {
    worker?.dispose();
    ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => loaded && ad != null
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: SizedBox(
              width: ad!.size.width.toDouble(),
              height: ad!.size.height.toDouble(),
              child: AdWidget(ad: ad!),
            ),
          ),
        )
      : const SizedBox.shrink();
}
+'rate%'} ($won/$played)'),
                  LinearProgressIndicator(value: rate / 100),
                  const SizedBox(height: 12),
                ]);
              }),
            ],
          ]),
        )),
        const SizedBox(height: 24),
        _section(t('records')),
        for (final g in games.where((g) => s.records.containsKey(g.id)))
          Card(
            child: ListTile(
              title: Text(g.name(s.language.value)),
              subtitle: Text(
                '${t('played')} ${s.records[g.id]!['played']} · ${t('wins')} ${s.records[g.id]!['wins']}',
              ),
              trailing: Text(
                '${s.records[g.id]!['best']}',
                style: TextStyle(color: accent, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }

  Widget _stat(String label, int value) => Column(
    children: [
      Text(
        '$value',
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 23),
      ),
      Text(label, style: const TextStyle(fontSize: 12, color: Colors.white60)),
    ],
  );
  Future<void> _settings() async {
    final musicPreview = false.obs;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: Obx(
          () => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white30,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  t('settings'),
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Text(t('language')),
                Wrap(
                  spacing: 8,
                  children: [
                    for (var i = 0; i < languageNames.length; i++)
                      ChoiceChip(
                        label: Text(languageNames[i]),
                        selected: s.language.value == i,
                        onSelected: (_) {
                          s.language.value = i;
                          unawaited(s.setting('language', '$i'));
                        },
                      ),
                  ],
                ),
                SwitchListTile(
                  title: Text(t('sound')),
                  value: s.sound.value,
                  onChanged: (v) {
                    s.sound.value = v;
                    if (!v) unawaited(GameFeedback.stopEffects());
                    unawaited(s.setting('sound', '$v'));
                  },
                ),
                SwitchListTile(
                  title: Text(t('music')),
                  value: s.music.value,
                  onChanged: (v) {
                    s.music.value = v;
                    if (!v) {
                      musicPreview.value = false;
                      unawaited(GameFeedback.stopMusic());
                    }
                    unawaited(s.setting('music', '$v'));
                  },
                ),
                if (Theme.of(c).platform == TargetPlatform.iOS)
                  SwitchListTile(
                    title: Text(t('soundInSilent')),
                    value: s.soundInSilent.value,
                    onChanged: (v) {
                      s.soundInSilent.value = v;
                      if (musicPreview.value) {
                        unawaited(
                          GameFeedback.startMusic(
                            arcade: false,
                            playInSilent: v,
                          ),
                        );
                      }
                      unawaited(s.setting('soundInSilent', '$v'));
                    },
                  ),
                SwitchListTile(
                  title: Text(t('haptic')),
                  value: s.haptic.value,
                  onChanged: (v) {
                    s.haptic.value = v;
                    unawaited(s.setting('haptic', '$v'));
                  },
                ),
                Wrap(
                  spacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: s.sound.value
                          ? () => unawaited(
                              GameFeedback.play(
                                GameCue.match,
                                sound: true,
                                haptic: false,
                                playInSilent: s.soundInSilent.value,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.volume_up_rounded),
                      label: Text(t('testSound')),
                    ),
                    OutlinedButton.icon(
                      onPressed: s.music.value
                          ? () {
                              musicPreview.value = !musicPreview.value;
                              if (musicPreview.value) {
                                unawaited(
                                  GameFeedback.startMusic(
                                    arcade: false,
                                    playInSilent: s.soundInSilent.value,
                                  ),
                                );
                              } else {
                                unawaited(GameFeedback.stopMusic());
                              }
                            }
                          : null,
                      icon: Icon(
                        musicPreview.value
                            ? Icons.stop_rounded
                            : Icons.music_note_rounded,
                      ),
                      label: Text(
                        t(musicPreview.value ? 'stopMusic' : 'testMusic'),
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: s.haptic.value
                          ? () => unawaited(
                              GameFeedback.play(
                                GameCue.match,
                                sound: false,
                                haptic: true,
                              ),
                            )
                          : null,
                      icon: const Icon(Icons.vibration),
                      label: Text(t('testHaptic')),
                    ),
                  ],
                ),
                const Divider(),
                Text(
                  t('supportTitle'),
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(t('supportBug')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSupport(c, s.language.value, bug: true),
                ),
                ListTile(
                  leading: const Icon(Icons.mail_outline_rounded),
                  title: Text(t('supportInquiry')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showSupport(c, s.language.value, bug: false),
                ),
                const Divider(),
                Text(
                  t('privacyNote'),
                  style: const TextStyle(color: Colors.white70),
                ),
                if (ads.privacyRequired.value)
                  ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: Text(t('privacy')),
                    onTap: () => unawaited(ads.privacy()),
                  ),
                const Divider(),
                TextButton.icon(
                  onPressed: () async {
                    if (await _confirm(t('confirmReset'))) {
                      await s.clearAll();
                      if (c.mounted) Navigator.pop(c);
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: Text(t('reset')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (musicPreview.value) await GameFeedback.stopMusic();
  }
}

class AdBanner extends StatefulWidget {
  const AdBanner({super.key, required this.ads});
  final Ads ads;
  @override
  State<AdBanner> createState() => _AdBannerState();
}

class _AdBannerState extends State<AdBanner> {
  BannerAd? ad;
  bool loaded = false;
  Worker? worker;
  @override
  void initState() {
    super.initState();
    worker = ever(widget.ads.allowed, (_) => _sync());
    _sync();
  }

  void _sync() {
    if (!widget.ads.allowed.value) {
      ad?.dispose();
      ad = null;
      if (mounted) setState(() => loaded = false);
      return;
    }
    if (ad != null) return;
    final banner = BannerAd(
      adUnitId: widget.ads.bannerId,
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (a) {
          if (mounted && ad == a) {
            setState(() => loaded = true);
          } else {
            a.dispose();
          }
        },
        onAdFailedToLoad: (a, e) {
          a.dispose();
          if (ad == a) {
            ad = null;
            if (mounted) setState(() => loaded = false);
          }
        },
      ),
    );
    ad = banner;
    unawaited(banner.load());
  }

  @override
  void dispose() {
    worker?.dispose();
    ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => loaded && ad != null
      ? Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: SizedBox(
              width: ad!.size.width.toDouble(),
              height: ad!.size.height.toDouble(),
              child: AdWidget(ad: ad!),
            ),
          ),
        )
      : const SizedBox.shrink();
}
