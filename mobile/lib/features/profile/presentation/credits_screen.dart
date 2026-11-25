import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../core/layout/breakpoints.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/board.dart';
import '../../../core/widgets/lucky7_logo.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../auth/presentation/login_screen.dart' show BoardEdge;

/// One member of the department, as a title deed with a drawn token.
class _Player {
  const _Player(this.name, this.role, this.line, this.color);
  final String name;
  final String role;
  final String line;
  final Color color;

  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();
}

const _vp = _Player(
  'Ahmed Ghoul',
  'Vice President Finance',
  'Responsible for the whole department. He set the rules of the game, drew every square of the board and kept the bank of the LC honest from GO to the last roll.',
  Color(0xFFE31B23),
);
const _fm = _Player(
  'Yassine Tmimi',
  'Finance Manager',
  'Managed the finances under the VP: every dinar counted, checked and placed on the right square.',
  Color(0xFFC8102E),
);
const _support = [
  _Player(
    'Taycir Mnasri',
    'Support Team Finance',
    'Turned piles of receipts into order.',
    Color(0xFFF2B705),
  ),
  _Player(
    'Koussay Boussora',
    'Support Team Finance',
    'Never let a payment pass GO unrecorded.',
    Color(0xFFA8DDBF),
  ),
  _Player(
    'Rayen Ouerghi',
    'Support Team Finance',
    'Moved the money where it belonged, and wrote it down.',
    Color(0xFF78AAE1),
  ),
  _Player(
    'Selima Belrahel',
    'Support Team Finance',
    'Kept the books balanced, debit for credit.',
    Color(0xFFF2B705),
  ),
  _Player(
    'Sourour Rebai',
    'Support Team Finance',
    'Made sure every square of the board added up.',
    Color(0xFFA8DDBF),
  ),
];
const _thanks = [
  ('Emna Ben Fadhel', 'for her hard work alongside the Finance department.'),
  ('Marwen Jemai', 'for being part of the development team.'),
];

const _ink = Color(0xFF16130F);
const _ivory = Color(0xFFFFFDF8);

/// Credits (V41): the Lucky7 department (Finance, AIESEC in Bardo, term 2026/27) as a game board.
/// The VP Finance leads from GO; the route runs down to the Finance Manager, then the Support
/// Team. Easter egg: roll the dice seven times.
class CreditsScreen extends StatefulWidget {
  const CreditsScreen({super.key});

  @override
  State<CreditsScreen> createState() => _CreditsScreenState();
}

class _CreditsScreenState extends State<CreditsScreen> {
  final _random = Random();
  (int, int) _faces = (3, 4);
  int _rolls = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _roll() {
    if (_timer != null) return;
    var n = 0;
    final next = _rolls + 1;
    _timer = Timer.periodic(const Duration(milliseconds: 70), (t) {
      if (!mounted) return t.cancel();
      setState(() => _faces = (1 + _random.nextInt(6), 1 + _random.nextInt(6)));
      if (++n < 8) return;
      t.cancel();
      _timer = null;
      setState(() {
        _rolls = next;
        // The seventh roll always lands on 7.
        if (next % 7 == 0) _faces = (3, 4);
      });
      if (next % 7 == 0) _jackpot();
    });
  }

  Future<void> _jackpot() async {
    CoinBurst.show(context);
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        key: const Key('credits-jackpot'),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.lg),
          side: BorderSide(color: context.colors.tileBorder, width: 1.5),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                color: const Color(0xFFF2B705),
                padding: const EdgeInsets.all(Space.sm),
                child: OneLineLabel(
                  'CHANCE',
                  style: context.text.labelLarge?.copyWith(
                    color: _ink,
                    letterSpacing: 3,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(Space.lg),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Die(face: 3, size: 48, red: true),
                        SizedBox(width: Space.sm),
                        Die(face: 4, size: 48),
                      ],
                    ),
                    const SizedBox(height: Space.md),
                    Text(
                      'You rolled a Lucky 7!',
                      textAlign: TextAlign.center,
                      style: context.text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: Space.xs),
                    Text(
                      'Advance to GO and collect seven thank-yous, one from each player of the Finance department.',
                      textAlign: TextAlign.center,
                      style: context.text.bodyMedium?.copyWith(
                        color: context.colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: Space.lg),
                    AppButton(
                      label: 'Collect',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _eyebrow(String s) => Text(
    s,
    textAlign: TextAlign.center,
    style: context.text.labelSmall?.copyWith(
      color: context.colors.textSecondary,
      letterSpacing: 1.5,
      fontWeight: FontWeight.w700,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final left = 7 - _rolls % 7;
    return Scaffold(
      appBar: AppBar(title: const AppBarTitle('Credits')),
      body: SafeArea(
        child: ListView(
          key: const Key('credits'),
          padding: EdgeInsets.fromLTRB(
            context.gutter,
            Space.sm,
            context.gutter,
            Space.xl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            // GO corner.
            BoardTile(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const BoardEdge(),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: AlignmentDirectional.topStart,
                        end: AlignmentDirectional.bottomEnd,
                        colors: [c.heroStart, c.heroEnd],
                      ),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Halftone(
                            color: c.onHero.withValues(alpha: 0.12),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(Space.lg),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Lucky7Logo(size: 48),
                                  const SizedBox(width: Space.sm),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        OneLineLabel(
                                          'DEPARTMENT FINANCE · TERM 2026/27',
                                          textAlign: TextAlign.start,
                                          style: t.labelSmall?.copyWith(
                                            color: c.onHeroMuted,
                                            letterSpacing: 1.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        OneLineLabel(
                                          'Lucky7',
                                          textAlign: TextAlign.start,
                                          style: t.titleLarge?.copyWith(
                                            color: c.onHero,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: Space.lg),
                              Text(
                                'Seven players.\nOne board.\nEvery dinar counted.',
                                key: const Key('credits-title'),
                                style: t.headlineMedium?.copyWith(
                                  color: c.onHero,
                                  fontWeight: FontWeight.w900,
                                  height: 1.1,
                                ),
                              ),
                              const SizedBox(height: Space.md),
                              Text(
                                'Lucky7 was made by the Finance department of AIESEC in Bardo, term 2026/27: the department that gave this app its name. Seven people turned receipts, banks and exchange fees into one clear board, so the whole LC can see where its money is and where it goes.',
                                style: t.bodyMedium?.copyWith(color: c.onHero),
                              ),
                              const SizedBox(height: Space.lg),
                              // The dice (the Easter egg lives here).
                              Center(
                                child: Semantics(
                                  button: true,
                                  label: 'Roll the dice',
                                  child: GestureDetector(
                                    key: const Key('credits-dice'),
                                    behavior: HitTestBehavior.opaque,
                                    onTap: _roll,
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Die(
                                          face: _faces.$1,
                                          size: 60,
                                          red: true,
                                        ),
                                        const SizedBox(width: Space.md),
                                        Die(face: _faces.$2, size: 60),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: Space.sm),
                              Center(
                                child: Text(
                                  _rolls == 0
                                      ? 'Tap the dice to roll'
                                      : '${_faces.$1 + _faces.$2} · ${left == 7 ? 'roll again' : '$left to go'}',
                                  textAlign: TextAlign.center,
                                  style: t.labelLarge?.copyWith(
                                    color: c.onHero,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            _eyebrow('THE DEPARTMENT'),
            Text(
              'Who ran the board',
              textAlign: TextAlign.center,
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: Space.md),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.sm,
                  vertical: Space.xxs,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE31B23),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: c.tileBorder, width: 1.5),
                ),
                child: Text(
                  'START · GO',
                  style: t.labelSmall?.copyWith(
                    color: Colors.white,
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.sm),
            const _Deed(_vp, big: true, key: Key('credits-vp')),
            const _Route('Under the VP'),
            const _Deed(_fm, big: true),
            const _Route('Support Team Finance'),
            LayoutBuilder(
              builder: (context, box) {
                final cols = box.maxWidth > 560 ? 2 : 1;
                final w = (box.maxWidth - Space.md * (cols - 1)) / cols;
                return Wrap(
                  spacing: Space.md,
                  runSpacing: Space.md,
                  children: [
                    for (final p in _support)
                      SizedBox(width: w, child: _Deed(p)),
                  ],
                );
              },
            ),
            const SizedBox(height: Space.xl),
            _eyebrow('SPECIAL THANKS'),
            Text(
              'From the Community Chest',
              textAlign: TextAlign.center,
              style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: Space.md),
            BoardTile(
              key: const Key('credits-thanks'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    color: const Color(0xFF78AAE1),
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.md,
                      vertical: Space.sm,
                    ),
                    child: OneLineLabel(
                      'COMMUNITY CHEST',
                      style: t.labelLarge?.copyWith(
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  for (final (name, why) in _thanks)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        Space.md,
                        Space.md,
                        Space.md,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ADVANCE TO THE HALL OF THANKS',
                            style: t.labelSmall?.copyWith(
                              color: c.textSecondary,
                              letterSpacing: 1.2,
                            ),
                          ),
                          Text(
                            name,
                            style: t.titleLarge?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'Thank you $why',
                            style: t.bodyMedium?.copyWith(
                              color: c.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: Space.md),
                ],
              ),
            ),
            const SizedBox(height: Space.xl),
            Text(
              'Built with care by the Lucky7 department for AIESEC in Bardo. May every month close in surplus, and may every receipt find its square.',
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: c.textSecondary),
            ),
            const SizedBox(height: Space.xs),
            _eyebrow('LUCKY7 · DEPARTMENT FINANCE · TERM 2026/27'),
          ],
        ),
      ),
    );
  }
}

/// The dashed route between two levels of the board.
class _Route extends StatelessWidget {
  const _Route(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget dash() => SizedBox(
      height: 22,
      child: Center(
        child: SizedBox(
          width: 3,
          height: 22,
          child: CustomPaint(
            painter: _DashPainter(c.tileBorder.withValues(alpha: 0.5)),
          ),
        ),
      ),
    );
    return Column(
      children: [
        dash(),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: Space.sm,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(color: c.tileBorder, width: 1.5),
          ),
          child: OneLineLabel(
            label.toUpperCase(),
            style: context.text.labelSmall?.copyWith(
              color: c.textSecondary,
              letterSpacing: 1.4,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        dash(),
      ],
    );
  }
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = size.width;
    for (double y = 0; y < size.height; y += 8) {
      canvas.drawLine(
        Offset(size.width / 2, y),
        Offset(size.width / 2, min(y + 5, size.height)),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => old.color != color;
}

/// A drawn game token: a round piece with the player's initials.
class _Token extends StatelessWidget {
  const _Token(this.p, {required this.size});
  final _Player p;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: p.color,
        shape: BoxShape.circle,
        border: Border.all(color: _ink, width: 2),
        boxShadow: const [BoxShadow(color: _ink, offset: Offset(3, 4))],
      ),
      padding: EdgeInsets.all(size * 0.13),
      child: Container(
        decoration: BoxDecoration(
          color: _ivory,
          shape: BoxShape.circle,
          border: Border.all(color: _ink, width: 1.5),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Text(
              p.initials,
              style: const TextStyle(
                color: _ink,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Deed extends StatelessWidget {
  const _Deed(this.p, {this.big = false, super.key});
  final _Player p;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    return BoardTile(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: p.color,
              border: Border(
                bottom: BorderSide(color: c.tileBorder, width: 1.5),
              ),
            ),
            padding: EdgeInsets.symmetric(
              horizontal: Space.md,
              vertical: big ? Space.sm + 2 : Space.sm,
            ),
            child: Column(
              children: [
                OneLineLabel(
                  'TITLE DEED',
                  style: t.labelSmall?.copyWith(
                    color: _ink,
                    letterSpacing: 2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                OneLineLabel(
                  p.role.toUpperCase(),
                  style: (big ? t.titleSmall : t.labelLarge)?.copyWith(
                    color: _ink,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(big ? Space.lg : Space.md),
            child: Column(
              children: [
                _Token(p, size: big ? 68 : 52),
                const SizedBox(height: Space.sm),
                Text(
                  p.name,
                  textAlign: TextAlign.center,
                  style: (big ? t.headlineSmall : t.titleMedium)?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: Space.xxs),
                Text(
                  p.line,
                  textAlign: TextAlign.center,
                  style: (big ? t.bodyMedium : t.bodySmall)?.copyWith(
                    color: c.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
