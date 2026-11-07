import 'package:decimal/decimal.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/tokens/hero.dart';

import '../../../core/api/app_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/contrast.dart';
import '../../../core/theme/theme_context.dart';
import '../../../core/theme/tokens/dimens.dart';
import '../../../core/widgets/surfaces.dart';
import '../../../core/widgets/app_icons.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/one_line_label.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/app_list_tile.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/money_input.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/states.dart';
import '../../../core/widgets/status_chip.dart';

/// Debug-only catalogue of every token and component (More → long-press the version).
/// Labels here are developer names of tokens, so they are intentionally not localized.
class DesignSystemScreen extends StatefulWidget {
  const DesignSystemScreen({super.key});

  @override
  State<DesignSystemScreen> createState() => _DesignSystemScreenState();
}

class _DesignSystemScreenState extends State<DesignSystemScreen> {
  bool _dark = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(
          () => _dark =
              MediaQuery.platformBrightnessOf(context) == Brightness.dark,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: _dark ? AppTheme.dark() : AppTheme.light(),
      child: Builder(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Design system'),
            actions: [
              Semantics(
                label: 'Dark mode',
                child: Switch(
                  value: _dark,
                  onChanged: (v) => setState(() => _dark = v),
                ),
              ),
              const SizedBox(width: Space.xs),
            ],
          ),
          body: const SafeArea(child: _Catalogue()),
        ),
      ),
    );
  }
}

class _Catalogue extends StatefulWidget {
  const _Catalogue();
  @override
  State<_Catalogue> createState() => _CatalogueState();
}

class _CatalogueState extends State<_Catalogue> {
  final _money = TextEditingController(text: '798.18');
  final _text = TextEditingController();

  @override
  void dispose() {
    _money.dispose();
    _text.dispose();
    super.dispose();
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(bottom: Space.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: context.text.titleLarge),
        const SizedBox(height: Space.sm),
        ...children,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final t = context.text;
    final colors = <(String, Color)>[
      ('brand', c.brand),
      ('primary', c.primary),
      ('onPrimary', c.onPrimary),
      ('primaryContainer', c.primaryContainer),
      ('accent', c.accent),
      ('success', c.success),
      ('warning', c.warning),
      ('error', c.error),
      ('info', c.info),
      ('income', c.income),
      ('expense', c.expense),
      ('background', c.background),
      ('card', c.card),
      ('surface', c.surface),
      ('surfaceLow', c.surfaceLow),
      ('surfaceContainer', c.surfaceContainer),
      ('surfaceHigh', c.surfaceHigh),
      ('outline', c.outline),
      ('outlineVariant', c.outlineVariant),
      ('textPrimary', c.textPrimary),
      ('textSecondary', c.textSecondary),
      ('textDisabled', c.textDisabled),
    ];
    final styles = <(String, TextStyle?)>[
      ('displayLarge', t.displayLarge),
      ('displayMedium', t.displayMedium),
      ('displaySmall', t.displaySmall),
      ('headlineLarge', t.headlineLarge),
      ('headlineMedium', t.headlineMedium),
      ('headlineSmall', t.headlineSmall),
      ('titleLarge', t.titleLarge),
      ('titleMedium', t.titleMedium),
      ('titleSmall', t.titleSmall),
      ('bodyLarge', t.bodyLarge),
      ('bodyMedium', t.bodyMedium),
      ('bodySmall', t.bodySmall),
      ('labelLarge', t.labelLarge),
      ('labelMedium', t.labelMedium),
      ('labelSmall', t.labelSmall),
    ];

    return ListView(
      padding: const EdgeInsets.all(Space.md),
      children: [
        _section('Colors', [
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              for (final (name, color) in colors)
                Container(
                  width: 104,
                  padding: const EdgeInsets.all(Space.xs),
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(Radii.sm),
                    border: Border.all(color: c.outlineVariant),
                  ),
                  // Token names are single long words: one line, shrink, then "…".
                  child: OneLineLabel(
                    name,
                    minScale: 0.7,
                    textAlign: TextAlign.start,
                    style: t.labelSmall?.copyWith(
                      color:
                          contrastRatio(Colors.white, color) >
                              contrastRatio(Colors.black, color)
                          ? Colors.white
                          : Colors.black,
                    ),
                  ),
                ),
            ],
          ),
        ]),
        _section('Contrast (WCAG AA)', [
          for (final (name, fg, bg, min) in c.usedPairs.take(14))
            Text(
              '${contrastRatio(fg, bg) >= min ? '✓' : '✗'} $name  ${contrastRatio(fg, bg).toStringAsFixed(2)}:1 (≥ $min)',
              style: t.bodySmall,
            ),
        ]),
        _section('Typography (Lato)', [
          for (final (name, style) in styles)
            Text(name, style: style, overflow: TextOverflow.ellipsis),
        ]),
        _section('Hero styles (pick one)', [
          Text(
            'Switch in lib/core/theme/tokens/hero.dart: appHeroStyle.',
            style: t.bodySmall,
          ),
          const SizedBox(height: Space.sm),
          for (final style in HeroStyle.values) ...[
            _HeroSample(style),
            const SizedBox(height: Space.md),
          ],
        ]),
        _section('Money & surfaces', [
          for (final (name, style) in [
            ('amount.hero', context.amounts.hero),
            ('amount.large', context.amounts.large),
            ('amount.row', context.amounts.row),
          ])
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Row(
                children: [
                  SizedBox(
                    width: 104,
                    child: OneLineLabel(
                      name,
                      minScale: 0.6,
                      textAlign: TextAlign.start,
                      style: t.labelMedium,
                    ),
                  ),
                  MoneyText(Decimal.parse('12480.250'), style: style),
                ],
              ),
            ),
          const SizedBox(height: Space.sm),
          HeroCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'HeroCard',
                  style: context.overline.copyWith(color: context.hero.muted),
                ),
                const SizedBox(height: Space.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MoneyText(
                    Decimal.parse('12480.250'),
                    style: context.amounts.hero.copyWith(
                      color: context.hero.fg,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Space.sm),
          const SectionHeader('SectionHeader'),
          Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              const IconBadge(AppIcons.bank),
              IconBadge(AppIcons.income, color: c.income),
              IconBadge(AppIcons.expense, color: c.expense),
              IconBadge(AppIcons.refund, color: c.warning),
              TonalChip(
                label: 'Tonal',
                icon: AppIcons.allClear,
                color: c.success,
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          const SkeletonCard(),
        ]),
        _section('Spacing', [
          for (final (name, v) in [
            ('xxs', Space.xxs),
            ('xs', Space.xs),
            ('sm', Space.sm),
            ('md', Space.md),
            ('lg', Space.lg),
            ('xl', Space.xl),
            ('xxl', Space.xxl),
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xxs),
              child: Row(
                children: [
                  SizedBox(width: 48, child: Text(name, style: t.labelMedium)),
                  Container(width: v, height: Space.sm, color: c.brand),
                ],
              ),
            ),
        ]),
        _section('Radius & elevation', [
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final (name, r, e) in [
                ('sm', Radii.sm, Elevations.flat),
                ('md', Radii.md, Elevations.raised),
                ('lg', Radii.lg, Elevations.overlay),
                ('xl', Radii.xl, Elevations.modal),
              ])
                Material(
                  elevation: e,
                  color: c.surface,
                  borderRadius: BorderRadius.circular(r),
                  child: SizedBox(
                    width: 72,
                    height: 56,
                    child: Center(child: Text(name, style: t.labelMedium)),
                  ),
                ),
            ],
          ),
        ]),
        _section('Buttons', [
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              AppButton(
                label: 'Primary',
                onPressed: () =>
                    Future<void>.delayed(const Duration(seconds: 2)),
              ),
              AppButton.secondary(label: 'Secondary', onPressed: () {}),
              AppButton.text(label: 'Text', onPressed: () {}),
              AppButton.destructive(
                label: 'Delete',
                icon: Icons.delete_outline,
                onPressed: () {},
              ),
              const AppButton(label: 'Disabled', onPressed: null),
              AppButton(label: 'Loading', loading: true, onPressed: () {}),
            ],
          ),
        ]),
        _section('Fields', [
          AppTextField(
            label: 'Text field',
            controller: _text,
            helperText: 'Helper text',
            validator: (v) => (v ?? '').isEmpty ? 'Required' : null,
          ),
          const SizedBox(height: Space.md),
          MoneyInput(controller: _money, textInputAction: TextInputAction.done),
        ]),
        _section('Money', [
          MoneyText(Decimal.parse('798.18'), signed: true),
          MoneyText(Decimal.parse('-1250.5'), signed: true),
          MoneyText(Decimal.parse('10152.25'), style: t.headlineMedium),
          MoneyText(Decimal.zero, signed: true),
        ]),
        _section('Status chips', [
          const Wrap(
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: [
              StatusChip(RecordStatus.draft),
              StatusChip(RecordStatus.pending),
              StatusChip(RecordStatus.done),
              StatusChip(RecordStatus.voided),
            ],
          ),
        ]),
        _section('Card & list tile', [
          AppCard(
            padding: EdgeInsets.zero,
            child: AppListTile(
              title: 'iGV partner fee',
              subtitle: 'Dar Zitouna Guesthouse · 2026-10-09',
              leading: const Icon(Icons.south_west),
              trailing: MoneyText(Decimal.parse('900'), signed: true),
              onTap: () {},
            ),
          ),
        ]),
        _section('Feedback', [
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              AppButton.secondary(
                label: 'Success snackbar',
                onPressed: () => AppSnackbar.success(context, 'Saved'),
              ),
              AppButton.secondary(
                label: 'Error snackbar',
                onPressed: () => AppSnackbar.error(
                  context,
                  const AppException(AppErrorKind.network),
                ),
              ),
              AppButton.secondary(
                label: 'Confirm sheet',
                onPressed: () => showConfirmSheet(
                  context,
                  title: 'Reverse transaction?',
                  message: 'A reversal entry will be created.',
                  confirmLabel: 'Reverse',
                  destructive: true,
                ),
              ),
            ],
          ),
        ]),
        _section('States', [
          SizedBox(
            height: 220,
            child: AppCard(
              child: EmptyState(actionLabel: 'Add', onAction: () {}),
            ),
          ),
          const SizedBox(height: Space.sm),
          SizedBox(
            height: 260,
            child: AppCard(
              child: ErrorState(
                error: const AppException(AppErrorKind.server),
                onRetry: () {},
              ),
            ),
          ),
          const SizedBox(height: Space.sm),
          const SizedBox(
            height: 200,
            child: AppCard(
              padding: EdgeInsets.zero,
              child: SkeletonList(count: 3),
            ),
          ),
        ]),
      ],
    );
  }
}

/// A Home-like treasury hero in one [HeroStyle], with sample numbers.
class _HeroSample extends StatelessWidget {
  const _HeroSample(this.style);
  final HeroStyle style;

  static const _labels = {
    HeroStyle.gradient: 'Current: gradient',
    HeroStyle.neutral: 'a) Neutral',
    HeroStyle.deep: 'b) Deep dark',
    HeroStyle.tint: 'c) Soft tint',
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      key: Key('hero-sample-${style.name}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_labels[style]!, style: context.text.titleSmall),
        const SizedBox(height: Space.xs),
        HeroCard(
          style: style,
          onTap: () {},
          // Builder: read the palette from inside the card.
          child: Builder(
            builder: (context) {
              final h = context.hero;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'TREASURY TOTAL',
                    style: context.overline.copyWith(color: h.muted),
                  ),
                  const SizedBox(height: Space.xs),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: MoneyText(
                      Decimal.parse('5150.500'),
                      style: context.amounts.hero.copyWith(color: h.fg),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                  Wrap(
                    spacing: Space.xs,
                    runSpacing: Space.xs,
                    children: [
                      for (final (name, icon, v) in [
                        ('Bank 1', AppIcons.bank, '3200.000'),
                        ('Bank 2', AppIcons.bank, '1650.500'),
                        ('Petty cash', AppIcons.pettyCash, '300.000'),
                      ])
                        HeroChip(
                          label: name,
                          icon: icon,
                          trailing: MoneyText(
                            Decimal.parse(v),
                            style: context.amounts.small.copyWith(color: h.fg),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
