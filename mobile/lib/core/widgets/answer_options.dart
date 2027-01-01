import 'dart:async';

import 'package:design_system/design_system.dart';
import 'package:flutter/services.dart';
import 'package:litline/l10n/generated/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// The options of a question and, once one is chosen, which of them is right. That can be felt as well.
class AnswerOptions extends StatelessWidget {
  const AnswerOptions({
    super.key,
    required this.options,
    required this.answer,
    required this.chosen,
    required this.onChosen,
    this.english = false,
  });

  final List<String> options;

  /// Which of them is right.
  final int answer;

  /// Null while the question is open.
  final int? chosen;
  final ValueChanged<int> onChosen;
  final bool english;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final change = Motion.of(context, Motion.quick);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (option, text) in options.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.x3),
            // The look of an option changes with the answer: the new one fades in over the old one.
            child: change == Duration.zero
                ? _option(texts, option, text)
                : AnimatedSwitcher(
                    duration: change,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    child: KeyedSubtree(key: ValueKey(_stateOf(option)), child: _option(texts, option, text)),
                  ),
          ),
      ],
    );
  }

  ChoiceState _stateOf(int option) => switch (chosen) {
    null => ChoiceState.open,
    _ when option == answer => ChoiceState.correct,
    _ when option == chosen => ChoiceState.wrong,
    _ => ChoiceState.other,
  };

  Widget _option(AppLocalizations texts, int option, String text) => ChoiceOption(
    text: text,
    english: english,
    onPressed: chosen == null ? () => _choose(option) : null,
    state: _stateOf(option),
    stateLabel: switch (chosen) {
      null => null,
      _ when option == answer => texts.answer_right,
      _ when option == chosen => texts.answer_wrong,
      _ => null,
    },
  );

  void _choose(int option) {
    unawaited(option == answer ? HapticFeedback.successNotification() : HapticFeedback.errorNotification());
    onChosen(option);
  }
}
