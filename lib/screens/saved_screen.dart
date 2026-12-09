import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/db_helper.dart';
import '../models/property.dart';
import '../widgets/common.dart';
import '../widgets/property_card.dart';
import 'detail_screen.dart';

class SavedScreen extends StatefulWidget {
  final VoidCallback onExplore;
  const SavedScreen({super.key, required this.onExplore});
  @override
  State<SavedScreen> createState() => _SavedScreenState();
}

class _SavedScreenState extends State<SavedScreen> {
  List<Property> _items = [];

  @override
  void initState() {
    super.initState();
    DBHelper.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DBHelper.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final items = await DBHelper.instance.favorites();
    if (mounted) setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final total = _items.fold<int>(0, (a, p) => a + p.price);
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(24, top + 18, 24, 190),
      children: [
        Text('COLECCIÓN', style: HF.label(11.5)),
        const SizedBox(height: 18),
        RichText(
          text: TextSpan(style: HF.display(52), children: [
            const TextSpan(text: 'Guardados'),
            TextSpan(text: ' ${two(_items.length)}', style: HF.display(52, color: HF.accent, style: FontStyle.italic)),
          ]),
        ),
        const SizedBox(height: 10),
        Text(
          _items.isEmpty
              ? 'Tus favoritos aparecerán aquí.'
              : 'Valor total de tu colección: ${money(total)}. Desliza para quitar.',
          style: HF.body(14.5, color: HF.muted, height: 1.5),
        ),
        const SizedBox(height: 28),
        if (_items.isEmpty)
          EmptyState(
            icon: Icons.favorite_border_rounded,
            title: 'Aún no guardas nada',
            subtitle: 'Toca el corazón en cualquier propiedad para guardarla y revisarla después.',
            action: PillButton(text: 'Explorar catálogo', icon: Icons.arrow_forward_rounded, onTap: widget.onExplore),
          )
        else
          for (var i = 0; i < _items.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: FadeIn(
                key: ValueKey('saved-${_items[i].id}'),
                index: i,
                child: Dismissible(
                  key: ValueKey('dismiss-${_items[i].id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 28),
                    decoration: BoxDecoration(color: HF.accent, borderRadius: BorderRadius.circular(26)),
                    child: const Icon(Icons.heart_broken_outlined, color: Colors.white),
                  ),
                  onDismissed: (_) {
                    final p = _items[i];
                    setState(() => _items.removeAt(i));
                    DBHelper.instance.toggleFavorite(p);
                    toast(context, '“${p.title}” quitado de guardados');
                  },
                  child: _SavedTile(property: _items[i], onTap: () => openDetail(context, _items[i])),
                ),
              ),
            ),
      ],
    );
  }
}

class _SavedTile extends StatelessWidget {
  final Property property;
  final VoidCallback onTap;
  const _SavedTile({required this.property, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = property;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: HF.surface,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: HF.line),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(width: 104, height: 112, child: PropImage(p.imageUrl)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.district.toUpperCase(), style: HF.label(10)),
                  const SizedBox(height: 6),
                  Text(p.title, style: HF.display(20), maxLines: 2, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 6),
                  Text('${p.area} m² · ${p.bedrooms} dorm', style: HF.body(12.5, color: HF.muted)),
                  const SizedBox(height: 8),
                  Text(moneyShort(p.price), style: HF.body(15, weight: FontWeight.w700)),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: RotatedBox(quarterTurns: 3, child: CompareToggle(id: p.id!)),
            ),
          ],
        ),
      ),
    );
  }
}
