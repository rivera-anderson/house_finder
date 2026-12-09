import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../models/property.dart';
import 'common.dart';

/// Hoja inferior con filtros avanzados. Devuelve el filtro nuevo o null.
Future<PropertyFilter?> showFilterSheet(BuildContext context, PropertyFilter current) {
  return showModalBottomSheet<PropertyFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: HF.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
    builder: (_) => _FilterSheet(initial: current.copy()),
  );
}

class _FilterSheet extends StatefulWidget {
  final PropertyFilter initial;
  const _FilterSheet({required this.initial});
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late PropertyFilter f = widget.initial;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: h * 0.88),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: HF.line, borderRadius: BorderRadius.circular(4))),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 8),
              child: Row(
                children: [
                  Expanded(child: Text('Filtros', style: HF.display(34))),
                  TextButton(
                    onPressed: () => setState(() {
                      f = PropertyFilter(query: f.query, districts: f.districts);
                    }),
                    child: Text('Limpiar', style: HF.body(14, color: HF.accent, weight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  const SectionLabel('Precio'),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Text(moneyShort(f.minPrice), style: HF.display(22)),
                      const Spacer(),
                      Text(f.maxPrice >= kMaxPrice ? '${moneyShort(kMaxPrice)}+' : moneyShort(f.maxPrice),
                          style: HF.display(22)),
                    ],
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: HF.ink,
                      inactiveTrackColor: HF.line,
                      thumbColor: HF.ink,
                      overlayColor: HF.fade(HF.ink, 0.08),
                      trackHeight: 2,
                    ),
                    child: RangeSlider(
                      min: 0,
                      max: kMaxPrice,
                      divisions: 60,
                      values: RangeValues(f.minPrice, f.maxPrice),
                      onChanged: (v) => setState(() {
                        f.minPrice = v.start;
                        f.maxPrice = v.end;
                      }),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const SectionLabel('Ubicación'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final d in kDistricts)
                        SelectChip(
                          label: d,
                          icon: Icons.place_outlined,
                          selected: f.districts.contains(d),
                          onTap: () => setState(() => f.districts.contains(d) ? f.districts.remove(d) : f.districts.add(d)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('Tipo'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in kTypes)
                        SelectChip(
                          label: t,
                          selected: f.types.contains(t),
                          onTap: () => setState(() => f.types.contains(t) ? f.types.remove(t) : f.types.add(t)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('Dormitorios'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final n in [0, 1, 2, 3, 4])
                        SelectChip(
                          label: n == 0 ? 'Todos' : '$n+',
                          selected: f.minBedrooms == n,
                          onTap: () => setState(() => f.minBedrooms = n),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('Características'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final ft in kFeatures)
                        SelectChip(
                          label: ft,
                          selected: f.features.contains(ft),
                          onTap: () => setState(() => f.features.contains(ft) ? f.features.remove(ft) : f.features.add(ft)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const SectionLabel('Ordenar por'),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in SortBy.values)
                        SelectChip(
                          label: kSortLabels[s]!,
                          selected: f.sort == s,
                          onTap: () => setState(() => f.sort = s),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: PillButton(
                text: 'Ver resultados',
                icon: Icons.arrow_forward_rounded,
                expand: true,
                onTap: () => Navigator.pop(context, f),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
