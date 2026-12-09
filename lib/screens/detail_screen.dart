import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/compare_store.dart';
import '../data/db_helper.dart';
import '../models/property.dart';
import '../widgets/common.dart';
import '../widgets/neighborhood_section.dart';
import '../widgets/property_card.dart';
import 'form_screen.dart';

/// Abre el detalle con transición fade (+ Hero si se pasa [heroTag]).
void openDetail(BuildContext context, Property p, {String? heroTag}) {
  Navigator.of(context).push(PageRouteBuilder(
    transitionDuration: const Duration(milliseconds: 550),
    reverseTransitionDuration: const Duration(milliseconds: 400),
    pageBuilder: (_, __, ___) => DetailScreen(property: p, heroTag: heroTag),
    transitionsBuilder: (_, anim, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  ));
}

class DetailScreen extends StatefulWidget {
  final Property property;
  final String? heroTag;
  const DetailScreen({super.key, required this.property, this.heroTag});
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Property p = widget.property;

  @override
  void initState() {
    super.initState();
    DBHelper.changes.addListener(_reload);
  }

  @override
  void dispose() {
    DBHelper.changes.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    final fresh = await DBHelper.instance.propertyById(p.id!);
    if (!mounted || fresh == null) return;
    setState(() => p = fresh);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HF.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text('¿Eliminar propiedad?', style: HF.display(26)),
        content: Text('“${p.title}” se borrará de la base de datos. Esta acción no se puede deshacer.',
            style: HF.body(14.5, color: HF.muted, height: 1.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancelar', style: HF.body(14, weight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('Eliminar', style: HF.body(14, color: HF.accent, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    DBHelper.changes.removeListener(_reload);
    CompareStore.remove(p.id!);
    await DBHelper.instance.deleteProperty(p.id!);
    if (!mounted) return;
    toast(context, 'Propiedad eliminada');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: HF.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: h * 0.56,
            pinned: true,
            stretch: true,
            backgroundColor: HF.bg,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            titleSpacing: 16,
            title: Row(
              children: [
                RoundButton(icon: Icons.arrow_back_rounded, onTap: () => Navigator.pop(context)),
                const Spacer(),
                RoundButton(
                  icon: p.isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  color: p.isFavorite ? HF.accent : HF.ink,
                  onTap: () => DBHelper.instance.toggleFavorite(p),
                ),
              ],
            ),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: ClipRRect(
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(36)),
                child: widget.heroTag == null
                    ? PropImage(p.imageUrl)
                    : Hero(tag: widget.heroTag!, child: PropImage(p.imageUrl)),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, 28, 24, 130 + bottom),
              child: FadeIn(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p.type} — ${p.district}'.toUpperCase(), style: HF.label(11.5, color: HF.accent)),
                    const SizedBox(height: 12),
                    Text(p.title, style: HF.display(42)),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.place_outlined, size: 17, color: HF.muted),
                        const SizedBox(width: 6),
                        Expanded(child: Text(p.address, style: HF.body(14.5, color: HF.muted))),
                      ],
                    ),
                    const SizedBox(height: 28),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(money(p.price), style: HF.display(36)),
                              ),
                              if (Money.penRate.value != null) ...[
                                const SizedBox(height: 4),
                                Text(Money.inSoles ? 'US\$ ${(p.price / 1000).round()}K en dólares' : '≈ S/ ${(p.price * Money.penRate.value! / 1000).round()}K en soles',
                                    style: HF.body(12.5, color: HF.muted)),
                              ],
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(money(p.pricePerM2), style: HF.body(15, weight: FontWeight.w600)),
                            Text('por m²', style: HF.body(12.5, color: HF.muted)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 26),
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 22),
                      decoration: const BoxDecoration(
                        border: Border.symmetric(horizontal: BorderSide(color: HF.line)),
                      ),
                      child: Row(
                        children: [
                          _Stat(value: '${p.area}', label: 'm²'),
                          _Stat(value: '${p.bedrooms}', label: 'Dormit.'),
                          _Stat(value: '${p.bathrooms}', label: 'Baños'),
                          _Stat(value: '${p.parking}', label: 'Cocheras', last: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 30),
                    if (p.features.isNotEmpty) ...[
                      const SectionLabel('Características'),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final f in p.features)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                              decoration: BoxDecoration(
                                color: HF.surface,
                                borderRadius: BorderRadius.circular(40),
                                border: Border.all(color: HF.line),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                const Icon(Icons.check_rounded, size: 15, color: HF.sage),
                                const SizedBox(width: 6),
                                Text(f, style: HF.body(13.5, weight: FontWeight.w500)),
                              ]),
                            ),
                        ],
                      ),
                      const SizedBox(height: 30),
                    ],
                    const SectionLabel('Sobre la propiedad'),
                    const SizedBox(height: 16),
                    Text(p.description.isEmpty ? 'Sin descripción.' : p.description,
                        style: HF.body(16, height: 1.65)),
                    const SizedBox(height: 40),
                    // Apartado con APIs públicas (clima, mapa y lugares cercanos)
                    NeighborhoodSection(property: p),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(20, 14, 20, 14 + bottom),
        decoration: const BoxDecoration(
          color: HF.bg,
          border: Border(top: BorderSide(color: HF.line)),
        ),
        child: Row(
          children: [
            RoundButton(
              icon: Icons.edit_outlined,
              background: HF.surface,
              size: 54,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => FormScreen(initial: p)),
              ),
            ),
            const SizedBox(width: 10),
            RoundButton(
              icon: Icons.delete_outline_rounded,
              background: HF.surface,
              color: HF.accent,
              size: 54,
              onTap: _delete,
            ),
            const SizedBox(width: 12),
            Expanded(child: CompareToggle(id: p.id!, large: true)),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final bool last;
  const _Stat({required this.value, required this.label, this.last = false});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          decoration: BoxDecoration(
            border: last ? null : const Border(right: BorderSide(color: HF.line)),
          ),
          child: Column(
            children: [
              Text(value, style: HF.display(30)),
              const SizedBox(height: 4),
              Text(label, style: HF.body(12.5, color: HF.muted)),
            ],
          ),
        ),
      );
}
