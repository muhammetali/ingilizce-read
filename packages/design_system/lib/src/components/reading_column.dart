import 'package:design_system/src/layout.dart';
import 'package:flutter/widgets.dart';

/// Keeps the lines short in a wide window: [child] is in the column of the page. On a phone that is the whole width.
///
/// For what is as wide as its page; [PageLayout] says where the column is.
class ReadingColumn extends StatelessWidget {
  const ReadingColumn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(padding: PageLayout.of(context).margins, child: child);
}
