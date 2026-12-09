import 'dart:async';

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/api_service.dart';
import '../data/db_helper.dart';
import '../models/neighborhood.dart';
import '../models/property.dart';
import '../widgets/common.dart';
import '../widgets/filter_sheet.dart';
import '../widgets/property_card.dart';
import 'detail_screen.dart';
import 'form_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final _db = DBHelper.instance;
  final _search = TextEditingController();
  PropertyFilter _filter = PropertyFilter();
  List<Property> _items = [];
  int _total = 0;
  bool _loading = true;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    DBHelper.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DBHelper.changes.removeListener(_load);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _db.properties(_filter);
    final total = await _db.countProperties();
    if (!mounted) return;
    setState(() {
      _items = items;
      _total = total;
      _loading = false;
    });
  }

  void _onSearch(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      _filter.query = q;
      _load();
    });
  }

  Future<void> _openFilters() async {
    final f = await showFilterSheet(context, _filter);
    if (f != null) {
      setState(() => _filter = f);
      _load();
    }
  }

  void _toggleDistrict(String? d) {
    setState(() {
      if (d == null) {
        _filter.districts.clear();
      } else if (_filter.districts.contains(d)) {
        _filter.districts.remove(d);
      } else {
        _filter.districts.add(d);
      }
    });
    _load();
  }

  void _openDetail(Property p) => openDetail(context, p, heroTag: 'explore-img-${p.id}');

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(24, top + 18, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Marca
                Row(
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: const BoxDecoration(color: HF.accent, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('HOUSE FINDER®',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: HF.label(11.5, color: HF.ink)),
                    ),
                    const _LimaWeatherChip(),
                    const SizedBox(width: 8),
                    const _CurrencySwitch(),
                  ],
                ),
                const SizedBox(height: 34),
                FadeIn(
                  child: RichText(
                    text: TextSpan(
                      style: HF.display(48),
                      children: [
                        const TextSpan(text: 'Encuentra el\nlugar donde\nvas a '),
                        TextSpan(
                          text: 'quedarte.',
                          style: HF.display(48, color: HF.accent, style: FontStyle.italic),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                FadeIn(
                  index: 1,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Text(
                          Money.inSoles
                              ? 'Un catálogo curado de $_total propiedades. Precios en soles al T.C. de hoy: S/ ${Money.penRate.value!.toStringAsFixed(3)} (fuente: ExchangeRate-API).'
                              : 'Un catálogo curado de $_total propiedades. Guarda, filtra y compara antes de decidir.',
                          style: HF.body(14.5, color: HF.muted, height: 1.5),
                        ),
                      ),
                      const SizedBox(width: 16),
                      RoundButton(
                        icon: Icons.add_rounded,
                        background: HF.ink,
                        color: HF.surface,
                        size: 54,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const FormScreen()),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),
                // Buscador
                FadeIn(
                  index: 2,
                  child: Container(
                    height: 58,
                    padding: const EdgeInsets.only(left: 18, right: 6),
                    decoration: BoxDecoration(
                      color: HF.surface,
                      borderRadius: BorderRadius.circular(40),
                      border: Border.all(color: HF.line),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.search_rounded, color: HF.muted),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _search,
                            onChanged: _onSearch,
                            style: HF.body(15),
                            cursorColor: HF.accent,
                            decoration: InputDecoration(
                              hintText: 'Distrito, calle o tipo…',
                              hintStyle: HF.body(15, color: HF.muted),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        _FilterButton(count: _filter.activeCount, onTap: _openFilters),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        // Distritos
        SliverToBoxAdapter(
          child: SizedBox(
            height: 64,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
              children: [
                SelectChip(
                  label: 'Todos',
                  selected: _filter.districts.isEmpty,
                  onTap: () => _toggleDistrict(null),
                ),
                for (final d in kDistricts) ...[
                  const SizedBox(width: 8),
                  SelectChip(
                    label: d,
                    selected: _filter.districts.contains(d),
                    onTap: () => _toggleDistrict(d),
                  ),
                ],
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 18),
            child: Row(
              children: [
                Text('${_items.length}', style: HF.display(26)),
                const SizedBox(width: 8),
                Text(_items.length == 1 ? 'resultado' : 'resultados', style: HF.body(14, color: HF.muted)),
                const Spacer(),
                Text(kSortLabels[_filter.sort]!, style: HF.body(13, color: HF.muted)),
              ],
            ),
          ),
        ),
        if (_loading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator(color: HF.ink, strokeWidth: 1.5)),
            ),
          )
        else if (_items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: EmptyState(
                icon: Icons.travel_explore_rounded,
                title: 'Nada por aquí',
                subtitle: 'Ninguna propiedad coincide con tus filtros. Prueba ampliando el rango de precio o quitando características.',
                action: PillButton(
                  text: 'Limpiar filtros',
                  dark: false,
                  onTap: () {
                    _search.clear();
                    setState(() => _filter = PropertyFilter());
                    _load();
                  },
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 190),
            sliver: SliverList.separated(
              itemCount: _items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 36),
              itemBuilder: (context, i) => FadeIn(
                key: ValueKey('card-${_items[i].id}'),
                index: i,
                child: PropertyCard(
                  property: _items[i],
                  index: i,
                  onTap: () => _openDetail(_items[i]),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const _FilterButton({required this.count, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.9,
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(color: HF.ink, borderRadius: BorderRadius.circular(40)),
          child: Row(
            children: [
              const Icon(Icons.tune_rounded, color: HF.surface, size: 18),
              if (count > 0) ...[
                const SizedBox(width: 8),
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: HF.accent, shape: BoxShape.circle),
                  child: Text('$count', style: HF.body(11, color: Colors.white, weight: FontWeight.w700)),
                ),
              ],
            ],
          ),
        ),
      );
}

/// Chip con el clima actual de Lima (API Open-Meteo).
class _LimaWeatherChip extends StatefulWidget {
  const _LimaWeatherChip();
  @override
  State<_LimaWeatherChip> createState() => _LimaWeatherChipState();
}

class _LimaWeatherChipState extends State<_LimaWeatherChip> {
  Weather? _w;

  @override
  void initState() {
    super.initState();
    ApiService.instance.weather(kLimaCenter).then((w) {
      if (mounted) setState(() => _w = w);
    }).catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final w = _w;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: w == null
          ? Text('LIMA — PE', key: const ValueKey('l'), style: HF.label(11.5))
          : Row(
              key: const ValueKey('w'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(w.icon, size: 15, color: HF.muted),
                const SizedBox(width: 4),
                Text('LIMA ${w.temperature.round()}°', style: HF.label(11.5)),
              ],
            ),
    );
  }
}

/// Interruptor US$ / S/ (el tipo de cambio viene de ExchangeRate-API).
class _CurrencySwitch extends StatelessWidget {
  const _CurrencySwitch();

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<double?>(
        valueListenable: Money.penRate,
        builder: (context, rate, _) => ValueListenableBuilder<Currency>(
          valueListenable: Money.currency,
          builder: (context, cur, _) {
            Widget seg(String t, bool on) => AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: on ? HF.ink : Colors.transparent,
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(t, style: HF.body(12, color: on ? HF.surface : HF.muted, weight: FontWeight.w700)),
                );
            return Opacity(
              opacity: rate == null ? 0.4 : 1,
              child: Pressable(
                scale: 0.94,
                onTap: () {
                  if (rate == null) {
                    toast(context, 'Necesitas internet una vez para traer el tipo de cambio');
                    return;
                  }
                  Money.toggle();
                },
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: HF.surface,
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: HF.line),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [seg('US\$', cur == Currency.usd || rate == null), seg('S/', cur == Currency.pen && rate != null)],
                  ),
                ),
              ),
            );
          },
        ),
      );
}
