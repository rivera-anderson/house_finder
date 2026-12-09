import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../data/api_service.dart';
import '../models/neighborhood.dart';
import '../models/property.dart';
import 'common.dart';
import 'mini_map.dart';

/// Apartado "El barrio" del detalle: todo viene de APIs públicas.
///  - Nominatim  → ubica la dirección
///  - Open-Meteo → clima y calidad del aire en ese punto
///  - Overpass   → parques, colegios, salud, súper y comida a 600 m
class NeighborhoodSection extends StatefulWidget {
  final Property property;
  const NeighborhoodSection({super.key, required this.property});

  @override
  State<NeighborhoodSection> createState() => _NeighborhoodSectionState();
}

class _NeighborhoodSectionState extends State<NeighborhoodSection> {
  final _api = ApiService.instance;

  GeoPoint? _point;
  Weather? _weather;
  AirQuality? _air;
  Surroundings? _sur;
  bool _weatherFailed = false;
  bool _placesFailed = false;
  PlaceCategory _cat = PlaceCategory.park;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(NeighborhoodSection old) {
    super.didUpdateWidget(old);
    final a = old.property, b = widget.property;
    if (a.address != b.address || a.district != b.district) _load();
  }

  Future<void> _load() async {
    final hadData = _point != null || _weatherFailed || _placesFailed;
    if (hadData) setState(() {
      _point = null;
      _weather = null;
      _air = null;
      _sur = null;
      _weatherFailed = false;
      _placesFailed = false;
    });
    final point = await _api.locate(widget.property);
    if (!mounted) return;
    setState(() => _point = point);

    // Las 3 consultas van en paralelo; cada una pinta su parte apenas llega.
    _api.weather(point).then((w) {
      if (mounted) setState(() => _weather = w);
    }).catchError((_) {
      if (mounted) setState(() => _weatherFailed = true);
    });
    _api.airQuality(point).then((a) {
      if (mounted) setState(() => _air = a);
    });
    _api.surroundings(point).then((s) {
      if (!mounted) return;
      setState(() {
        _sur = s;
        // Empieza en la primera categoría que tenga resultados
        _cat = PlaceCategory.values.firstWhere((c) => s.count(c) > 0, orElse: () => PlaceCategory.park);
      });
    }).catchError((_) {
      if (mounted) setState(() => _placesFailed = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.property;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: SectionLabel('El barrio')),
            const _LiveBadge(),
          ],
        ),
        const SizedBox(height: 16),
        RichText(
          text: TextSpan(style: HF.display(30, height: 1.1), children: [
            const TextSpan(text: 'Cómo se vive en '),
            TextSpan(text: p.district, style: HF.display(30, color: HF.accent, style: FontStyle.italic, height: 1.1)),
          ]),
        ),
        const SizedBox(height: 18),
        _weatherCard(),
        const SizedBox(height: 14),
        if (_point == null)
          const Skeleton(height: 260, radius: 26)
        else
          MiniMap(
            center: _point!,
            places: _sur == null ? const [] : _sur!.of(_cat),
          ),
        const SizedBox(height: 18),
        _placesBlock(),
        const SizedBox(height: 14),
        Text(
          'Datos en vivo: Open-Meteo · OpenStreetMap (Nominatim, Overpass) · mapa © Esri',
          style: HF.body(11.5, color: HF.muted),
        ),
      ],
    );
  }

  // ───────────── Clima ─────────────

  Widget _weatherCard() {
    if (_weatherFailed) {
      return _ErrorCard(text: 'No se pudo obtener el clima.', onRetry: _load);
    }
    final w = _weather;
    if (w == null) return const Skeleton(height: 150, radius: 26);
    return FadeIn(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF22211F), HF.ink],
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('CLIMA AHORA', style: HF.label(10, color: const Color(0x99FBF9F5))),
                const Spacer(),
                Icon(w.icon, color: const Color(0xFFF2C46B), size: 22),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text('${w.temperature.round()}°', style: HF.display(54, color: HF.surface, height: 1)),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(w.label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: HF.body(17, color: HF.surface, weight: FontWeight.w600, height: 1.2)),
                      const SizedBox(height: 4),
                      Text('Se siente como ${w.feelsLike.round()}°',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: HF.body(13, color: const Color(0x99FBF9F5))),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Wrap: si no entra todo en una línea, baja a la siguiente (sin desbordes)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _WeatherPill(icon: Icons.water_drop_outlined, text: '${w.humidity}% humedad'),
                _WeatherPill(icon: Icons.air_rounded, text: '${w.wind.round()} km/h viento'),
                if (_air != null)
                  _WeatherPill(
                    icon: Icons.eco_outlined,
                    text: 'Aire ${_air!.label.toLowerCase()} · ${_air!.aqi}',
                    color: _air!.color,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ───────────── Lugares cercanos ─────────────

  Widget _placesBlock() {
    if (_placesFailed) {
      return _ErrorCard(text: 'No se pudieron cargar los lugares cercanos.', onRetry: _load);
    }
    final s = _sur;
    if (s == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Skeleton(height: 86, radius: 22),
        const SizedBox(height: 12),
        const Skeleton(height: 44, radius: 30),
        const SizedBox(height: 10),
        Row(children: [
          const SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(strokeWidth: 1.5, color: HF.muted),
          ),
          const SizedBox(width: 10),
          Text('Buscando lugares cercanos en OpenStreetMap…', style: HF.body(12.5, color: HF.muted)),
        ]),
      ]);
    }
    final list = s.of(_cat);
    return FadeIn(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Puntaje del barrio
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: HF.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: HF.line),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 58,
                  height: 58,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox.expand(
                        child: CircularProgressIndicator(
                          value: s.score / 100,
                          strokeWidth: 4,
                          backgroundColor: HF.line,
                          color: HF.accent,
                        ),
                      ),
                      Text('${s.score}', style: HF.display(22)),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(s.scoreLabel, style: HF.display(21)),
                      const SizedBox(height: 3),
                      Text(
                        '${s.places.length} lugares a ${ApiService.radius} m${s.fromCache ? ' · guardado sin conexión' : ''}',
                        style: HF.body(12.5, color: HF.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: PlaceCategory.values.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final c = PlaceCategory.values[i];
                return SelectChip(
                  label: '${c.label} ${s.count(c)}',
                  icon: c.icon,
                  selected: c == _cat,
                  onTap: () => setState(() => _cat = c),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text('No encontramos ${_cat.label.toLowerCase()} a ${ApiService.radius} m.',
                  style: HF.body(14, color: HF.muted)),
            )
          else
            for (final pl in list.take(5)) _PlaceRow(place: pl),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  final Place place;
  const _PlaceRow({required this.place});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: HF.line))),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(color: HF.fade(place.category.color, 0.14), shape: BoxShape.circle),
              child: Icon(place.category.icon, size: 18, color: place.category.color),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(place.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: HF.body(14.5, weight: FontWeight.w500)),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text('${place.walkMinutes} min', style: HF.body(13.5, weight: FontWeight.w700)),
                Text('${place.distance.round()} m', style: HF.body(11.5, color: HF.muted)),
              ],
            ),
          ],
        ),
      );
}

class _WeatherPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const _WeatherPill({required this.icon, required this.text, this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: color ?? const Color(0x1AFBF9F5),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color == null ? const Color(0xB3FBF9F5) : Colors.white),
            const SizedBox(width: 6),
            Text(text,
                style: HF.body(12.5,
                    color: color == null ? const Color(0xE6FBF9F5) : Colors.white, weight: FontWeight.w600)),
          ],
        ),
      );
}

class _ErrorCard extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const _ErrorCard({required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
        decoration: BoxDecoration(
          color: HF.accentSoft,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Row(
          children: [
            const Icon(Icons.wifi_off_rounded, color: HF.accent, size: 20),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: HF.body(13.5))),
            TextButton(
              onPressed: onRetry,
              child: Text('Reintentar', style: HF.body(13.5, color: HF.accent, weight: FontWeight.w700)),
            ),
          ],
        ),
      );
}

/// Indicador "EN VIVO" con punto que late.
class _LiveBadge extends StatefulWidget {
  const _LiveBadge();
  @override
  State<_LiveBadge> createState() => _LiveBadgeState();
}

class _LiveBadgeState extends State<_LiveBadge> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: HF.accentSoft, borderRadius: BorderRadius.circular(30)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: Tween(begin: 0.25, end: 1.0).animate(_c),
              child: Container(
                width: 7,
                height: 7,
                decoration: const BoxDecoration(color: HF.accent, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: 6),
            Text('API EN VIVO', style: HF.label(9.5, color: HF.accent)),
          ],
        ),
      );
}
