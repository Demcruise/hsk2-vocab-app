import 'package:flutter/material.dart';
import '../data/content.dart';
import '../data/models.dart';
import 'fi_sticker.dart';
import 'kit.dart';
import 'theme.dart';
import 'widgets.dart';

/// Radicals tab: search + grid; details open in a sheet.
class RadicalsScreen extends StatefulWidget {
  final ContentRepository content;
  final void Function(String hanziWord) onJumpWord;
  const RadicalsScreen({super.key, required this.content, required this.onJumpWord});

  @override
  State<RadicalsScreen> createState() => _RadicalsScreenState();
}

class _RadicalsScreenState extends State<RadicalsScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final q = _search.text.toLowerCase();
    final list = widget.content.radicals
        .where((r) =>
            q.isEmpty ||
            r.radical.contains(q) ||
            r.pinyin.toLowerCase().contains(q) ||
            r.meaning.toLowerCase().contains(q) ||
            r.explanation.toLowerCase().contains(q))
        .toList();
    final bottom = MediaQuery.paddingOf(context).bottom + 16;

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SearchField(controller: _search, hint: 'Search radicals', onChanged: () => setState(() {})),
          const SizedBox(height: 8),
          Text('${list.length} radicals in ${widget.content.vocab.length} ${widget.content.levelLabel} words',
              style: num_(size: 14, weight: FontWeight.w600, color: c.inkMuted)),
        ]),
      ),
      Expanded(
        child: list.isEmpty
            ? Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(24, 24, 24, bottom),
                  child: Column(children: [
                    const FiSticker.tile(),
                    const SizedBox(height: 12),
                    Text('No radicals match', style: tx(size: 18, weight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text('Try a different search.', style: tx(size: 15, color: c.inkMuted)),
                  ]),
                ),
              )
            : GridView.builder(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 140,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  mainAxisExtent: 24 + MediaQuery.textScalerOf(context).scale(98),
                ),
                itemCount: list.length,
                itemBuilder: (_, i) => _card(list[i]),
              ),
      ),
    ]);
  }

  Widget _card(RadicalEntry r) => AppCard(
        padding: const EdgeInsets.all(8),
        onTap: () => _open(r),
        child: SizedBox.expand(
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(r.radical, style: tx(size: 30, weight: FontWeight.w700, height: 1.2)),
            Text(r.pinyin, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(size: 14, weight: FontWeight.w700, color: context.c.accentText)),
            Text(r.meaning,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tx(size: 13, color: context.c.inkMuted, height: 1.2)),
          ]),
        ),
      );

  void _open(RadicalEntry r) => showAppSheet<void>(context, (ctx) {
        final c = ctx.c;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Text(r.radical, style: tx(size: 56, weight: FontWeight.w800, height: 1.1)),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.pinyin, style: tx(size: 18, weight: FontWeight.w700, color: c.accentText)),
                Text(r.meaning, style: tx(size: 16, weight: FontWeight.w700)),
                if (r.variant.isNotEmpty) Text('Full form: ${r.variant}', style: tx(size: 14, color: c.inkMuted)),
              ]),
            ),
          ]),
          if (r.explanation.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(r.explanation, style: tx(size: 15, color: c.inkMuted, height: 1.4)),
          ],
          SectionHeader('Characters', trailing: '${r.chars.length}'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final ch in r.chars)
              Pressable(
                onTap: () => HanziTooltip.show(context, ch),
                child: Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: squircle(c.card, radius: Radii.control),
                  child: Text(ch, textScaler: TextScaler.noScaling, style: tx(size: 24, weight: FontWeight.w700)),
                ),
              ),
          ]),
          SectionHeader('Words', trailing: '${r.words.length}'),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final w in r.words)
              AppChip(
                label: w,
                selected: false,
                onTap: () {
                  Navigator.pop(ctx);
                  widget.onJumpWord(w);
                },
              ),
          ]),
        ]);
      });
}
