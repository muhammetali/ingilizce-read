import 'package:design_system/design_system.dart';
import 'package:flutter/widgets.dart';

/// Lets what has just come onto a page be seen coming: it fades in, quickly, once. Where the phone asks for less
/// movement it is there at once.
class Appearing extends StatefulWidget {
  const Appearing({super.key, required this.child});

  final Widget child;

  @override
  State<Appearing> createState() => _AppearingState();
}

class _AppearingState extends State<Appearing> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late final _strength = CurvedAnimation(parent: _controller, curve: Motion.curve);
  bool _hasBegun = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasBegun) return;
    _hasBegun = true;
    _controller
      ..duration = Motion.of(context, Motion.quick)
      ..forward();
  }

  @override
  void dispose() {
    _strength.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(opacity: _strength, child: widget.child);
}
