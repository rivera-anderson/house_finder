import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'core/format.dart';
import 'core/theme.dart';
import 'data/api_service.dart';
import 'data/compare_store.dart';
import 'screens/compare_screen.dart';
import 'screens/explore_screen.dart';
import 'screens/saved_screen.dart';
import 'widgets/common.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // En web, SQLite corre con WebAssembly (sqlite3.wasm + IndexedDB)
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarColor: HF.bg,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const HouseFinderApp());
  // API pública: tipo de cambio USD → PEN (usa la caché de SQLite si no hay internet)
  ApiService.instance.loadExchangeRate();
}

class HouseFinderApp extends StatefulWidget {
  const HouseFinderApp({super.key});
  @override
  State<HouseFinderApp> createState() => _HouseFinderAppState();
}

class _HouseFinderAppState extends State<HouseFinderApp> {
  @override
  void initState() {
    super.initState();
    Money.currency.addListener(_repaintPrices);
  }

  @override
  void dispose() {
    Money.currency.removeListener(_repaintPrices);
    super.dispose();
  }

  /// Al cambiar US$ ↔ S/ se reconstruyen todas las pantallas abiertas
  /// para que cada precio se vuelva a formatear (sin perder la navegación).
  void _repaintPrices() {
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'House Finder',
        debugShowCheckedModeBanner: false,
        theme: HF.theme(),
        home: const Shell(),
      );
}

/// Contenedor con las 3 pestañas y la navegación flotante.
class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  void _go(int i) => setState(() => _tab = i);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: HF.bg,
      body: Stack(
        children: [
          IndexedStack(
            index: _tab,
            children: [
              const ExploreScreen(),
              SavedScreen(onExplore: () => _go(0)),
              CompareScreen(onExplore: () => _go(0)),
            ],
          ),
          // Degradado inferior para que la navegación respire
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: 140 + bottom,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [HF.fade(HF.bg, 0), HF.fade(HF.bg, 0.95)],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 16 + bottom,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _CompareTray(visible: _tab != 2, onTap: () => _go(2)),
                _NavPill(index: _tab, onChanged: _go),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavPill extends StatelessWidget {
  final int index;
  final ValueChanged<int> onChanged;
  const _NavPill({required this.index, required this.onChanged});

  static const _items = [
    (Icons.explore_outlined, Icons.explore_rounded, 'Explorar'),
    (Icons.favorite_border_rounded, Icons.favorite_rounded, 'Guardados'),
    (Icons.compare_arrows_rounded, Icons.compare_arrows_rounded, 'Comparar'),
  ];

  @override
  Widget build(BuildContext context) => Container(
        height: 68,
        padding: const EdgeInsets.all(7),
        decoration: BoxDecoration(
          color: HF.ink,
          borderRadius: BorderRadius.circular(40),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 30, offset: Offset(0, 12))],
        ),
        child: Row(
          children: [
            for (var i = 0; i < _items.length; i++)
              Expanded(
                flex: i == index ? 5 : 3,
                child: Pressable(
                  scale: 0.92,
                  onTap: () => onChanged(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: i == index ? HF.surface : Colors.transparent,
                      borderRadius: BorderRadius.circular(34),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(i == index ? _items[i].$2 : _items[i].$1,
                            size: 21, color: i == index ? HF.ink : const Color(0x99FBF9F5)),
                        if (i == index) ...[
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              _items[i].$3,
                              overflow: TextOverflow.fade,
                              softWrap: false,
                              style: HF.body(14, weight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

/// Bandeja flotante que aparece cuando hay propiedades seleccionadas para comparar.
class _CompareTray extends StatelessWidget {
  final bool visible;
  final VoidCallback onTap;
  const _CompareTray({required this.visible, required this.onTap});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<List<int>>(
        valueListenable: CompareStore.ids,
        builder: (context, ids, _) {
          final show = visible && ids.isNotEmpty;
          return AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, anim) => SizeTransition(
              sizeFactor: anim,
              axisAlignment: 1,
              child: FadeTransition(opacity: anim, child: child),
            ),
            child: !show
                ? const SizedBox(width: double.infinity)
                : Padding(
                    key: const ValueKey('tray'),
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Pressable(
                      onTap: onTap,
                      child: Container(
                        height: 54,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        decoration: BoxDecoration(
                          color: HF.accent,
                          borderRadius: BorderRadius.circular(40),
                        ),
                        child: Row(
                          children: [
                            for (var i = 0; i < CompareStore.max; i++)
                              Container(
                                margin: const EdgeInsets.only(right: 5),
                                width: 9,
                                height: 9,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i < ids.length ? Colors.white : const Color(0x55FFFFFF),
                                ),
                              ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${ids.length} de ${CompareStore.max} para comparar',
                                style: HF.body(14.5, color: Colors.white, weight: FontWeight.w600),
                              ),
                            ),
                            Text('Ver', style: HF.body(14.5, color: Colors.white, weight: FontWeight.w700)),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_forward_rounded, color: Colors.white, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
          );
        },
      );
}
