import 'package:flutter/material.dart';
import 'theme.dart';

/// Tap target with the app's press feedback, keyboard focus and semantics.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? label; // replaces the child's own semantics when set
  final bool? selected;
  final double radius;
  const Pressable({super.key, required this.child, this.onTap, this.onLongPress, this.label, this.selected, this.radius = Radii.control});

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final body = AnimatedScale(
      scale: _down ? .97 : 1,
      duration: motion(context, 120),
      curve: easeOutStrong,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: squircle(Colors.transparent,
            radius: widget.radius, side: _focus ? BorderSide(color: context.c.ink, width: 2) : BorderSide.none),
        child: widget.child,
      ),
    );
    return Semantics(
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selected,
      label: widget.label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: widget.onTap,
          onLongPress: widget.onLongPress,
          onHighlightChanged: (v) => setState(() => _down = v),
          onFocusChange: (v) => setState(() => _focus = v),
          focusColor: Colors.transparent,
          hoverColor: Colors.transparent,
          child: widget.label == null ? body : ExcludeSemantics(child: body),
        ),
      ),
    );
  }
}

enum ButtonKind { primary, secondary, danger }

class AppButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final ButtonKind kind;
  final bool wide;
  const AppButton({super.key, required this.label, this.icon, this.onTap, this.kind = ButtonKind.primary, this.wide = true});
  const AppButton.secondary({super.key, required this.label, this.icon, this.onTap, this.wide = true}) : kind = ButtonKind.secondary;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final off = onTap == null;
    final (bg, fg) = switch (kind) {
      _ when off => (c.soft, c.inkMuted),
      ButtonKind.primary => (c.cta, c.onCta),
      ButtonKind.secondary => (c.soft, c.ink),
      ButtonKind.danger => (c.badSoft, c.bad),
    };
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: motion(context, 150),
        width: wide ? double.infinity : null,
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: squircle(bg, radius: Radii.control),
        child: Row(
          mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[Icon(icon, size: 20, color: fg), const SizedBox(width: 8)],
            Flexible(
              child: Text(label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tx(size: 15, weight: FontWeight.w700, color: fg)),
            ),
          ],
        ),
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final VoidCallback? onTap;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final body = Container(padding: padding, decoration: squircle(color ?? context.c.card), child: child);
    return onTap == null ? body : Pressable(onTap: onTap, radius: Radii.card, child: body);
  }
}

class AppProgress extends StatelessWidget {
  final double pct; // 0..1
  final double height;
  final Color? track;
  const AppProgress({super.key, required this.pct, this.height = 8, this.track});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final v = pct.clamp(0.0, 1.0);
    return Semantics(
      value: '${(v * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          width: double.infinity,
          height: height,
          child: ColoredBox(
            color: track ?? c.soft,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: v),
              duration: motion(context, 300),
              curve: easeOutStrong,
              builder: (_, x, __) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: x,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: c.accent, borderRadius: BorderRadius.circular(height)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum OptionState { idle, selected, right, wrong, dim }

/// Full-width answer / choice row.
class OptionTile extends StatelessWidget {
  final String label;
  final String? sub;
  final IconData? icon;
  final OptionState state;
  final VoidCallback? onTap;
  final bool center;
  final double labelSize;
  const OptionTile({super.key, required this.label, this.sub, this.icon, this.state = OptionState.idle, this.onTap, this.center = false, this.labelSize = 16});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final (bg, fg) = switch (state) {
      OptionState.idle => (c.card, c.ink),
      OptionState.selected => (c.accent, c.onAccent),
      OptionState.right => (c.goodSoft, c.good),
      OptionState.wrong => (c.badSoft, c.bad),
      OptionState.dim => (c.card, c.inkMuted),
    };
    final mark = switch (state) {
      OptionState.right => Icons.check_circle_rounded,
      OptionState.wrong => Icons.cancel_rounded,
      _ => null,
    };
    return Pressable(
      onTap: onTap,
      selected: state == OptionState.selected,
      child: AnimatedContainer(
        duration: motion(context, 150),
        width: double.infinity,
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: squircle(bg, radius: Radii.control),
        child: Row(children: [
          if (icon != null) ...[Icon(icon, size: 22, color: fg), const SizedBox(width: 12)],
          if (center) const SizedBox(width: 22), // the mark's slot, so text never rewraps
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.start,
              children: [
                Text(label,
                    textAlign: center ? TextAlign.center : TextAlign.start,
                    style: tx(size: labelSize, weight: FontWeight.w700, color: fg)),
                if (sub != null)
                  Text(sub!,
                      textAlign: center ? TextAlign.center : TextAlign.start,
                      style: tx(size: 13, color: state == OptionState.idle ? c.inkMuted : fg)),
              ],
            ),
          ),
          if (mark != null) Icon(mark, size: 22, color: fg) else if (center) const SizedBox(width: 22),
        ]),
      ),
    );
  }
}

/// Filter pill. Draws 36 px tall inside a 44 px touch area.
class AppChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const AppChip({super.key, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Pressable(
      onTap: onTap,
      selected: selected,
      radius: Radii.pill,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: AnimatedContainer(
          duration: motion(context, 150),
          constraints: const BoxConstraints(minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(color: selected ? c.accent : c.card, borderRadius: BorderRadius.circular(Radii.pill)),
          child: Text(label, style: tx(size: 14, weight: FontWeight.w700, color: selected ? c.onAccent : c.ink)),
        ),
      ),
    );
  }
}

class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;
  const SearchField({super.key, required this.controller, required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    OutlineInputBorder border(BorderSide s) => OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.control), borderSide: s);
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      textInputAction: TextInputAction.search,
      onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
      style: tx(size: 15, color: c.ink),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: tx(size: 15, color: c.inkMuted),
        prefixIcon: Icon(Icons.search_rounded, color: c.inkMuted),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear search',
                icon: Icon(Icons.close_rounded, color: c.inkMuted),
                onPressed: () {
                  controller.clear();
                  onChanged();
                },
              ),
        filled: true,
        fillColor: c.soft,
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: border(BorderSide.none),
        enabledBorder: border(BorderSide.none),
        focusedBorder: border(BorderSide(color: c.ink, width: 1.5)),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final String? trailing;
  const SectionHeader(this.title, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 12),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(title, style: tx(size: 18, weight: FontWeight.w800)))),
          if (trailing != null) Text(trailing!, style: num_(size: 14, weight: FontWeight.w700, color: context.c.inkMuted)),
        ]),
      );
}

/// Round tinted icon used at the start of rows and tiles.
class IconBadge extends StatelessWidget {
  final IconData icon;
  final double size;
  const IconBadge(this.icon, {super.key, this.size = 44});

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: squircle(context.c.soft, radius: Radii.control),
        child: Icon(icon, size: size * .54, color: context.c.accentText),
      );
}

class StatTile extends StatelessWidget {
  final IconData icon;
  final int value;
  final String label;
  final String prefix, suffix;
  final Color? color;
  const StatTile({super.key, required this.icon, required this.value, required this.label, this.prefix = '', this.suffix = '', this.color});

  @override
  Widget build(BuildContext context) => AppCard(
        color: color,
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Icon(icon, size: 24, color: context.c.accentText),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: CountUp(value, prefix: prefix, suffix: suffix, style: num_(size: 18)),
              ),
              Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(size: 13, color: context.c.inkMuted)),
            ]),
          ),
        ]),
      );
}

/// Lays children out in rows of [columns]; each row is as tall as its tallest
/// child, so large text never overflows a fixed aspect ratio.
class TileGrid extends StatelessWidget {
  final int columns;
  final List<Widget> children;
  const TileGrid({super.key, this.columns = 2, required this.children});

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var i = 0; i < children.length; i += columns)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: 8),
                  Expanded(child: j < children.length ? children[j] : const SizedBox.shrink()),
                ],
              ]),
            ),
          ),
      ]);
}

/// Close button + progress bar shared by every full-screen exercise.
class SessionHeader extends StatelessWidget {
  final VoidCallback? onClose;
  final double pct;
  final Widget? trailing;
  const SessionHeader({super.key, required this.onClose, required this.pct, this.trailing});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
        child: Row(children: [
          IconButton(tooltip: 'Close', onPressed: onClose, icon: const Icon(Icons.close_rounded), color: context.c.inkMuted),
          Expanded(child: AppProgress(pct: pct, track: context.c.card)),
          if (trailing != null) ...[const SizedBox(width: 12), trailing!],
        ]),
      );
}

/// Round speaker button.
class SpeakButton extends StatelessWidget {
  final VoidCallback onTap;
  final double size;
  final String label;
  const SpeakButton({super.key, required this.onTap, this.size = 44, this.label = 'Play audio'});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        label: label,
        radius: Radii.pill,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(color: context.c.accent, shape: BoxShape.circle),
          child: Icon(Icons.volume_up_rounded, size: size * .5, color: context.c.onAccent),
        ),
      );
}

/// Quiet speaker icon for use inside text rows.
class SpeakIcon extends StatelessWidget {
  final VoidCallback onTap;
  const SpeakIcon({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) =>
      IconButton(tooltip: 'Play audio', onPressed: onTap, icon: const Icon(Icons.volume_up_rounded, size: 22), color: context.c.accentText);
}

class CountUp extends StatelessWidget {
  final int value;
  final String prefix, suffix;
  final TextStyle style;
  const CountUp(this.value, {super.key, this.prefix = '', this.suffix = '', required this.style});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.toDouble()),
        duration: motion(context, 600),
        curve: easeOutStrong,
        builder: (_, v, __) => Text('$prefix${v.round()}$suffix', style: style),
      );
}

/// Plays once on mount: fade + rise, or a springy scale when [pop] is set.
class Enter extends StatefulWidget {
  final Widget child;
  final int delay; // ms
  final bool pop;
  const Enter({super.key, required this.child, this.delay = 0, this.pop = false});

  @override
  State<Enter> createState() => _EnterState();
}

class _EnterState extends State<Enter> with SingleTickerProviderStateMixin {
  static const _ms = 260;
  late final _c = AnimationController(vsync: this, duration: Duration(milliseconds: _ms + widget.delay))..forward();
  late final _t = CurvedAnimation(
    parent: _c,
    curve: Interval(widget.delay / (_ms + widget.delay), 1, curve: widget.pop ? Curves.easeOutBack : easeOutStrong),
  );

  @override
  void dispose() {
    _t.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = reduceMotion(context);
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (_, child) => Opacity(
        opacity: _t.value.clamp(0.0, 1.0),
        child: still
            ? child
            : widget.pop
                ? Transform.scale(scale: .85 + .15 * _t.value, child: child)
                : Transform.translate(offset: Offset(0, 12 * (1 - _t.value)), child: child),
      ),
    );
  }
}

/// One number on a result screen.
typedef Stat = ({int value, String prefix, String suffix, String label});

/// End-of-session screen: hero pops in, stats count up one after another.
class ResultView extends StatelessWidget {
  final Widget hero;
  final String title;
  final String sub;
  final List<Stat> stats;
  final List<Widget> actions;
  const ResultView({super.key, required this.hero, required this.title, required this.sub, required this.stats, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Enter(pop: true, child: hero),
      const SizedBox(height: 16),
      Semantics(header: true, child: Text(title, textAlign: TextAlign.center, style: tx(size: 24, weight: FontWeight.w800))),
      const SizedBox(height: 4),
      Text(sub, textAlign: TextAlign.center, style: tx(size: 15, color: c.inkMuted)),
      const SizedBox(height: 24),
      TileGrid(columns: stats.length, children: [
        for (final (i, s) in stats.indexed)
          Enter(
            delay: 80 + i * 40,
            child: AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: CountUp(s.value, prefix: s.prefix, suffix: s.suffix, style: num_(size: 22, color: c.accentText)),
                ),
                Text(s.label, textAlign: TextAlign.center, style: tx(size: 13, color: c.inkMuted)),
              ]),
            ),
          ),
      ]),
      const SizedBox(height: 24),
      for (final (i, a) in actions.indexed) ...[if (i > 0) const SizedBox(height: 8), a],
    ]);
  }
}

/// Bottom sheet with the app's padding; scrolls when content is tall.
Future<T?> showAppSheet<T>(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 560),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: builder(ctx)),
      ),
    );

OverlayEntry? _toastEntry;

/// Short message under the header, clear of the bottom buttons. A new one replaces the old one.
void toast(BuildContext context, String msg) {
  final overlay = Overlay.of(context, rootOverlay: true);
  if (_toastEntry?.mounted ?? false) _toastEntry!.remove();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Toast(msg, onDone: () {
      if (entry.mounted) entry.remove();
    }),
  );
  _toastEntry = entry;
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  final String msg;
  final VoidCallback onDone;
  const _Toast(this.msg, {required this.onDone});

  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  // preserve: the message must stay readable when animations are disabled
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900), animationBehavior: AnimationBehavior.preserve)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Positioned(
      top: 64 + MediaQuery.paddingOf(context).top,
      left: 24,
      right: 24,
      child: IgnorePointer(
        child: FadeTransition(
          opacity: TweenSequence([
            TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0), weight: 8),
            TweenSequenceItem(tween: ConstantTween(1.0), weight: 84),
            TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0), weight: 8),
          ]).animate(_c),
          child: Center(
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(Radii.pill)),
                  child: Text(widget.msg, textAlign: TextAlign.center, style: tx(size: 14, weight: FontWeight.w700, color: c.bg)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
