import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../theme/theme_context.dart';
import '../theme/tokens/dimens.dart';
import 'initials_avatar.dart';

/// One end of a [FlowDiagram]: a person (initials) or a place ([icon]).
class FlowEnd {
  const FlowEnd({required this.label, this.icon, this.isPerson = true});
  final String label;
  final IconData? icon;
  final bool isPerson;
}

/// A visual "from → to": two avatars joined by an arrow, with an optional [note] below.
/// Screen readers hear [semanticLabel] (a full sentence) instead of the parts.
class FlowDiagram extends StatelessWidget {
  const FlowDiagram({
    super.key,
    required this.from,
    required this.to,
    required this.semanticLabel,
    this.note,
    this.noteIcon,
  });

  final FlowEnd from;
  final FlowEnd to;
  final String semanticLabel;
  final String? note;
  final IconData? noteIcon;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget avatar(FlowEnd e) => InitialsAvatar(
      name: e.isPerson ? e.label : null,
      icon: e.icon,
      size: Sizes.iconLg,
    );
    Widget name(FlowEnd e, {required TextAlign align}) => Text(
      e.label,
      textAlign: align,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: context.text.titleSmall,
    );
    // Side by side: avatar above name, arrow between.
    Widget column(FlowEnd e, Key key) => Expanded(
      child: Column(
        key: key,
        children: [
          avatar(e),
          const SizedBox(height: Space.xs),
          name(e, align: TextAlign.center),
        ],
      ),
    );
    // Stacked (narrow or big text): avatar beside name, arrow pointing down.
    Widget line(FlowEnd e, Key key) => Row(
      key: key,
      children: [
        avatar(e),
        const SizedBox(width: Space.sm),
        Expanded(child: name(e, align: TextAlign.start)),
      ],
    );
    final arrow = Icon(
      Directionality.of(context) == TextDirection.rtl
          ? Icons.arrow_back
          : Icons.arrow_forward,
      color: c.textSecondary,
    );
    return Semantics(
      label: semanticLabel,
      excludeSemantics: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, box) => shouldStack(context, box.maxWidth)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      line(from, const Key('flow-from')),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Space.xxs,
                          horizontal: Space.sm,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Icon(
                            Icons.arrow_downward,
                            color: c.textSecondary,
                          ),
                        ),
                      ),
                      line(to, const Key('flow-to')),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      column(from, const Key('flow-from')),
                      Padding(
                        padding: const EdgeInsets.only(top: Space.sm),
                        child: arrow,
                      ),
                      column(to, const Key('flow-to')),
                    ],
                  ),
          ),
          if (note != null) ...[
            const SizedBox(height: Space.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.sm,
                vertical: Space.xs,
              ),
              decoration: BoxDecoration(
                color: c.surfaceContainer,
                borderRadius: BorderRadius.circular(Radii.sm),
              ),
              child: Row(
                children: [
                  Icon(
                    noteIcon ?? Icons.info_outline,
                    size: Sizes.iconSm,
                    color: c.textSecondary,
                  ),
                  const SizedBox(width: Space.xs),
                  Expanded(
                    child: Text(
                      note!,
                      key: const Key('flow-note'),
                      style: context.text.bodyMedium?.copyWith(
                        color: c.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
