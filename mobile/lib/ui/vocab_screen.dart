import 'package:flutter/material.dart';
import '../data/app_state.dart';
import '../data/content.dart';
import '../data/models.dart';
import 'fi_sticker.dart';
import 'kit.dart';
import 'theme.dart';
import 'widgets.dart';

/// Words tab: search, memorized filter, A–Z groups, mark per word or per group.
class VocabScreen extends StatefulWidget {
  final AppState state;
  final ContentRepository content;
  const VocabScreen({super.key, required this.state, required this.content});

  @override
  State<VocabScreen> createState() => _VocabScreenState();
}

class _VocabScreenState extends State<VocabScreen> {
  final _search = TextEditingController();

  AppState get S => widget.state;
  ContentRepository get R => widget.content;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: S,
        builder: (context, _) {
          final q = _search.text.toLowerCase();
          final filtered = R.vocab.where((v) {
            final k = S.isKnown(v.id);
            if (S.vf == 'belum' && k) return false;
            if (S.vf == 'sudah' && !k) return false;
            return ContentRepository.matches(v, q);
          }).toList();
          // Flat rows (letter header or word) so the list stays lazy.
          final rows = <Object>[
            for (final g in ContentRepository.alphaGroups(filtered)) ...[g, ...g.value],
          ];
          final known = R.vocab.where((v) => S.isKnown(v.id)).length;

          return Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SearchField(controller: _search, hint: 'Search hanzi, pinyin, or meaning', onChanged: () => setState(() {})),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final (key, label) in const [('semua', 'All'), ('belum', 'Not memorized'), ('sudah', 'Memorized')])
                    AppChip(
                      label: label,
                      selected: S.vf == key,
                      onTap: () {
                        S.vf = key;
                        S.save();
                      },
                    ),
                ]),
                const SizedBox(height: 8),
                Text('$known of ${R.vocab.length} memorized', style: num_(size: 14, weight: FontWeight.w600, color: context.c.inkMuted)),
              ]),
            ),
            Expanded(
              child: rows.isEmpty
                  ? _empty()
                  : ListView.builder(
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.paddingOf(context).bottom + 16),
                      itemCount: rows.length,
                      itemBuilder: (_, i) {
                        final r = rows[i];
                        if (r is VocabWord) {
                          return _row(r, first: rows[i - 1] is! VocabWord, last: i + 1 == rows.length || rows[i + 1] is! VocabWord);
                        }
                        return _header(r as MapEntry<String, List<VocabWord>>);
                      },
                    ),
            ),
          ]);
        },
      );

  Widget _empty() {
    final searching = _search.text.isNotEmpty;
    final (title, sub) = searching
        ? ('No words match', 'Try a different search or filter.')
        : S.vf == 'sudah'
            ? ('Nothing memorized yet', 'Mark a word with the check button and it shows up here.')
            : ('Every word is memorized', 'Switch to All to see the full list.');
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, MediaQuery.paddingOf(context).bottom + 24),
        child: Column(children: [
          searching ? const FiSticker.loupe() : const FiSticker.sprout(),
          const SizedBox(height: 12),
          Text(title, style: tx(size: 18, weight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(sub, textAlign: TextAlign.center, style: tx(size: 15, color: context.c.inkMuted)),
        ]),
      ),
    );
  }

  Widget _header(MapEntry<String, List<VocabWord>> g) {
    final list = g.value;
    final all = list.every((v) => S.isKnown(v.id));
    final count = '${list.length} word${list.length == 1 ? '' : 's'}';
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Semantics(header: true, child: Text(g.key, style: tx(size: 18, weight: FontWeight.w800))),
        const SizedBox(width: 8),
        Expanded(child: Text(count, style: tx(size: 14, color: context.c.inkMuted))),
        TextButton(
          onPressed: () {
            S.markGroup(list.map((v) => v.id), !all);
            toast(context, '$count ${all ? 'unmarked' : 'marked as memorized'}');
          },
          style: TextButton.styleFrom(foregroundColor: context.c.accentText, minimumSize: const Size(44, 44)),
          child: Text(all ? 'Unmark all' : 'Mark all', style: tx(size: 14, weight: FontWeight.w700)),
        ),
      ]),
    );
  }

  Widget _row(VocabWord v, {required bool first, required bool last}) {
    final c = context.c;
    final lv = S.wordLevel(v.id);
    return Container(
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.vertical(
          top: first ? const Radius.circular(Radii.card) : Radius.zero,
          bottom: last ? const Radius.circular(Radii.card) : Radius.zero,
        ),
      ),
      child: Row(children: [
        Expanded(
          child: Pressable(
            onTap: () => _openWord(v),
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
              decoration: last ? null : BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: '${v.hanzi}  ', style: tx(size: 18, weight: FontWeight.w700)),
                  TextSpan(text: v.pinyin, style: tx(size: 14, color: c.accentText)),
                ])),
                Text(v.meaning, maxLines: 1, overflow: TextOverflow.ellipsis, style: tx(size: 14, color: c.inkMuted)),
                if (lv > 0) ...[
                  const SizedBox(height: 6),
                  SizedBox(width: 48, child: AppProgress(pct: lv / 3, height: 4)),
                ],
              ]),
            ),
          ),
        ),
        KnownButton(known: S.isKnown(v.id), word: v.hanzi, onTap: () => S.toggleKnown(v.id)),
        const SizedBox(width: 4),
      ]),
    );
  }

  void _openWord(VocabWord v) {
    final rad = R.radicalFor(v.hanzi);
    showAppSheet<void>(context, (ctx) {
      final c = ctx.c;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(v.hanzi, style: tx(size: 48, weight: FontWeight.w800, height: 1.15)),
              Text(v.pinyin, style: tx(size: 18, weight: FontWeight.w700, color: c.accentText)),
            ]),
          ),
          SpeakButton(onTap: () => TtsServiceHolder.instance.speak(v.hanzi)),
        ]),
        const SizedBox(height: 8),
        Text(v.meaning, style: tx(size: 17, weight: FontWeight.w700)),
        if (v.traditional != v.hanzi) Text('Traditional: ${v.traditional}', style: tx(size: 14, color: c.inkMuted)),
        if (rad != null) Text('Radical ${rad.radical} (${rad.pinyin}), ${rad.meaning}', style: tx(size: 14, color: c.inkMuted)),
        if (v.sentences.isNotEmpty) ...[
          const SectionHeader('Examples'),
          for (final s in v.sentences) SentenceCard(s, onSpeak: () => TtsServiceHolder.instance.speak(s.hanzi)),
        ],
      ]);
    });
  }
}
