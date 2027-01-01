import 'package:design_system/design_system.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reader/reader.dart';

/// Every component in every state, on a paper and with a text size that can be changed at the top.
class ShowcaseApp extends StatefulWidget {
  const ShowcaseApp({super.key, this.paper = PaperTheme.white, this.textScale = 1});

  final PaperTheme paper;
  final double textScale;

  @override
  State<ShowcaseApp> createState() => _ShowcaseAppState();
}

class _ShowcaseAppState extends State<ShowcaseApp> {
  late PaperTheme _paper = widget.paper;
  late double _textScale = widget.textScale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(AppColors.forPaper(_paper)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(_textScale)),
        child: child!,
      ),
      home: Builder(
        builder: (context) => Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: Space.x6),
              children: [
                _Part('Kâğıt ve yazı ölçeği', [
                  SegmentedChoice(
                    options: const [
                      (PaperTheme.white, 'Beyaz'),
                      (PaperTheme.straw, 'Saman'),
                      (PaperTheme.night, 'Gece'),
                    ],
                    value: _paper,
                    onChanged: (paper) => setState(() => _paper = paper),
                  ),
                  SegmentedChoice(
                    options: const [(1.0, '1'), (1.3, '1,3'), (AppText.largestScale, 'En büyük')],
                    value: _textScale,
                    onChanged: (scale) => setState(() => _textScale = scale),
                  ),
                ]),
                ..._parts(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _parts(BuildContext context) => [
    const _Part('Renkler', [_Swatches()]),
    const _Part('Yazılar', [_Texts()]),
    _Part('AppButton', [
      AppButton(label: 'Teste geç', onPressed: () {}),
      AppButton(label: 'Çevirisiz tekrar oku', kind: AppButtonKind.secondary, onPressed: () {}),
      AppButton(label: 'Kütüphaneye dön', kind: AppButtonKind.text, onPressed: () {}),
      const AppButton(label: 'Teste geç', onPressed: null),
      const AppButton(label: 'Çevirisiz tekrar oku', kind: AppButtonKind.secondary, onPressed: null),
      AppButton(label: 'Sıradaki hikâye', busyLabel: 'İndiriliyor', onPressed: () {}),
    ]),
    const _Part('LevelChip', [
      Wrap(
        spacing: Space.x2,
        children: [
          LevelChip(code: 'A1'),
          LevelChip(code: 'B2'),
        ],
      ),
    ]),
    const _Part('Spinner', [
      Row(
        children: [
          Spinner(semanticLabel: 'Açılıyor'),
          SizedBox(width: Space.x4),
          Spinner(value: 0.4, semanticLabel: 'İndiriliyor'),
        ],
      ),
    ]),
    _Part('MarkerStroke', [
      MarkerStroke(
        text: 'A story that is finished',
        style: _ink(context, AppText.storyTitle),
        marker: MarkerColor.yellow,
        form: MarkerForm.under,
      ),
      for (final marker in MarkerColor.values)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: MarkerStroke(text: 'The Wrong Bus', style: _ink(context, AppText.storyTitle), marker: marker),
        ),
      MarkerStroke(
        text: 'A long title that needs a second line to be read',
        style: _ink(context, AppText.readerTitle),
        marker: MarkerColor.yellow,
      ),
      MarkerStroke(
        text: 'The pen is half way along this title of two lines',
        style: _ink(context, AppText.readerTitle),
        marker: MarkerColor.yellow,
        progress: 0.6,
      ),
    ]),
    const _Part('ProgressLine', [
      ProgressLine(value: 0, marker: MarkerColor.yellow, semanticLabel: '0 / 12'),
      ProgressLine(value: 5 / 12, marker: MarkerColor.yellow, semanticLabel: '5 / 12'),
      ProgressLine(value: 1, marker: MarkerColor.blue, semanticLabel: '12 / 12'),
    ]),
    _Part('TaskBar', [
      TaskBar(
        leaveLabel: 'Kapat',
        onLeave: () {},
        progress: 1 / 5,
        marker: MarkerColor.yellow,
        progressLabel: 'Soru 2',
        position: '2 / 5',
      ),
    ]),
    _Part('PlayButton', [
      Center(
        child: PlayButton(label: 'Dinle', onPressed: () {}),
      ),
    ]),
    const _Part('Disclosure', [
      Disclosure(
        title: 'Where does Deniz want to go?',
        english: true,
        child: Text('Deniz, sürücüye merkeze gitmek istediğini söyler.'),
      ),
    ]),
    const _Part('Facing (geniş pencerede yan yana)', [
      Facing(
        first: Figure('4', unit: 'gün'),
        second: Figure.small('6 / 10', unit: 'dakika'),
        gap: Space.x4,
      ),
    ]),
    const _Part('Figure', [Figure('4', unit: 'gün'), Figure.small('6 / 10', unit: 'dakika')]),
    const _Part('StepLine', [StepLine(step: 2, steps: 3, semanticLabel: '3 adımdan 2.')]),
    const _Part('UnitHeader ve StoryRow', [_Stories()], wide: true),
    _Part('ChoiceOption', [
      ChoiceOption(text: 'To the city center', english: true, onPressed: () {}),
      const ChoiceOption(
        text: 'To the airport',
        english: true,
        state: ChoiceState.wrong,
        stateLabel: 'Yanlış',
        onPressed: null,
      ),
      const ChoiceOption(
        text: 'To her house, because she forgot her keys there this morning',
        english: true,
        state: ChoiceState.correct,
        stateLabel: 'Doğru',
        onPressed: null,
      ),
      const ChoiceOption(text: 'Şehir merkezine', state: ChoiceState.other, onPressed: null),
    ]),
    _Part('SelectBox', [
      SelectBox(
        selected: true,
        onPressed: () {},
        child: Text('This is Deniz. Deniz is new here.', style: _ink(context, AppText.bodyEnglish)),
      ),
      SelectBox(
        selected: false,
        onPressed: () {},
        child: Text('10 dakika', style: _ink(context, AppText.body)),
      ),
    ]),
    _Part('BackArrow ve SettingTile', [
      BackArrow(label: 'Geri', onPressed: () {}),
      SettingTile(title: 'Günlük hedef', value: '10 dakika', onPressed: () {}),
      SettingTile(title: 'Hakkında', onPressed: () {}),
    ], wide: true),
    const _Part('AppTextField', [
      _Field(label: 'Ad'),
      _Field(label: 'Ad', text: 'Deniz'),
      _Field(label: 'Jeton', text: 'yanlış', error: 'Jeton geçersiz. Yönetim panelinden yenisini al.'),
    ]),
    _Part('SegmentedChoice', [
      SegmentedChoice(options: const [(0, 'Yavaş'), (1, 'Normal'), (2, 'Hızlı')], value: 1, onChanged: (_) {}),
      SizedBox(
        width: 240,
        child: SegmentedChoice(
          options: const [(0, 'Yok'), (1, '1 sn'), (2, '2 sn'), (3, 'Dokununca')],
          value: 3,
          onChanged: (_) {},
        ),
      ),
    ]),
    _Part('MarkerChoice', [MarkerChoice(value: MarkerColor.green, nameOf: (marker) => marker.name, onChanged: (_) {})]),
    _Part('StateMessage', [
      StateMessage(
        title: 'Hikâyeler yüklenemedi',
        body: 'İnternet bağlantını denetleyip yeniden dene.',
        actionLabel: 'Yeniden dene',
        onAction: () {},
      ),
    ], wide: true),
    _Part('AppSheet ve AppToast', [
      AppButton(
        label: 'Alt sayfayı aç',
        kind: AppButtonKind.secondary,
        onPressed: () => showAppSheet<void>(context, builder: (_) => const _SheetContent()),
      ),
      AppButton(
        label: 'Bildirimi göster',
        kind: AppButtonKind.secondary,
        onPressed: () => showAppToast(context, 'Hikâye indirilemedi. Yeniden dene.'),
      ),
    ]),
    const _Part('WordBubble', [_Bubble()]),
    _Part('ReaderControls', [
      for (final playing in [false, true])
        ReaderControls(
          translationName: 'Çeviri açık',
          translationIcon: Icons.translate_rounded,
          playing: playing,
          labels: const ReaderControlLabels(
            previous: 'Önceki cümle',
            play: 'Oynat',
            pause: 'Duraklat',
            next: 'Sonraki cümle',
            settings: 'Ayarlar',
          ),
          onTranslation: () {},
          onPrevious: () {},
          onPlayPause: () {},
          onNext: () {},
          onSettings: () {},
        ),
    ], wide: true),
  ];
}

TextStyle _ink(BuildContext context, TextStyle style) => style.copyWith(color: AppColors.of(context).ink);

class _Part extends StatelessWidget {
  const _Part(this.name, this.children, {this.wide = false});

  final String name;
  final List<Widget> children;

  /// The components bring their own space at the sides.
  final bool wide;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: Space.x10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.symmetric(horizontal: context.gutter),
          child: Text(name, style: AppText.caption.copyWith(color: AppColors.of(context).pencil)),
        ),
        for (final child in children)
          Padding(
            padding: EdgeInsets.fromLTRB(wide ? 0 : context.gutter, Space.x3, wide ? 0 : context.gutter, 0),
            child: child,
          ),
      ],
    ),
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Wrap(
      spacing: Space.x2,
      runSpacing: Space.x2,
      children: [
        for (final color in [
          colors.paper,
          colors.paperRaised,
          colors.paperSunken,
          colors.rule,
          colors.ink,
          colors.pencil,
          colors.pen,
          colors.action,
          colors.correct,
          colors.wrong,
          colors.notice,
          for (final marker in MarkerColor.values) colors.markerFill(marker),
          // The mark of the word that is read, and the letters on it.
          colors.markerLive(MarkerColor.yellow),
          colors.onMarker,
        ])
          Container(
            width: Space.x10,
            height: Space.x10,
            decoration: BoxDecoration(
              color: color,
              border: Border.all(color: colors.rule),
              borderRadius: BorderRadius.circular(Radii.xs),
            ),
          ),
      ],
    );
  }
}

class _Texts extends StatelessWidget {
  const _Texts();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Deniz in a New City', style: _ink(context, AppText.unitTitle)),
      Text('The Wrong Bus', style: _ink(context, AppText.readerTitle)),
      Text('Where does Deniz want to go?', style: _ink(context, AppText.bodyEnglish)),
      Text('4 / 5', style: _ink(context, AppText.numeral)),
      Text('Kütüphane', style: _ink(context, AppText.screenTitle)),
      Text('Baktığın kelimeler', style: _ink(context, AppText.sectionTitle)),
      Text('Şoför, öğün, ığdır, çağrı, hâlâ', style: _ink(context, AppText.body)),
      Text('Yardımcı metin', style: _ink(context, AppText.bodySmall)),
      Text('4 dakika, 86 kelime', style: _ink(context, AppText.caption)),
    ],
  );
}

class _Stories extends StatelessWidget {
  const _Stories();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const UnitHeader(
        title: 'Deniz in a New City',
        titleSupport: 'Deniz yeni şehirde',
        progress: 0.4,
        progressLabel: '12 hikâyenin 5’i okundu',
        marker: MarkerColor.yellow,
      ),
      const SizedBox(height: Space.x2),
      for (final (index, status) in const <StoryStatus>[
        StoryReady(),
        StoryStarted(label: '12 cümlenin 5’i okundu', position: '5 / 12'),
        StoryReady(),
        StoryDownloading(label: 'İndiriliyor', progress: 0.6),
        StoryNotDownloaded(label: 'İndirilmemiş'),
        StoryUnavailable(label: 'Okumak için internet gerekir'),
      ].indexed) ...[
        if (index > 0) Divider(indent: context.gutter, endIndent: context.gutter),
        StoryRow(
          order: index + 1,
          title: index == 0 ? 'The Wrong Bus' : 'The Neighbor’s Cat',
          titleSupport: index == 0 ? 'Yanlış otobüs' : 'Komşunun kedisi',
          info: '4 dakika, 86 kelime',
          status: status,
          read: index == 0 ? const ReadMark(label: 'Bitti', marker: MarkerColor.yellow) : null,
          onTap: () {},
        ),
      ],
    ],
  );
}

class _SheetContent extends StatelessWidget {
  const _SheetContent();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Seviye', style: _ink(context, AppText.sectionTitle)),
      const SizedBox(height: Space.x2),
      Text('Kısa ve basit cümleler.', style: _ink(context, AppText.body)),
      SheetAction(icon: Icons.replay_rounded, label: 'Baştan başla', onPressed: () {}),
    ],
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble();

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 200 * MediaQuery.textScalerOf(context).scale(1),
    child: AnchoredBubble(
      anchor: const Rect.fromLTWH(60, 10, 40, 24),
      child: WordBubble(
        gloss: 'biner',
        chunk: (text: 'get on', gloss: '(taşıta) binmek'),
        note: 'He, she ve it ile fiil -s alır.',
        lemma: 'get',
        dictionaryLine: (lemma) => '$lemma, fiil',
        speakLabel: 'Kelimeyi dinle',
        onSpeak: () {},
      ),
    ),
  );
}

/// One with an [error] is a secret.
class _Field extends StatefulWidget {
  const _Field({required this.label, this.text, this.error});

  final String label;
  final String? text;
  final String? error;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _controller = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AppTextField(label: widget.label, controller: _controller, error: widget.error, secret: widget.error != null);
}
