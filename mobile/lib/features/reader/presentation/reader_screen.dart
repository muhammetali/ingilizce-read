import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class ReaderScreen extends ConsumerWidget {
  const ReaderScreen({super.key, required this.storyId, this.fromStart = false});

  final String storyId;
  final bool fromStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) => const Scaffold();
}
