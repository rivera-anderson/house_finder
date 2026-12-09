import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme.dart';
import '../data/db_helper.dart';
import '../data/seed.dart';
import '../models/property.dart';
import '../widgets/common.dart';

/// Formulario para CREAR (initial == null) o EDITAR una propiedad.
class FormScreen extends StatefulWidget {
  final Property? initial;
  const FormScreen({super.key, this.initial});
  @override
  State<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends State<FormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _address = TextEditingController(text: widget.initial?.address);
  late final _price = TextEditingController(text: widget.initial?.price.toString());
  late final _area = TextEditingController(text: widget.initial?.area.toString());
  late final _desc = TextEditingController(text: widget.initial?.description);
  late final _image = TextEditingController(text: widget.initial?.imageUrl ?? kGallery.first);

  late String _district = widget.initial?.district ?? kDistricts.first;
  late String _type = widget.initial?.type ?? kTypes.first;
  late int _beds = widget.initial?.bedrooms ?? 2;
  late int _baths = widget.initial?.bathrooms ?? 2;
  late int _parking = widget.initial?.parking ?? 1;
  late final Set<String> _features = {...?widget.initial?.features};
  bool _saving = false;

  bool get _editing => widget.initial != null;

  @override
  void dispose() {
    for (final c in [_title, _address, _price, _area, _desc, _image]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Campo obligatorio' : null;
  String? _positive(String? v) {
    final n = int.tryParse(v ?? '');
    if (n == null || n <= 0) return 'Ingresa un número mayor a 0';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    final p = Property(
      id: widget.initial?.id,
      title: _title.text.trim(),
      district: _district,
      address: _address.text.trim(),
      type: _type,
      price: int.parse(_price.text),
      area: int.parse(_area.text),
      bedrooms: _beds,
      bathrooms: _baths,
      parking: _parking,
      features: kFeatures.where(_features.contains).toList(),
      description: _desc.text.trim(),
      imageUrl: _image.text.trim(),
      isFavorite: widget.initial?.isFavorite ?? false,
      createdAt: widget.initial?.createdAt ?? DateTime.now(),
    );
    final db = DBHelper.instance;
    if (_editing) {
      await db.updateProperty(p);
    } else {
      await db.insertProperty(p);
    }
    if (!mounted) return;
    toast(context, _editing ? 'Cambios guardados' : 'Propiedad publicada');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: HF.bg,
      body: Form(
        key: _form,
        child: ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(24, top + 12, 24, 120 + bottom),
          children: [
            Row(
              children: [
                RoundButton(icon: Icons.close_rounded, background: HF.surface, onTap: () => Navigator.pop(context)),
                const Spacer(),
                Text(_editing ? 'EDITAR' : 'NUEVA', style: HF.label(11.5)),
              ],
            ),
            const SizedBox(height: 26),
            RichText(
              text: TextSpan(style: HF.display(42), children: [
                TextSpan(text: _editing ? 'Editar\n' : 'Publicar\n'),
                TextSpan(text: 'propiedad', style: HF.display(42, color: HF.accent, style: FontStyle.italic)),
              ]),
            ),
            const SizedBox(height: 30),

            // Imagen
            const SectionLabel('Imagen'),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: AspectRatio(aspectRatio: 1.7, child: PropImage(_image.text)),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: kGallery.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final selected = _image.text == kGallery[i];
                  return Pressable(
                    onTap: () => setState(() => _image.text = kGallery[i]),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 64,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: selected ? HF.accent : Colors.transparent, width: 2),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: PropImage(kGallery[i]),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _image,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.url,
              decoration: const InputDecoration(labelText: 'o pega una URL de imagen'),
            ),
            const SizedBox(height: 32),

            // Datos
            const SectionLabel('Datos generales'),
            const SizedBox(height: 14),
            TextFormField(
              controller: _title,
              validator: _required,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Título'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _district,
              borderRadius: BorderRadius.circular(18),
              dropdownColor: HF.surface,
              decoration: const InputDecoration(labelText: 'Distrito'),
              items: [for (final d in kDistricts) DropdownMenuItem(value: d, child: Text(d))],
              onChanged: (v) => setState(() => _district = v ?? _district),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Dirección'),
            ),
            const SizedBox(height: 20),
            Text('Tipo', style: HF.body(13, color: HF.muted)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in kTypes)
                  SelectChip(label: t, selected: _type == t, onTap: () => setState(() => _type = t)),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _price,
                    validator: _positive,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Precio (US\$)'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _area,
                    validator: _positive,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Área (m²)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),

            const SectionLabel('Ambientes'),
            const SizedBox(height: 8),
            _Stepper(label: 'Dormitorios', value: _beds, min: 0, onChanged: (v) => setState(() => _beds = v)),
            _Stepper(label: 'Baños', value: _baths, min: 1, onChanged: (v) => setState(() => _baths = v)),
            _Stepper(label: 'Cocheras', value: _parking, min: 0, onChanged: (v) => setState(() => _parking = v)),
            const SizedBox(height: 28),

            const SectionLabel('Características'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in kFeatures)
                  SelectChip(
                    label: f,
                    selected: _features.contains(f),
                    onTap: () => setState(() => _features.contains(f) ? _features.remove(f) : _features.add(f)),
                  ),
              ],
            ),
            const SizedBox(height: 32),

            const SectionLabel('Descripción'),
            const SizedBox(height: 14),
            TextFormField(
              controller: _desc,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                hintText: 'Cuenta qué hace especial a esta propiedad…',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 12 + bottom),
        color: HF.bg,
        child: PillButton(
          text: _saving ? 'Guardando…' : (_editing ? 'Guardar cambios' : 'Publicar propiedad'),
          icon: Icons.arrow_forward_rounded,
          expand: true,
          onTap: _saving ? null : _save,
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final int value;
  final int min;
  final ValueChanged<int> onChanged;
  const _Stepper({required this.label, required this.value, required this.min, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: HF.line))),
        child: Row(
          children: [
            Expanded(child: Text(label, style: HF.body(16))),
            RoundButton(
              icon: Icons.remove_rounded,
              background: HF.surface,
              size: 40,
              onTap: value > min ? () => onChanged(value - 1) : null,
            ),
            SizedBox(
              width: 48,
              child: Text('$value', textAlign: TextAlign.center, style: HF.display(24)),
            ),
            RoundButton(
              icon: Icons.add_rounded,
              background: HF.ink,
              color: HF.surface,
              size: 40,
              onTap: value < 10 ? () => onChanged(value + 1) : null,
            ),
          ],
        ),
      );
}
