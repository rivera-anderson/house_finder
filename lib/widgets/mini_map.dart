import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../models/neighborhood.dart';

/// Mapa liviano hecho a mano: dibuja tiles de Esri (datos de OpenStreetMap y otros)
/// y marcadores encima. Se puede arrastrar y hacer zoom con los botones.
/// No necesita paquetes extra ni API key.
class MiniMap extends StatefulWidget {
  final GeoPoint center;
  final List<Place> places;
  final double height;
  const MiniMap({super.key, required this.center, this.places = const [], this.height = 260});

  @override
  State<MiniMap> createState() => _MiniMapState();
}

class _MiniMapState extends State<MiniMap> {
  static const _tile = 256.0;
  int _zoom = 15;
  Offset _pan = Offset.zero; // desplazamiento del usuario en píxeles

  /// Proyección Web Mercator: lat/lon → píxeles del "mundo" en el zoom actual.
  Offset _project(GeoPoint p, int z) {
    final scale = _tile * math.pow(2, z);
    final x = (p.lon + 180) / 360 * scale;
    final latRad = p.lat * math.pi / 180;
    final y = (1 - math.log(math.tan(latRad) + 1 / math.cos(latRad)) / math.pi) / 2 * scale;
    return Offset(x, y);
  }

  void _setZoom(int z) {
    final next = z.clamp(13, 18);
    if (next == _zoom) return;
    setState(() {
      _pan = _pan * math.pow(2, next - _zoom).toDouble();
      _zoom = next;
    });
  }

  @override
  void didUpdateWidget(MiniMap old) {
    super.didUpdateWidget(old);
    if (old.center.lat != widget.center.lat || old.center.lon != widget.center.lon) _pan = Offset.zero;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: LayoutBuilder(builder: (context, box) {
          final w = box.maxWidth;
          final h = box.maxHeight;
          final c = _project(widget.center, _zoom);
          final topLeft = c - Offset(w / 2, h / 2) - _pan;
          final n = math.pow(2, _zoom).toInt();

          final x0 = (topLeft.dx / _tile).floor();
          final y0 = (topLeft.dy / _tile).floor();
          final x1 = ((topLeft.dx + w) / _tile).floor();
          final y1 = ((topLeft.dy + h) / _tile).floor();

          final tiles = <Widget>[];
          for (var tx = x0; tx <= x1; tx++) {
            for (var ty = y0; ty <= y1; ty++) {
              if (ty < 0 || ty >= n) continue;
              final wx = ((tx % n) + n) % n;
              tiles.add(Positioned(
                left: tx * _tile - topLeft.dx,
                top: ty * _tile - topLeft.dy,
                width: _tile,
                height: _tile,
                child: Image.network(
                  // Tiles de Esri World Street Map: públicos, sin API key (ojo: el orden es z/y/x)
                  'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/$_zoom/$ty/$wx',
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, __, ___) => const ColoredBox(color: HF.line),
                ),
              ));
            }
          }

          Widget marker(GeoPoint p, Widget child, double size) {
            final o = _project(p, _zoom) - topLeft;
            return Positioned(left: o.dx - size / 2, top: o.dy - size / 2, width: size, height: size, child: child);
          }

          return GestureDetector(
            onPanUpdate: (d) => setState(() => _pan += d.delta),
            onDoubleTap: () => _setZoom(_zoom + 1),
            child: Stack(
              children: [
                const Positioned.fill(child: ColoredBox(color: Color(0xFFEDE8DE))),
                // Tinte cálido para que el mapa combine con la paleta de la app
                Positioned.fill(
                  child: ColorFiltered(
                    colorFilter: const ColorFilter.mode(Color(0xFFF2EEE6), BlendMode.multiply),
                    child: Stack(children: tiles),
                  ),
                ),
                for (final p in widget.places.take(60))
                  marker(
                    p.point,
                    Tooltip(
                      message: p.name,
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.category.color,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                    14,
                  ),
                // La propiedad
                marker(
                  widget.center,
                  Container(
                    decoration: BoxDecoration(
                      color: HF.ink,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 4))],
                    ),
                    child: const Icon(Icons.home_rounded, color: Colors.white, size: 18),
                  ),
                  38,
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: Column(
                    children: [
                      _MapButton(icon: Icons.add_rounded, onTap: () => _setZoom(_zoom + 1)),
                      const SizedBox(height: 6),
                      _MapButton(icon: Icons.remove_rounded, onTap: () => _setZoom(_zoom - 1)),
                      const SizedBox(height: 6),
                      _MapButton(icon: Icons.my_location_rounded, onTap: () => setState(() => _pan = Offset.zero)),
                    ],
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(color: const Color(0xCCFBF9F5), borderRadius: BorderRadius.circular(6)),
                    child: Text('© Esri · © OpenStreetMap', style: HF.body(9.5, color: HF.muted)),
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _MapButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xF2FBF9F5),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 19, color: HF.ink)),
        ),
      );
}
