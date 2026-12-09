import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/compare_store.dart';
import '../data/db_helper.dart';
import '../models/property.dart';
import 'common.dart';

/// Tarjeta editorial del catálogo.
class PropertyCard extends StatelessWidget {
  final Property property;
  final int index;
  final VoidCallback onTap;
  const PropertyCard({super.key, required this.property, required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = property;
    return Pressable(
      onTap: onTap,
      scale: 0.985,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 1.08,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(30),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Hero(tag: 'explore-img-${p.id}', child: PropImage(p.imageUrl)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Color(0x00000000), Color(0xB3000000)],
                      ),
                    ),
                  ),
                  Positioned(top: 16, left: 16, child: Tag(p.type)),
                  Positioned(
                    top: 12,
                    right: 12,
                    child: RoundButton(
                      icon: p.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      color: p.isFavorite ? HF.accent : HF.ink,
                      onTap: () async {
                        await DBHelper.instance.toggleFavorite(p);
                        if (context.mounted) {
                          toast(context, p.isFavorite ? 'Quitado de guardados' : 'Guardado ♥');
                        }
                      },
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(p.district.toUpperCase(),
                                  style: HF.label(10.5, color: const Color(0xCCFFFFFF))),
                              const SizedBox(height: 6),
                              Text(money(p.price), style: HF.display(30, color: Colors.white)),
                            ],
                          ),
                        ),
                        Text('N°${two(index + 1)}', style: HF.label(11, color: const Color(0xCCFFFFFF))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.title, style: HF.display(23), maxLines: 1, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 6),
                      Text(
                        '${p.area} m²  ·  ${p.bedrooms} dorm  ·  ${p.bathrooms} baños',
                        style: HF.body(13.5, color: HF.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                CompareToggle(id: p.id!),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Botón "+ Comparar" sincronizado con la selección global.
class CompareToggle extends StatelessWidget {
  final int id;
  final bool large;
  const CompareToggle({super.key, required this.id, this.large = false});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<int>>(
      valueListenable: CompareStore.ids,
      builder: (context, ids, _) {
        final on = ids.contains(id);
        return Pressable(
          scale: 0.92,
          onTap: () {
            final ok = CompareStore.toggle(id);
            if (!ok) toast(context, 'Máximo ${CompareStore.max} propiedades para comparar');
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOut,
            height: large ? 54 : 38,
            padding: EdgeInsets.symmetric(horizontal: large ? 22 : 14),
            decoration: BoxDecoration(
              color: on ? HF.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(40),
              border: Border.all(color: on ? HF.accent : HF.ink, width: 1.2),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(on ? Icons.check_rounded : Icons.add_rounded,
                    size: large ? 20 : 16, color: on ? Colors.white : HF.ink),
                const SizedBox(width: 6),
                Text(on ? 'Comparando' : 'Comparar',
                    style: HF.body(large ? 15 : 13, color: on ? Colors.white : HF.ink, weight: FontWeight.w600)),
              ],
            ),
          ),
        );
      },
    );
  }
}
