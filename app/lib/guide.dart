import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cards.dart';
import 'strings.dart';

/// One topic of the guide: a title, a one-line summary and its lines of text.
class GuideTopic {
  GuideTopic(this.title, this.summary, this.lines);

  final String title;
  final String summary;
  final List<String> lines;

  /// Reads the small part of Markdown that assets/guide/*.md use: `#` starts a topic,
  /// `>` is its summary, then `##`, `-`, `1.`, four spaces for a command, `**` and `` ` ``.
  static List<GuideTopic> parse(String source) => [
    for (final part in source.split(RegExp('^# ', multiLine: true)).skip(1))
      () {
        final lines = part.trimRight().split('\n');
        return GuideTopic(lines[0], lines[1].substring(2), [
          for (final line in lines.skip(2))
            if (line.isNotEmpty) line,
        ]);
      }(),
  ];
}

/// The user guide. It ships inside the app, so it opens with no connection or root.
class GuidePage extends StatefulWidget {
  const GuidePage({super.key});

  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  Future<List<GuideTopic>>? _topics;
  late Strings _s;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _s = Strings.of(View.of(context).platformDispatcher.locale);
    _topics ??= rootBundle.loadString(_s.guideAsset).then(GuideTopic.parse);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(_s.guide)),
    body: SafeArea(
      child: FutureBuilder(
        future: _topics,
        builder: (context, topics) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          children: [
            for (final topic in topics.data ?? const <GuideTopic>[])
              OptionCard.page(
                title: topic.title,
                body: topic.summary,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => _TopicPage(topic: topic),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

class _TopicPage extends StatelessWidget {
  const _TopicPage({required this.topic});

  final GuideTopic topic;

  static final _numbered = RegExp(r'^(\d+\.) (.*)$');
  static final _marks = RegExp(r'\*\*(.+?)\*\*|`(.+?)`');

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(topic.title)),
    body: SafeArea(
      // Lets the person copy the commands.
      child: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [for (final line in topic.lines) _line(context, line)],
        ),
      ),
    ),
  );

  Widget _line(BuildContext context, String line) {
    if (line.startsWith('## ')) {
      return Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(
          line.substring(3),
          style: Theme.of(context).textTheme.titleLarge,
        ),
      );
    }
    if (line.startsWith('    ')) {
      return Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(cardRadius),
        ),
        child: Text(
          line.trim(),
          style: const TextStyle(fontFamily: 'monospace', fontSize: 14),
        ),
      );
    }
    if (line.startsWith('- ')) return _item('•', line.substring(2));
    final step = _numbered.firstMatch(line);
    if (step != null) return _item(step[1]!, step[2]!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: _text(line),
    );
  }

  Widget _item(String mark, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 26, child: Text(mark, style: _body)),
        Expanded(child: _text(text)),
      ],
    ),
  );

  static const _body = TextStyle(fontSize: 16, height: 1.45);

  Widget _text(String text) {
    final spans = <TextSpan>[];
    var end = 0;
    for (final mark in _marks.allMatches(text)) {
      spans.add(TextSpan(text: text.substring(end, mark.start)));
      spans.add(
        mark[1] != null
            ? TextSpan(
                text: mark[1],
                style: const TextStyle(fontWeight: FontWeight.w700),
              )
            : TextSpan(
                text: mark[2],
                style: const TextStyle(fontFamily: 'monospace'),
              ),
      );
      end = mark.end;
    }
    spans.add(TextSpan(text: text.substring(end)));
    return Text.rich(TextSpan(children: spans), style: _body);
  }
}
