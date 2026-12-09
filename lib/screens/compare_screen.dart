import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/compare_store.dart';
import '../data/db_helper.dart';
import '../models/property.dart';
import '../widgets/common.dart';
import 'detail_screen.dart';

class CompareScreen extends StatefulWidget {
  final VoidCallback onExplore;
  const CompareScreen({super.key, required this.onExplore});
  @override
  State<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends State<CompareScreen> {
  final _db = DBHelper.instance;
  List<Property> _props = [];
  List<Comparison> _saved = [];

  @override
  void initState() {
    super.initState();
    CompareStore.ids.addListener(_load);
    DBHelper.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    CompareStore.ids.removeListener(_load);
    DBHelper.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final props = await _db.propertiesByIds(CompareStore.ids.value);
    final saved = await _db.comparisons();
    if (!mounted) return;
    setState(() {
      _props = props;
      _saved = saved;
    });
  }

  /// Índice del mejor valor (menor o mayor). null si no aplica.
  int? _best(List<num> values, {required bool lowest}) {
    if (values.length < 2) return null;
    if (values.toSet().length == 1) return null;
    var idx = 0;
    for (var i = 1; i < values.length; i++) {
      if (lowest ? values[i] < values[idx] : values[i] > values[idx]) idx = i;
    }
    return idx;
  }

  Future<String?> _askName({String initial = ''}) {
    final ctrl = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: HF.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        title: Text(initial.isEmpty ? 'Guardar comparación' : 'Renombrar', style: HF.display(26)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(hintText: 'Ej. Opciones Miraflores'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancelar', style: HF.body(14, weight: FontWeight.w600)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: Text('Guardar', style: HF.body(14, color: HF.accent, weight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_props.length < 2) {
      toast(context, 'Selecciona al menos 2 propiedades');
      return;
    }
    final name = await _askName();
    if (name == null || name.isEmpty) return;
    await _db.insertComparison(name, _props.map((p) => p.id!).toList());
    if (mounted) toast(context, 'Comparación guardada');
  }

  Future<void> _rename(Comparison c) async {
    final name = await _askName(initial: c.name);
    if (name == null || name.isEmpty) return;
    await _db.renameComparison(c.id!, name);
  }

  Future<void> _deleteSaved(Comparison c) async {
    await _db.deleteComparison(c.id!);
    if (mounted) toast(context, 'Comparación eliminada');
  }

  List<Widget> _cols(List<Widget> children) {
    final out = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) out.add(const SizedBox(width: 10));
      out.add(Expanded(child: children[i]));
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(24, top + 18, 24, 190),
      children: [
        Text('ANÁLISIS', style: HF.label(11.5)),
        const SizedBox(height: 18),
        RichText(
          text: TextSpan(style: HF.display(52), children: [
            const TextSpan(text: 'Comparar'),
            TextSpan(
              text: ' ${_props.length}/${CompareStore.max}',
              style: HF.display(52, color: HF.accent, style: FontStyle.italic),
            ),
          ]),
        ),
        const SizedBox(height: 10),
        Text('Hasta tres propiedades, lado a lado. Resaltamos el mejor valor de cada fila.',
            style: HF.body(14.5, color: HF.muted, height: 1.5)),
        const SizedBox(height: 28),
        if (_props.isEmpty)
          EmptyState(
            icon: Icons.compare_arrows_rounded,
            title: 'Nada que comparar',
            subtitle: 'Toca “Comparar” en las propiedades que te interesen o abre una comparación guardada.',
            action: PillButton(text: 'Ir a explorar', icon: Icons.arrow_forward_rounded, onTap: widget.onExplore),
          )
        else ..._table(),
        const SizedBox(height: 44),
        const SectionLabel('Comparaciones guardadas'),
        const SizedBox(height: 16),
        if (_saved.isEmpty)
          Text('Todavía no guardas comparaciones.', style: HF.body(14, color: HF.muted))
        else
          for (final c in _saved) _SavedComparisonTile(
            comparison: c,
            onOpen: () {
              CompareStore.set(c.propertyIds);
              toast(context, 'Abriendo “${c.name}”');
            },
            onRename: () => _rename(c),
            onDelete: () => _deleteSaved(c),
          ),
      ],
    );
  }

  List<Widget> _table() {
    final ps = _props;
    final bestPpm = _best(ps.map((p) => p.pricePerM2).toList(), lowest: true);
    final features = <String>{for (final p in ps) ...p.features}.toList()
      ..sort((a, b) => kFeatures.indexOf(a).compareTo(kFeatures.indexOf(b)));

    return [
      // Encabezados
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: _cols([
          for (final p in ps)
            FadeIn(
              key: ValueKey('cmp-${p.id}'),
              child: Pressable(
                onTap: () => openDetail(context, p),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AspectRatio(
                      aspectRatio: 0.82,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(20),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            PropImage(p.imageUrl),
                            Positioned(
                              top: 6,
                              right: 6,
                              child: RoundButton(
                                icon: Icons.close_rounded,
                                size: 30,
                                onTap: () => CompareStore.remove(p.id!),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(p.title, style: HF.display(17, height: 1.1), maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 20),
      if (bestPpm != null)
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: HF.ink, borderRadius: BorderRadius.circular(24)),
          child: Row(
            children: [
              const Icon(Icons.auto_awesome_rounded, color: HF.accent),
              const SizedBox(width: 14),
              Expanded(
                child: RichText(
                  text: TextSpan(style: HF.body(14, color: const Color(0xCCFBF9F5), height: 1.5), children: [
                    const TextSpan(text: 'Mejor valor: '),
                    TextSpan(text: ps[bestPpm].title, style: HF.body(14, color: HF.surface, weight: FontWeight.w700)),
                    TextSpan(text: ' tiene el precio por m² más bajo (${money(ps[bestPpm].pricePerM2)}).'),
                  ]),
                ),
              ),
            ],
          ),
        ),
      const SizedBox(height: 8),
      _row('Precio', [for (final p in ps) moneyShort(p.price)], _best(ps.map((p) => p.price).toList(), lowest: true)),
      _row('Precio / m²', [for (final p in ps) money(p.pricePerM2)], bestPpm),
      _row('Área', [for (final p in ps) '${p.area} m²'], _best(ps.map((p) => p.area).toList(), lowest: false)),
      _row('Dormitorios', [for (final p in ps) '${p.bedrooms}'], _best(ps.map((p) => p.bedrooms).toList(), lowest: false)),
      _row('Baños', [for (final p in ps) '${p.bathrooms}'], _best(ps.map((p) => p.bathrooms).toList(), lowest: false)),
      _row('Cocheras', [for (final p in ps) '${p.parking}'], _best(ps.map((p) => p.parking).toList(), lowest: false)),
      _row('Distrito', [for (final p in ps) p.district], null),
      _row('Tipo', [for (final p in ps) p.type], null),
      for (final f in features)
        _rowWidgets(f, [
          for (final p in ps)
            p.features.contains(f)
                ? const Icon(Icons.check_circle_rounded, color: HF.sage, size: 20)
                : const Icon(Icons.remove_rounded, color: HF.line, size: 20),
        ]),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: PillButton(text: 'Guardar', icon: Icons.bookmark_add_outlined, expand: true, onTap: _save),
          ),
          const SizedBox(width: 10),
          PillButton(text: 'Limpiar', dark: false, onTap: CompareStore.clear),
        ],
      ),
    ];
  }

  Widget _row(String label, List<String> values, int? best) => _rowWidgets(label, [
        for (var i = 0; i < values.length; i++)
          i == best
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: HF.accentSoft, borderRadius: BorderRadius.circular(8)),
                  child: Text(values[i], style: HF.body(13.5, color: HF.accent, weight: FontWeight.w700)),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(values[i], style: HF.body(13.5, weight: FontWeight.w500)),
                ),
      ]);

  Widget _rowWidgets(String label, List<Widget> cells) => Container(
        padding: const EdgeInsets.symmetric(vertical: 13),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: HF.line))),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label.toUpperCase(), style: HF.label(9.5)),
            const SizedBox(height: 8),
            Row(children: _cols([for (final c in cells) Align(alignment: Alignment.centerLeft, child: c)])),
          ],
        ),
      );
}

class _SavedComparisonTile extends StatelessWidget {
  final Comparison comparison;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  const _SavedComparisonTile({
    required this.comparison,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final c = comparison;
    final d = c.createdAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Pressable(
        onTap: onOpen,
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 16, 8, 16),
          decoration: BoxDecoration(
            color: HF.surface,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: HF.line),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: HF.accentSoft, shape: BoxShape.circle),
                child: Text('${c.propertyIds.length}', style: HF.display(20, color: HF.accent)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(c.name, style: HF.display(20), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${c.propertyIds.length} propiedades · ${two(d.day)}/${two(d.month)}/${d.year}',
                        style: HF.body(12.5, color: HF.muted)),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                color: HF.surface,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                icon: const Icon(Icons.more_horiz_rounded, color: HF.ink),
                onSelected: (v) {
                  if (v == 'open') onOpen();
                  if (v == 'rename') onRename();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'open', child: Text('Abrir', style: HF.body(14))),
                  PopupMenuItem(value: 'rename', child: Text('Renombrar', style: HF.body(14))),
                  PopupMenuItem(
                    value: 'delete',
                    child: Text('Eliminar', style: HF.body(14, color: HF.accent, weight: FontWeight.w600)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
