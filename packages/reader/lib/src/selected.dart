import 'package:flutter/widgets.dart';

/// Rebuilds only when the value picked from [listenable] changes.
///
/// A long story has about a hundred sentences; rebuilding them all for every
/// notification costs several frames on a modest phone.
class Selected<T> extends StatefulWidget {
  const Selected({super.key, required this.listenable, required this.select, required this.builder});

  final Listenable listenable;
  final T Function() select;
  final Widget Function(BuildContext context, T value) builder;

  @override
  State<Selected<T>> createState() => _SelectedState<T>();
}

class _SelectedState<T> extends State<Selected<T>> {
  late T _value = widget.select();

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_onChange);
  }

  @override
  void didUpdateWidget(Selected<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_onChange);
      widget.listenable.addListener(_onChange);
    }
    _value = widget.select();
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final value = widget.select();
    if (value != _value) setState(() => _value = value);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _value);
}
