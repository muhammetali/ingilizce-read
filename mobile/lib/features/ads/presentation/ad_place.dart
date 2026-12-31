import 'package:design_system/design_system.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:litline/features/ads/application/ad_network.dart';
import 'package:litline/features/ads/application/ad_stock.dart';
import 'package:litline/features/ads/presentation/card_look.dart';
import 'package:material_ui/material_ui.dart';

/// A place in the library that an ad may take. Until then it takes no room, and it takes none any more once the reader
/// has come that far: nothing they see is pushed away.
class AdPlace extends ConsumerStatefulWidget {
  const AdPlace(this.place, {super.key, required this.isLastOfUnit});

  final int place;

  /// Below the last story of a unit there is no line that could close the ad.
  final bool isLastOfUnit;

  @override
  ConsumerState<AdPlace> createState() => _AdPlaceState();
}

class _AdPlaceState extends ConsumerState<AdPlace> {
  AdCard? _card;
  CardLook? _look;
  double _height = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final (:look, :height) = cardLookOf(context);
    if (look == _look) return;
    _look = look;
    final stock = ref.read(adStockProvider);
    if (stock.cardAt(widget.place, look) case final card?) {
      _show(card, height);
    } else {
      stock.fetchCard(widget.place, look).then((card) {
        if (card == null || !mounted || look != _look) return;
        if (_card != null || _isAhead) setState(() => _show(card, height));
      });
    }
  }

  void _show(AdCard card, double height) {
    _card = card;
    _height = height;
  }

  /// Whether the reader has yet to come to this place.
  bool get _isAhead {
    final box = context.findRenderObject()!;
    final ScrollPosition(:pixels, :viewportDimension) = Scrollable.of(context).position;
    return RenderAbstractViewport.of(box).getOffsetToReveal(box, 0).offset >= pixels + viewportDimension;
  }

  @override
  Widget build(BuildContext context) {
    final card = _card;
    if (card == null) return const SizedBox.shrink();
    final line = Divider(indent: context.gutter, endIndent: context.gutter);
    return Column(
      children: [
        line,
        Padding(
          padding: EdgeInsets.fromLTRB(context.gutter, Space.x3, context.gutter, 0),
          child: SizedBox(height: _height, child: card.build()),
        ),
        if (widget.isLastOfUnit) line,
      ],
    );
  }
}
