import 'package:material_ui/material_ui.dart';
import 'package:neos/core/appearance.dart';

import 'portal_game.dart';

class MiniGames extends StatelessWidget {
  const MiniGames({super.key});
  @override
  Widget build(BuildContext context) => selectedGame == 0
      ? const PortalGame()
      : _Puzzle(key: ValueKey(selectedGame), pairs: selectedGame == 1);
}

class _Puzzle extends StatefulWidget {
  const _Puzzle({super.key, required this.pairs});
  final bool pairs;
  @override
  State<_Puzzle> createState() => _PuzzleState();
}

class _PuzzleState extends State<_Puzzle> {
  static const symbols = [
    Icons.star,
    Icons.bolt,
    Icons.favorite,
    Icons.shield,
    Icons.diamond,
    Icons.rocket_launch,
  ];
  final deck = List.generate(12, (i) => i % 6);
  final shown = <int>{};
  final picks = <int>[];
  int moves = 0;
  bool get won => widget.pairs ? shown.length == 12 : shown.isEmpty;
  @override
  void initState() {
    super.initState();
    reset();
  }

  void flip(int i) {
    for (final j in [
      i,
      if (i % 4 != 0) i - 1,
      if (i % 4 != 3) i + 1,
      if (i >= 4) i - 4,
      if (i < 8) i + 4,
    ]) {
      if (!shown.remove(j)) {
        shown.add(j);
      }
    }
  }

  void reset() {
    moves = 0;
    shown.clear();
    picks.clear();
    deck.shuffle();
    if (!widget.pairs) {
      for (final i in (List.generate(12, (i) => i)..shuffle()).take(4)) {
        flip(i);
      }
      if (shown.isEmpty) {
        flip(5);
      }
    }
  }

  void tap(int i) {
    if (won) return;
    setState(() {
      if (!widget.pairs) {
        flip(i);
        moves++;
        return;
      }
      if (shown.contains(i)) return;
      if (picks.length == 2) {
        picks.clear();
      }
      if (picks.contains(i)) return;
      picks.add(i);
      if (picks.length == 2) {
        moves++;
        if (deck[picks.first] == deck[i]) {
          shown.addAll(picks);
          picks.clear();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final accent = palettes[palette].$4;
    final hint = won
        ? tr('Победа!', 'You win!')
        : widget.pairs
        ? tr('Найди 6 пар', 'Find 6 pairs')
        : tr('Погаси свет • меняется крест', 'Lights out • toggle a cross');
    return Column(
      children: [
        SizedBox(
          height: 40,
          child: Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    hint,
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Text('  $moves', style: const TextStyle(color: Colors.white)),
              IconButton(
                tooltip: tr('Новая игра', 'New game'),
                onPressed: () => setState(reset),
                icon: Icon(Icons.refresh, color: accent, size: 21),
              ),
            ],
          ),
        ),
        Expanded(
          child: Column(
            children: [
              for (var row = 0; row < 3; row++)
                Expanded(
                  child: Row(
                    children: [
                      for (var col = 0; col < 4; col++)
                        Expanded(child: tile(row * 4 + col, accent)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget tile(int i, Color color) {
    final visible = shown.contains(i) || picks.contains(i);
    final tint = picks.contains(i) ? palettes[palette].$3 : color;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: GestureDetector(
        key: ValueKey('cell-$i'),
        onTap: () => tap(i),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: visible
                ? tint.withValues(alpha: .21)
                : const Color(0xcc111723),
            border: Border.all(color: visible ? tint : Colors.white24),
          ),
          child: FittedBox(
            child: Icon(
              widget.pairs
                  ? (visible ? symbols[deck[i]] : Icons.question_mark)
                  : Icons.circle,
              size: visible ? 23 : 13,
              color: visible ? tint : Colors.white38,
            ),
          ),
        ),
      ),
    );
  }
}
