import 'dart:async';

import 'package:api_client/api_client.dart';
import 'package:design_system/design_system.dart';
import 'package:design_system/testing.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:litline/app/paths.dart';
import 'package:litline/app/router.dart';
import 'package:litline/core/config/remote_config.dart';
import 'package:litline/core/content/stored_stories.dart';
import 'package:litline/core/content/story_opener.dart';
import 'package:litline/core/database/database.dart' hide StoryRow;
import 'package:litline/core/database/tables.dart' show EventType, StoryState;
import 'package:litline/core/progress/event_log.dart';
import 'package:litline/core/progress/progress_event.dart';
import 'package:litline/core/settings/preferences.dart';
import 'package:litline/core/widgets/word_list.dart';
import 'package:litline/features/library/presentation/library_screen.dart';
import 'package:litline/features/quiz/presentation/quiz_screen.dart';
import 'package:litline/features/reader/application/reading.dart';
import 'package:litline/features/reader/presentation/reader_screen.dart';
import 'package:litline/features/reader/presentation/reader_strings.dart';
import 'package:litline/l10n/generated/app_localizations_tr.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

import 'support/app.dart';
import 'support/device.dart';
import 'support/fake_content.dart';
import 'support/phone.dart';
import 'support/screens.dart';

const hint = 'Dinlemek için oynat; anlamı için kelimeye dokun, cümleye basılı tut.';
const tapToReadOn = 'Sonraki cümle için boş bir yere dokun.';
const endNotKept = 'Hikâyeyi bitirdiğin kaydedilemedi.';

void main() {
  late FakeContent content;
  late FakeDevice device;
  late MemoryFiles files;
  late Disk disk;
  setUp(() {
    content = FakeContent();
    device = FakeDevice();
    files = MemoryFiles();
    disk = Disk();
  });

  /// Opens the app and in it the first story, which has two sentences and lies on the phone unless [fetched] is false.
  Future<ProviderContainer> openStory(
    WidgetTester tester, {
    List<ProgressEvent> before = const [],
    bool fromStart = false,
    bool fetched = true,
  }) async {
    content.publish(content.stories(2));
    final container = await openApp(tester, content, device: device, files: files, disk: disk);
    for (final event in before) {
      await container.read(eventLogProvider).append(event);
    }
    if (fetched) {
      final brought = container.read(storyOpenerProvider).bring('story-1');
      await tester.pumpAndSettle();
      await brought;
    }
    unawaited(container.read(routerProvider).push(Paths.toReader('story-1', fromStart: fromStart)));
    await tester.pumpAndSettle();
    return container;
  }

  Future<void> leave(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Kapat'));
    await tester.pumpAndSettle();
  }

  /// Everything of [type] that was written down.
  Future<List<Json>> written(ProviderContainer container, EventType type) async {
    final database = container.read(databaseProvider);
    return [
      for (final event in await database.select(database.events).get())
        if (event.type == type) event.payload,
    ];
  }

  group('a story', () {
    testWidgets('is there to be read, and its sound waits for the reader', (tester) async {
      final container = await openStory(tester);
      expect(find.text('The Wrong Bus'), findsOneWidget);
      expect(find.text('Deniz otobüse biner.'), findsOneWidget);
      expect(device.engine.playing, isFalse);
      expect(device.engine.loaded!.path, startsWith('audio-en-us-1'));
      expect(device.words.loaded!.path, allOf(startsWith('words-en-us-1'), endsWith('.m4a')));
      expect(await written(container, EventType.storyOpened), hasLength(1));
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.engine.playing, isTrue);
      await leave(tester);
    });

    testWidgets('opens at the sentence where it was left', (tester) async {
      await openStory(tester, before: const [SentenceFinished('story-1', sentence: 0, mode: ReadingMode.listen)]);
      expect(readerOf(tester).currentSentence, 1);
      expect(readerOf(tester).finishedSentences, 1);
    });

    testWidgets('begins anew when the reader wants it to', (tester) async {
      await openStory(
        tester,
        before: const [SentenceFinished('story-1', sentence: 0, mode: ReadingMode.listen)],
        fromStart: true,
      );
      expect((readerOf(tester).currentSentence, readerOf(tester).finishedSentences), (0, 0));
    });

    testWidgets('keeps the place after every sentence', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await hear(tester, device, 2100);
      await leave(tester);
      expect(await written(container, EventType.sentenceFinished), [
        {'sentence': 0, 'mode': 'listen'},
      ]);
      await tester.tap(find.text('Devam et'));
      await tester.tap(find.byType(StoryRow).first);
      await tester.pumpAndSettle();
      expect(readerOf(tester).currentSentence, 1);
    });

    testWidgets('is finished once with its last sentence, however often that is heard', (tester) async {
      final container = await openStory(tester);
      await hearAll(tester, device);
      final controller = readerOf(tester);
      expect(controller.phase, ReaderPhase.finished);
      // Before the end of the story is on the screen.
      unawaited(controller.playFromSentence(1));
      await tester.pump();
      await hear(tester, device, 5200);
      expect(controller.phase, ReaderPhase.finished);
      await tester.pumpAndSettle();
      expect(await written(container, EventType.sentenceFinished), hasLength(3));
      expect(await written(container, EventType.storyCompleted), [
        {'mode': 'listen', 'seconds': 1},
      ]);
      final database = container.read(databaseProvider);
      final progress = await database.select(database.storyProgress).getSingle();
      expect((progress.state, progress.completedCount), (StoryState.completed, 1));
      expect(find.text('Bitti.'), findsOneWidget);
    });

    testWidgets('can be read to its end on a full phone, which says that the end is not kept until there is room', (
      tester,
    ) async {
      final container = await openStory(tester);
      disk.full = true;
      await tester.tapAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      expect(find.byType(WordBubble), findsOneWidget);
      await tester.tap(find.text('Çeviri açık'));
      await tester.pumpAndSettle();
      expect(find.text('Kaydedilemedi. Yeniden dene.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(find.text('Bitti.'), findsOneWidget);
      expect(find.text(endNotKept), findsOneWidget);
      expect(await written(container, EventType.storyCompleted), isEmpty);
      // There is still no room.
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text(endNotKept), findsOneWidget);
      expect(await written(container, EventType.storyCompleted), isEmpty);
      disk.full = false;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.text(endNotKept), findsNothing);
      expect(find.text('Yeniden dene'), findsNothing);
      // The time that was read is kept with the end, and not a second of it twice.
      final [time] = await written(container, EventType.activeTime);
      expect(time['seconds'], greaterThan(0));
      expect(await written(container, EventType.storyCompleted), [
        {'mode': 'listen', 'seconds': time['seconds']},
      ]);
      final database = container.read(databaseProvider);
      expect((await database.select(database.storyProgress).getSingle()).state, StoryState.completed);
    });

    testWidgets('that was kept at its end says nothing about keeping', (tester) async {
      await openStory(tester);
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(find.text('Bitti.'), findsOneWidget);
      expect(find.text(endNotKept), findsNothing);
      expect(find.text('Yeniden dene'), findsNothing);
    });

    group('at its end', () {
      /// The voices with which the next story can be read without a network. The library behind the reader does not know
      /// yet: it rests while it cannot be seen.
      Future<List<String>> voicesOfNext(ProviderContainer container) async =>
          (await container.read(storedStoriesProvider).of('story-2')).voices;

      testWidgets('brings the next one on a free connection, with the voice of the reader', (tester) async {
        device.isOnWifi = true;
        final container = await openStory(tester);
        await container.read(preferencesStoreProvider).choose(Choice.voice, 'en-us-2');
        await tester.pumpAndSettle();
        expect(await voicesOfNext(container), isEmpty);
        await hearAll(tester, device);
        await tester.pumpAndSettle();
        expect(find.text('Bitti.'), findsOneWidget);
        await pumpAFewTimes(tester);
        expect(await voicesOfNext(container), ['en-us-2']);
      });

      testWidgets('asks for nothing on mobile data', (tester) async {
        final container = await openStory(tester);
        content.asked.clear();
        await hearAll(tester, device);
        await tester.pumpAndSettle();
        expect(content.asked, isEmpty);
        expect(await voicesOfNext(container), isEmpty);
      });

      testWidgets('does not mind when the next one cannot be brought', (tester) async {
        device.isOnWifi = true;
        final container = await openStory(tester);
        content.broken = DioExceptionType.connectionError;
        await hearAll(tester, device);
        await tester.pumpAndSettle();
        expect(find.text('Bitti.'), findsOneWidget);
        expect(await written(container, EventType.storyCompleted), hasLength(1));
        expect(await voicesOfNext(container), isEmpty);
      });
    });

    testWidgets('tells only a newcomer how it works', (tester) async {
      final container = await openStory(tester);
      expect(find.text(hint), findsOneWidget);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(find.text(hint), findsNothing);
      await leave(tester);
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderView), findsOneWidget);
      expect(find.text(hint), findsNothing);
    });
  });

  group('while a story is open', () {
    testWidgets('the screen is kept lit while the story is read aloud, and no longer', (tester) async {
      await openStory(tester);
      expect(device.stayOn, isEmpty, reason: 'the sound waits for the reader, and the light with it');
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.stayOn, [true]);
      // The pause between two sentences belongs to the reading.
      await hear(tester, device, 2100);
      expect(readerOf(tester).phase, ReaderPhase.waitingBetweenSentences);
      expect(device.stayOn, [true]);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip('Duraklat'));
      await tester.pump();
      expect(device.stayOn, [true, false]);
      // However long the story is left lying there: the phone decides by its own rule.
      await tester.pump(const Duration(minutes: 10));
      expect(device.stayOn, [true, false]);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.stayOn, [true, false, true]);
      await leave(tester);
      expect(device.stayOn, [true, false, true, false]);
    });

    testWidgets('a reader who is asked to tap keeps the light for a while after each sentence', (tester) async {
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.pause, PauseMode.tap);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await hear(tester, device, 2100);
      expect(readerOf(tester).phase, ReaderPhase.waitingForTap);
      expect(device.stayOn, [true]);
      await tester.pump(ReadingNotifier.tapPatience - const Duration(seconds: 1));
      expect(device.stayOn, [true], reason: 'the reader looks at the sentence and at what it means');
      await tester.pump(const Duration(seconds: 2));
      expect(device.stayOn, [true, false], reason: 'nobody taps: the phone decides by its own rule');
      expect(readerOf(tester).phase, ReaderPhase.waitingForTap);
      // The tap that reads on lights it again.
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.stayOn, [true, false, true]);
      await leave(tester);
      expect(device.stayOn, [true, false, true, false]);
    });

    testWidgets('a story that waits for a tap says on the page how it is read on', (tester) async {
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.pause, PauseMode.tap);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(find.text(tapToReadOn), findsNothing);
      await hear(tester, device, 2100);
      expect(readerOf(tester).phase, ReaderPhase.waitingForTap);
      await tester.pump(Motion.standard);
      expect(find.text(tapToReadOn), findsOneWidget);
      // A tap on a blank place, as it says.
      await tester.tapAt(tester.getCenter(find.text(tapToReadOn)));
      await tester.pump();
      expect(readerOf(tester).phase, ReaderPhase.playing);
      await tester.pump(Motion.standard + const Duration(milliseconds: 1));
      await tester.pump();
      expect(find.text(tapToReadOn), findsNothing);
      await leave(tester);
    });

    testWidgets('a reader who taps in time has a screen that never goes dark in between', (tester) async {
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.pause, PauseMode.tap);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await hear(tester, device, 2100);
      await tester.pump(const Duration(seconds: 20));
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(readerOf(tester).phase, ReaderPhase.playing);
      // The patience of the sentence before does not end the light of this one.
      await tester.pump(ReadingNotifier.tapPatience);
      expect(device.stayOn, [true]);
      await leave(tester);
    });

    testWidgets('another story in its place waits with a screen that may go dark', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.stayOn, [true]);
      unawaited(container.read(routerProvider).pushReplacement(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect(readerOf(tester).story, isNotNull);
      expect(device.engines, hasLength(2));
      expect(device.stayOn, [true, false]);
      await leave(tester);
      expect(device.stayOn, [true, false]);
    });

    testWidgets('its time counts for the day', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump(const Duration(seconds: 50));
      await leave(tester);
      final [time] = await written(container, EventType.activeTime);
      expect(time['screen'], 'reader');
      expect(time['seconds'], inInclusiveRange(50, 53));
    });

    testWidgets('leaving it stops the sound and lets the players go', (tester) async {
      await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await leave(tester);
      expect(find.byType(LibraryScreen), findsOneWidget);
      expect((device.engine.disposed, device.words.disposed), (true, true));
    });

    testWidgets('another app that wants to be heard stops the sound for good', (tester) async {
      await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      device.engine.interrupt();
      await tester.pump(const Duration(seconds: 5));
      expect(device.engine.playing, isFalse);
      expect(find.byTooltip('Oynat'), findsOneWidget);
    });
  });

  group('a touch', () {
    testWidgets('on a word stops the sound, shows what it means and puts it into the review', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await tester.tapAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      expect(device.engine.playing, isFalse);
      expect(find.text('biner'), findsOneWidget);
      expect(find.text('gets on: (taşıta) binmek'), findsOneWidget);
      expect(find.text('get, fiil'), findsOneWidget);
      expect(await written(container, EventType.wordTapped), [
        {
          'sentence': 0,
          'token': 1,
          'lexeme': 'get|VERB',
          'context': {
            'sentence_text': 'Deniz gets on the bus.',
            'token_start': 6,
            'token_end': 10,
            'context_gloss': 'biner',
            'lexeme_gloss': 'almak; ulaşmak',
          },
        },
      ]);
      final database = container.read(databaseProvider);
      expect((await database.select(database.lexemeState).getSingle()).lexeme, 'get|VERB');
      await tester.tap(find.byTooltip('Kelimeyi dinle'));
      await tester.pump();
      expect(device.words.sounding, isNotNull);
    });

    testWidgets('on a name shows it, but nobody has to learn it', (tester) async {
      final container = await openStory(tester);
      await tester.tapAt(wordAt(tester, 0, 0));
      await tester.pumpAndSettle();
      expect(find.text('Deniz, özel ad'), findsOneWidget);
      expect(await written(container, EventType.wordTapped), [
        {'sentence': 0, 'token': 0, 'lexeme': null},
      ]);
      final database = container.read(databaseProvider);
      expect(await database.select(database.lexemeState).get(), isEmpty);
    });

    testWidgets('that lasts opens the sentence, whose words can be touched as well', (tester) async {
      final container = await openStory(tester);
      await tester.longPressAt(wordAt(tester, 1, 4));
      await tester.pumpAndSettle();
      expect(find.text('Geniş zamanda he, she ve it ile fiil -s alır: says.'), findsOneWidget);
      await tester.tap(find.text('Yavaş dinle'));
      await tester.pump();
      expect((device.engine.playing, device.engine.speed), (true, 0.75));
      await tester.tapAt(wordAt(tester, 1, 4, last: true));
      await tester.pumpAndSettle();
      expect((await written(container, EventType.wordTapped)).single['lexeme'], 'bus|NOUN');
    });

    testWidgets('is not needed: a screen reader is told what a sentence does, and reaches its words in its sheet', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.translation, TranslationMode.onTap);
      await tester.pumpAndSettle();
      const openSentence = CustomSemanticsAction(label: 'Cümleyi aç');
      final sentence = find.semantics.byLabel('Deniz gets on the bus.');
      expect(
        sentence.evaluate().single,
        isSemantics(onTapHint: 'Çeviriyi göster', onLongPressHint: 'Cümleyi aç', customActions: [openSentence]),
      );
      tester.semantics.customAction(sentence, openSentence);
      await tester.pumpAndSettle();
      final word = find.semantics.byLabel('gets: biner');
      expect(partsInOtherLanguages(word.evaluate().single.attributedLabel), [('en', 'gets')]);
      tester.semantics.tap(word);
      await tester.pumpAndSettle();
      expect(find.byType(WordBubble), findsOneWidget);
      expect((await written(container, EventType.wordTapped)).single['lexeme'], 'get|VERB');
      // The bubble says its word and the meaning by itself.
      final said = tester.semantics.find(find.descendant(of: find.byType(WordBubble), matching: find.text('biner')));
      expect(said, isSemantics(label: 'gets: biner', isLiveRegion: true));
      semantics.dispose();
    });

    testWidgets('beside the words shows the translation when that waits for it', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.bySemanticsLabel('Çeviri açık'));
      await tester.pumpAndSettle();
      expect(find.text('Deniz otobüse biner.'), findsNothing);
      final besideTheWords = tester.getTopRight(find.byType(SentenceText).first) + const Offset(-4, 12);
      for (final isShown in [true, false, true]) {
        await tester.tapAt(besideTheWords);
        await tester.pumpAndSettle();
        expect(find.text('Deniz otobüse biner.'), isShown ? findsOneWidget : findsNothing);
      }
      expect(await written(container, EventType.translationRevealed), [
        {'sentence': 0},
      ]);
    });
  });

  group('the end of a story', () {
    testWidgets('says how long it was read and which words were looked up, each once', (tester) async {
      await openStory(
        tester,
        // From another day.
        before: const [ActiveTime(seconds: 100, screen: ActiveScreen.reader, storyId: 'story-1')],
      );
      // A name, two words, and one of them again.
      for (final (sentence, token) in [(0, 0), (1, 0), (0, 1), (1, 0)]) {
        await tester.tapAt(wordAt(tester, sentence, token));
        await tester.pump(const Duration(seconds: 10));
        // The bubble lies over other words.
        await tester.tapAt(tester.getBottomRight(find.byType(SingleChildScrollView)) - const Offset(20, 20));
        await tester.pumpAndSettle();
      }
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      // Underlined, like every finished story in the library.
      expect(tester.widget<MarkerStroke>(find.byType(MarkerStroke)).form, MarkerForm.under);
      expect(find.text('Bitti.'), findsOneWidget);
      expect(find.text('2 dakika okudun, 2 kelimeye baktın.'), findsOneWidget);
      expect(find.text('Baktığın kelimeler'), findsOneWidget);
      expect(find.byType(WordList), findsOneWidget);
      expect(tester.widget<WordList>(find.byType(WordList)).words, [
        (word: 'this', gloss: 'bu'),
        (word: 'gets', gloss: 'biner'),
      ]);
    });

    testWidgets('has nothing to say about words when none was looked up', (tester) async {
      await openStory(tester);
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(find.text('Bir dakikadan az okudun.'), findsOneWidget);
      expect(find.text('Baktığın kelimeler'), findsNothing);
    });

    testWidgets('leads back to the library, also when it is only pulled away', (tester) async {
      final container = await openStory(tester);
      for (final leaveEnd in [
        () => tester.tap(find.text('Kütüphaneye dön')),
        () => tester.fling(find.text('Bitti.'), const Offset(0, 500), 3000),
        () => tester.tapAt(const Offset(200, 20)),
      ]) {
        await hearAll(tester, device);
        await tester.pumpAndSettle();
        await leaveEnd();
        await tester.pumpAndSettle();
        expect(find.byType(LibraryScreen), findsOneWidget);
        expect(find.byType(ReaderScreen), findsNothing);
        unawaited(container.read(routerProvider).push(Paths.toReader('story-1')));
        await tester.pumpAndSettle();
      }
    });

    testWidgets('leads to the quiz, and from there not back into the story', (tester) async {
      await openStory(tester);
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teste geç'));
      await tester.pumpAndSettle();
      expect(find.byType(QuizScreen), findsOneWidget);
      expect(find.byType(ReaderScreen), findsNothing);
      expect(device.engine.disposed, isTrue);
      await leave(tester);
      expect(find.byType(LibraryScreen), findsOneWidget);
    });

    testWidgets('waits until the settings are closed', (tester) async {
      await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await tester.tap(find.byTooltip('Sonraki cümle'));
      await tester.pump();
      await tester.tap(find.byTooltip('Okuma ayarları'));
      await pumpAFewTimes(tester);
      await hear(tester, device, 5200);
      await tester.pumpAndSettle();
      expect(find.text('Yazı boyutu'), findsOneWidget);
      expect(find.text('Bitti.'), findsNothing);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Bitti.'), findsOneWidget);
    });

    testWidgets('lets the screen go dark, until the story is heard again', (tester) async {
      await openStory(tester);
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(device.stayOn, [true, false]);
      await tester.tap(find.text('Çevirisiz tekrar oku'));
      await tester.pumpAndSettle();
      expect(device.stayOn, [true, false], reason: 'the second round waits for the reader as the first one did');
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.stayOn, [true, false, true]);
      await leave(tester);
    });
  });

  group('the second round', () {
    Future<ProviderContainer> readAgain(WidgetTester tester) async {
      final container = await openStory(tester);
      await tester.tapAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      // Looking at the end is not reading.
      await tester.pump(const Duration(minutes: 3));
      await tester.tap(find.text('Çevirisiz tekrar oku'));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('begins at the beginning, silent and without the translations', (tester) async {
      await readAgain(tester);
      final controller = readerOf(tester);
      expect((controller.currentSentence, controller.finishedSentences), (0, 0));
      expect((controller.phase, device.engine.playing), (ReaderPhase.paused, false));
      expect(find.text('Deniz otobüse biner.'), findsNothing);
      expect(find.bySemanticsLabel('Çeviri kapalı'), findsOneWidget);
      expect(find.text(hint), findsNothing);
    });

    testWidgets('can show the translations, which changes nothing for the next story', (tester) async {
      final container = await readAgain(tester);
      await tester.tap(find.bySemanticsLabel('Çeviri kapalı'));
      await tester.pumpAndSettle();
      expect(find.text('Deniz otobüse biner.'), findsOneWidget);
      expect(await container.read(databaseProvider).select(container.read(databaseProvider).settings).get(), isEmpty);
      await leave(tester);
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Çeviri açık'), findsOneWidget);
    });

    testWidgets('is a round of its own and the last one that is offered', (tester) async {
      final container = await readAgain(tester);
      await tester.tapAt(wordAt(tester, 0, 4));
      await tester.pumpAndSettle();
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      expect(find.text('Bir dakikadan az okudun, 1 kelimeye baktın.'), findsOneWidget);
      expect(find.text('Çevirisiz tekrar oku'), findsNothing);
      expect(find.text('Teste geç'), findsOneWidget);
      expect(find.text('Kütüphaneye dön'), findsOneWidget);
      expect(
        [for (final event in await written(container, EventType.storyCompleted)) event['mode']],
        ['listen', 'reread'],
      );
      expect(
        [for (final event in await written(container, EventType.sentenceFinished)) event['mode']],
        ['listen', 'listen', 'reread', 'reread'],
      );
      final database = container.read(databaseProvider);
      expect((await database.select(database.storyProgress).getSingle()).completedCount, 2);
      expect((await database.select(database.dailyActivity).getSingle()).storiesCompleted, 1);
    });
  });

  group('the settings', () {
    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.byTooltip('Okuma ayarları'));
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String option) async {
      await tester.ensureVisible(find.text(option));
      await tester.tap(find.text(option));
      await tester.pumpAndSettle();
    }

    testWidgets('hold at once, and in the next story', (tester) async {
      final container = await openStory(tester);
      expect(device.engine.speed, ReadingSpeed.calm.rate, reason: 'the story is for beginners');
      await openSettings(tester);
      await choose(tester, 'Yavaş');
      expect(device.engine.speed, ReadingSpeed.slow.rate);
      await choose(tester, 'Yok');
      expect(readerOf(tester).pauseMode, PauseMode.none);
      await tester.tap(find.bySemanticsLabel('Pembe'));
      await tester.pumpAndSettle();
      ReaderView page() => tester.widget(find.byType(ReaderView));
      expect(page().marker, MarkerColor.pink);
      await tester.drag(find.byType(Slider), const Offset(300, 0));
      await tester.pumpAndSettle();
      expect(page().readingStep, AppText.readingSteps.length - 1);
      await choose(tester, 'Gece');
      expect(AppColors.of(tester.element(find.byType(ReaderView))), AppColors.night);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await leave(tester);
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect((device.engine.speed, readerOf(tester).pauseMode), (ReadingSpeed.slow.rate, PauseMode.none));
      expect((page().marker, page().readingStep), (MarkerColor.pink, AppText.readingSteps.length - 1));
    });

    testWidgets('keep how the translation is shown', (tester) async {
      final container = await openStory(tester);
      for (final next in ['Çeviri açık', 'Çeviri dokunuşla']) {
        await tester.tap(find.bySemanticsLabel(next));
        await tester.pumpAndSettle();
      }
      expect(find.bySemanticsLabel('Çeviri kapalı'), findsOneWidget);
      expect(container.read(preferencesProvider).translationFor('A1'), TranslationMode.hidden);
    });

    testWidgets('another voice goes on with the same sentence', (tester) async {
      await openStory(tester);
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await tester.tap(find.byTooltip('Sonraki cümle'));
      await tester.pump();
      await tester.tap(find.byTooltip('Okuma ayarları'));
      await pumpAFewTimes(tester);
      await tester.tap(find.text('Erkek'));
      await pumpAFewTimes(tester);
      expect(device.engine.loaded!.path, startsWith('audio-en-us-2'));
      expect(device.words.loaded!.path, allOf(startsWith('words-en-us-2'), endsWith('.m4a')));
      expect((readerOf(tester).currentSentence, device.engine.playing), (1, true));
      expect(find.text('Bu ses internet gelince inecek.'), findsNothing);
    });

    testWidgets('the story goes on with the old voice until the new one is there', (tester) async {
      await openStory(tester);
      await openSettings(tester);
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(find.text('Erkek'));
      await pumpAFewTimes(tester);
      expect(find.text('Bu ses indiriliyor.'), findsOneWidget);
      expect(device.engine.loaded!.path, startsWith('audio-en-us-1'));
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Bu ses indiriliyor.'), findsNothing);
      expect(device.engine.loaded!.path, startsWith('audio-en-us-2'));
    });

    testWidgets('of two quick wishes for a voice the last one counts', (tester) async {
      await openStory(tester);
      await openSettings(tester);
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(find.text('Erkek'));
      await pumpAFewTimes(tester);
      await tester.tap(find.text('Kadın'));
      await pumpAFewTimes(tester);
      answer.complete();
      await tester.pumpAndSettle();
      expect(device.engine.loaded!.path, startsWith('audio-en-us-1'));
    });

    testWidgets('a voice that cannot be fetched is kept in mind, and the story stays with its own', (tester) async {
      final container = await openStory(tester);
      await openSettings(tester);
      content.broken = DioExceptionType.connectionError;
      await choose(tester, 'Erkek');
      expect(find.text('Bu ses internet gelince inecek.'), findsOneWidget);
      expect(device.engine.loaded!.path, startsWith('audio-en-us-1'));
      expect(container.read(preferencesProvider).voice, 'en-us-2');
      content.broken = null;
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await leave(tester);
      await tester.tap(find.byType(StoryRow).first);
      await tester.pumpAndSettle();
      expect(device.engine.loaded!.path, startsWith('audio-en-us-2'));
    });
  });

  group('sound that cannot be opened', () {
    Future<void> openSilentStory(WidgetTester tester) async {
      await openStory(tester);
      device.engine.failToLoad = true;
      // The other voice is broken as well.
      await tester.tap(find.byTooltip('Okuma ayarları'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erkek'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(find.text('Ses açılamadı'), findsOneWidget);
      expect(find.text('Deniz otobüse biner.'), findsOneWidget, reason: 'the text can still be read');
      content.asked.clear();
    }

    testWidgets('is fetched once more, whatever lies on the phone', (tester) async {
      await openSilentStory(tester);
      device.engine.failToLoad = false;
      await tester.tap(find.text('Yeniden indir'));
      await tester.pumpAndSettle();
      expect(content.asked, hasLength(6));
      expect(find.text('Ses açılamadı'), findsNothing);
      expect(readerOf(tester).phase, ReaderPhase.paused);
    });

    testWidgets('shows that it is being fetched for as long as that takes', (tester) async {
      final semantics = tester.ensureSemantics();
      await openSilentStory(tester);
      device.engine.failToLoad = false;
      final answer = Completer<void>();
      content.hold = answer.future;
      await tester.tap(find.text('Yeniden indir'));
      await pumpAFewTimes(tester);
      expect(find.bySemanticsLabel('Yeniden indiriliyor'), findsOneWidget);
      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Ses açılamadı'), findsNothing);
      expect(find.bySemanticsLabel('Yeniden indiriliyor'), findsNothing);
      semantics.dispose();
    });

    testWidgets('says why when that is not possible, and keeps the text', (tester) async {
      await openSilentStory(tester);
      content.broken = DioExceptionType.connectionError;
      await tester.tap(find.text('Yeniden indir'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Bu hikâyeyi okumak için internete bağlan.'), findsOneWidget);
      expect(find.text('Deniz otobüse biner.'), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });

  group('a phone that does not let the app be heard', () {
    testWidgets('leaves the story waiting and says why, until the story is heard', (tester) async {
      await openStory(tester);
      device.engine.refuses = true;
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Oynat'), findsOneWidget);
      expect(find.text('Ses şu an çalınamıyor'), findsOneWidget);
      expect(find.text('Telefondaki arama ya da başka bir ses bitince yeniden dene.'), findsOneWidget);
      expect(device.stayOn.lastOrNull, isNot(true), reason: 'nothing is read aloud');
      device.engine.refuses = false;
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      expect(device.engine.playing, isTrue);
      expect(find.text('Ses şu an çalınamıyor'), findsNothing);
      await leave(tester);
    });

    testWidgets('says in the bubble of a word that the word was not heard', (tester) async {
      await openStory(tester);
      device.words.refuses = true;
      await tester.tapAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Kelimeyi dinle'));
      await tester.pumpAndSettle();
      expect(device.words.sounding, isNull);
      expect(find.text('Kelimenin sesi çalınamadı.'), findsOneWidget);
    });
  });

  testWidgets('a word whose recordings cannot be opened says that it was not heard', (tester) async {
    device.failToLoadClips = true;
    await openStory(tester);
    await tester.tapAt(wordAt(tester, 0, 1));
    await tester.pumpAndSettle();
    expect(find.text('biner'), findsOneWidget, reason: 'its meaning is there all the same');
    await tester.tap(find.byTooltip('Kelimeyi dinle'));
    await tester.pumpAndSettle();
    expect(find.text('Kelimenin sesi çalınamadı.'), findsOneWidget);
  });

  group('a story that cannot be opened', () {
    testWidgets('says why, and opens when the reader tries again', (tester) async {
      content.broken = null;
      final container = await openStory(tester, fetched: true);
      await leave(tester);
      content.broken = DioExceptionType.connectionError;
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect(find.text('Hikâye açılamadı'), findsOneWidget);
      expect(find.text('Bu hikâyeyi okumak için internete bağlan.'), findsOneWidget);
      content.broken = null;
      await tester.tap(find.text('Yeniden dene'));
      await tester.pumpAndSettle();
      expect(find.byType(ReaderView), findsOneWidget);
      expect(await written(container, EventType.storyOpened), hasLength(2));
    });

    testWidgets('shows that it is on its way, and can be left meanwhile', (tester) async {
      final answer = Completer<void>();
      final container = await openStory(tester);
      await leave(tester);
      content.hold = answer.future;
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await pumpAFewTimes(tester);
      expect(find.bySemanticsLabel('Hikâye açılıyor'), findsOneWidget);
      await tester.tap(find.byTooltip('Kapat'));
      // The page needs a moment to slide away.
      await pumpAFewTimes(tester);
      await pumpAFewTimes(tester);
      expect(find.byType(ReaderScreen), findsNothing);
      expect(find.byType(LibraryScreen), findsOneWidget);
      answer.complete();
      await tester.pumpAndSettle();
      expect(device.engines, hasLength(1), reason: 'nobody waits for the second story any more');
    });

    testWidgets('because the phone cannot read its database offers nothing that would not help', (tester) async {
      final container = await openStory(tester);
      await leave(tester);
      final database = container.read(databaseProvider);
      await database.customStatement('DROP TABLE story_progress');
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      expect(find.text('Uygulamayı kapatıp yeniden aç.'), findsWidgets);
      expect(find.text('Yeniden dene'), findsNothing);
    });
  });

  test('the marker runs ahead of the sound as the server says for this kind of phone', () {
    const config = RemoteConfig(highlightLeadMsIos: 40, highlightLeadMsAndroid: 90);
    for (final (platform, lead) in [(TargetPlatform.iOS, 40), (TargetPlatform.android, 90)]) {
      debugDefaultTargetPlatformOverride = platform;
      expect(config.highlightLead, Duration(milliseconds: lead));
    }
    debugDefaultTargetPlatformOverride = null;
  });

  test('every kind of word has a name, and one that comes later does no harm', () {
    final strings = readerStrings(AppLocalizationsTr());
    for (final kind in BaseTokenPosValue.values) {
      expect(strings.dictionaryLine('get', kind.value), matches(r'^get, \S'), reason: kind.value);
    }
    expect(strings.dictionaryLine('get', 'NEW'), 'get');
  });

  group('is a good screen', () {
    testOnPhones('at the start and with a word', (tester) async {
      final container = await openStory(tester);
      await expectGoodScreen(tester, container, 'reader');
      await tester.tapAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_word');
    });

    testOnPhones('whichever way the translation is shown: its name stands under its button in whole words', (
      tester,
    ) async {
      final container = await openStory(tester);
      final bar = find.byType(ReaderControls);
      final name = find.descendant(of: bar, matching: find.byType(Text)).first;
      final height = tester.getSize(bar).height;
      for (final mode in TranslationMode.values) {
        await container.read(preferencesStoreProvider).choose(Choice.translation, mode);
        await tester.pumpAndSettle();
        final lines = tester.getSize(name).height / tester.renderObject<RenderParagraph>(name).preferredLineHeight;
        final words = tester.widget<Text>(name).data!.split(' ').length;
        expect(lines, lessThanOrEqualTo(words), reason: '$mode: a word is broken');
        expect(tester.getSize(bar).height, height, reason: '$mode: the bar does not move under the finger');
      }
      await container.read(preferencesStoreProvider).choose(Choice.translation, TranslationMode.onTap);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_translation_on_tap');
    });

    testOnPhones('while it is read, without translations', (tester) async {
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.translation, TranslationMode.hidden);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await hear(tester, device, 1300);
      await expectGoodScreen(tester, container, 'reader_playing');
    });

    testOnPhones('while it waits for a tap to read on', (tester) async {
      final container = await openStory(tester);
      await container.read(preferencesStoreProvider).choose(Choice.pause, PauseMode.tap);
      // The name of this translation mode has the longest word: it must be whole under its icon on every phone.
      await container.read(preferencesStoreProvider).choose(Choice.translation, TranslationMode.onTap);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Oynat'));
      await tester.pump();
      await hear(tester, device, 2100);
      expect(readerOf(tester).phase, ReaderPhase.waitingForTap);
      expect(find.text(AppLocalizationsTr().reader_translation_on_tap), findsOneWidget);
      await expectGoodScreen(tester, container, 'reader_waiting');
      expect(find.text(tapToReadOn), findsOneWidget);
    });

    testOnPhones('at the end', (tester) async {
      final container = await openStory(tester);
      for (final (sentence, token) in [(0, 1), (0, 4), (1, 3), (1, 5)]) {
        await tester.tapAt(wordAt(tester, sentence, token));
        await tester.pumpAndSettle();
      }
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_end');
      await tester.tap(find.text('Çevirisiz tekrar oku'));
      await tester.pumpAndSettle();
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_end_again');
    });

    testOnPhones('at an end that the phone could not keep', (tester) async {
      final container = await openStory(tester);
      disk.full = true;
      await hearAll(tester, device);
      await tester.pumpAndSettle();
      // The papers are chosen on a phone that has room again; the end is still not kept.
      disk.full = false;
      expect(find.text(endNotKept), findsOneWidget);
      await expectGoodScreen(tester, container, 'reader_end_not_kept');
    });

    testOnPhones('with its sheets', (tester) async {
      final container = await openStory(tester);
      await tester.tap(find.byTooltip('Okuma ayarları'));
      await tester.pumpAndSettle();
      content.broken = DioExceptionType.connectionError;
      await tester.tap(find.text('Erkek'));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_settings');
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      await tester.longPressAt(wordAt(tester, 0, 1));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_sentence');
    });

    testOnPhones('when something is missing', (tester) async {
      final container = await openStory(tester);
      device.engine.failToLoad = true;
      await container.read(preferencesStoreProvider).choose(Choice.voice, 'en-us-2');
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_silent');
      await leave(tester);
      content.broken = DioExceptionType.connectionError;
      unawaited(container.read(routerProvider).push(Paths.toReader('story-2')));
      await tester.pumpAndSettle();
      await expectGoodScreen(tester, container, 'reader_failed');
    });
  });
}
