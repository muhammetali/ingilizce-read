import 'dart:math';

import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/l10n/generated/app_localizations.dart';

/// The look of an ad in the library, and the room that it needs. The letters are those of the phone: an ad does not
/// pretend to be a story.
({CardLook look, double height}) cardLookOf(BuildContext context) {
  final colors = AppColors.of(context);
  final scaler = MediaQuery.textScalerOf(context);
  double sizeOf(TextStyle style) => scaler.scale(style.fontSize!);
  double lineOf(TextStyle style) => sizeOf(style) * style.height!;

  final screen = MediaQuery.sizeOf(context).width;
  final width = screen - 2 * (ReadingColumn.marginIn(screen) + Space.screen);
  final bodyLines = (_bodyLength * sizeOf(AppText.bodySmall) * _letterWidth / width).ceil();
  final action = max(Space.tapTarget, lineOf(AppText.label));
  return (
    look: CardLook({
      'label': AppLocalizations.of(context).ad_label,
      'paper': colors.paper.toARGB32(),
      'ink': colors.ink.toARGB32(),
      'pencil': colors.pencil.toARGB32(),
      'pen': colors.pen.toARGB32(),
      'labelSize': sizeOf(AppText.caption),
      'titleSize': sizeOf(AppText.body),
      'bodySize': sizeOf(AppText.bodySmall),
      'actionSize': sizeOf(AppText.label),
      'bodyLines': bodyLines,
      'icon': _icon,
      'action': action,
      'gap': Space.s1,
      'iconGap': Space.s3,
    }),
    height:
        lineOf(AppText.caption) +
        Space.s1 +
        max(_icon, lineOf(AppText.body)) +
        Space.s1 +
        bodyLines * lineOf(AppText.bodySmall) +
        action,
  );
}

/// The network does not allow a shorter text to be cut off.
const _bodyLength = 90;

/// How wide a letter is on average, as a part of its size.
const _letterWidth = 0.5;

const _icon = Space.s8;
