import 'package:flutter/material.dart';

import '../core/theme.dart';

/// Imagen de propiedad con estado de carga y respaldo si falla la red.
class PropImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  const PropImage(this.url, {super.key, this.fit = BoxFit.cover});

  @override
  Widget build(BuildContext context) {
    if (url.trim().isEmpty) return const _Fallback();
    return Image.network(
      url,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const Skeleton();
      },
      frameBuilder: (context, child, frame, sync) {
        if (sync) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOut,
          child: child,
        );
      },
      errorBuilder: (_, __, ___) => const _Fallback(),
    );
  }
}

class _Fallback extends StatelessWidget {
  const _Fallback();
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE7DCCB), Color(0xFFC9B79C)],
          ),
        ),
        child: const Center(
          child: Icon(Icons.house_siding_rounded, size: 56, color: Color(0x88FFFFFF)),
        ),
      );
}

/// Aparición con fade + desplazamiento (entrada escalonada).
class FadeIn extends StatelessWidget {
  final Widget child;
  final int index;
  const FadeIn({super.key, required this.child, this.index = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 550 + (index.clamp(0, 6)) * 90),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 36 * (1 - v)), child: child),
      ),
      child: child,
    );
  }
}

/// Escala sutil al presionar.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const Pressable({super.key, required this.child, this.onTap, this.scale = 0.97});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? widget.scale : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Botón circular (glass o sólido).
class RoundButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color background;
  final Color color;
  final double size;
  const RoundButton({
    super.key,
    required this.icon,
    this.onTap,
    this.background = const Color(0xE6FBF9F5),
    this.color = HF.ink,
    this.size = 44,
  });

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.9,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: background, shape: BoxShape.circle),
          child: Icon(icon, color: color, size: size * 0.46),
        ),
      );
}

/// Pastilla de texto.
class Tag extends StatelessWidget {
  final String text;
  final Color background;
  final Color color;
  const Tag(this.text, {super.key, this.background = const Color(0xE6FBF9F5), this.color = HF.ink});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(40)),
        child: Text(text.toUpperCase(), style: HF.label(10.5, color: color)),
      );
}

/// Chip seleccionable con estilo propio.
class SelectChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  const SelectChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        scale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? HF.ink : HF.surface,
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: selected ? HF.ink : HF.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: selected ? HF.surface : HF.ink),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: HF.body(13.5, color: selected ? HF.surface : HF.ink, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      );
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(milliseconds: 1800)));
}

/// Encabezado de sección "— TÍTULO".
class SectionLabel extends StatelessWidget {
  final String text;
  const SectionLabel(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Row(
        children: [
          Container(width: 18, height: 1.2, color: HF.ink),
          const SizedBox(width: 10),
          Text(text.toUpperCase(), style: HF.label(11, color: HF.ink)),
        ],
      );
}

/// Estado vacío elegante.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget? action;
  const EmptyState({super.key, required this.icon, required this.title, required this.subtitle, this.action});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: HF.surface,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: HF.line),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: const BoxDecoration(color: HF.accentSoft, shape: BoxShape.circle),
              child: Icon(icon, color: HF.accent),
            ),
            const SizedBox(height: 20),
            Text(title, style: HF.display(26)),
            const SizedBox(height: 8),
            Text(subtitle, style: HF.body(14.5, color: HF.muted, height: 1.5)),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      );
}

/// Botón principal tipo pastilla.
class PillButton extends StatelessWidget {
  final String text;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool dark;
  final bool expand;
  const PillButton({super.key, required this.text, this.icon, this.onTap, this.dark = true, this.expand = false});

  @override
  Widget build(BuildContext context) {
    final fg = dark ? HF.surface : HF.ink;
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(text, style: HF.body(15, color: fg, weight: FontWeight.w600)),
        if (icon != null) ...[const SizedBox(width: 8), Icon(icon, size: 18, color: fg)],
      ],
    );
    return Pressable(
      onTap: onTap,
      child: Container(
        height: 54,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: dark ? HF.ink : HF.surface,
          borderRadius: BorderRadius.circular(40),
          border: dark ? null : Border.all(color: HF.line),
        ),
        child: content,
      ),
    );
  }
}

/// Bloque de carga que "respira" (skeleton) mientras llegan los datos.
class Skeleton extends StatefulWidget {
  final double? height;
  final double radius;
  const Skeleton({super.key, this.height, this.radius = 0});

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Container(
          height: widget.height,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Color.lerp(HF.line, const Color(0xFFEAE4D8), _c.value),
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      );
}
