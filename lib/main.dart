import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

void main() => runApp(const LinkTimer());

Future<bool> openExternal(Uri uri) =>
    launchUrl(uri, mode: LaunchMode.externalApplication);

Uri? destination(String input) {
  final raw = input.trim();
  if (raw.isEmpty || RegExp(r'[\s\x00-\x1f\\]').hasMatch(raw)) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null ||
      !uri.hasScheme ||
      raw.endsWith(':') ||
      {
        'file',
        'content',
        'javascript',
        'data',
        'intent',
      }.contains(uri.scheme)) {
    return null;
  }
  if ((uri.isScheme('https') || uri.isScheme('http')) && uri.host.isEmpty) {
    return null;
  }
  return uri;
}

class LinkTimer extends StatelessWidget {
  const LinkTimer({
    super.key,
    this.open = openExternal,
    this.now = DateTime.now,
  });
  final Future<bool> Function(Uri) open;
  final DateTime Function() now;

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'Link Timer',
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff12625c)),
      scaffoldBackgroundColor: const Color(0xfff6f7f3),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(14)),
        ),
      ),
    ),
    home: _Home(open, now),
  );
}

class _Home extends StatefulWidget {
  const _Home(this.open, this.now);
  final Future<bool> Function(Uri) open;
  final DateTime Function() now;
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> with WidgetsBindingObserver {
  final link = TextEditingController(text: 'lka://pay');
  final delay = TextEditingController(text: '10');
  final form = GlobalKey<FormState>();
  DateTime? deadline;
  Uri? target;
  Timer? tick;
  int remaining = 10, total = 10;
  bool opening = false;
  String? feedback;
  bool failed = false;
  bool get busy => deadline != null || opening;
  bool get visible =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    tick?.cancel();
    if (state == AppLifecycleState.resumed) update();
  }

  void start() {
    if (busy || !form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    total = int.parse(delay.text.trim());
    setState(() {
      target = destination(link.text);
      deadline = widget.now().add(Duration(seconds: total));
      feedback = null;
      remaining = total;
    });
    update();
  }

  void update() {
    tick?.cancel();
    if (!mounted || deadline == null || !visible) return;
    final ms = deadline!.difference(widget.now()).inMilliseconds;
    if (ms <= 0) {
      unawaited(finish());
      return;
    }
    final seconds = (ms / 1000).ceil();
    if (seconds != remaining) setState(() => remaining = seconds);
    tick = Timer(Duration(milliseconds: (ms - 1) % 1000 + 1), update);
  }

  Future<void> finish() async {
    final uri = target!;
    // Consume this request before handing control to another app.
    setState(() {
      deadline = null;
      target = null;
      opening = true;
      remaining = 0;
    });
    bool ok;
    try {
      ok = await widget.open(uri);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      opening = false;
      failed = !ok;
      feedback = ok
          ? 'Ссылка передана системе.'
          : 'Не удалось открыть ссылку. Проверьте адрес и убедитесь, что целевое приложение установлено.';
    });
  }

  void cancel() {
    tick?.cancel();
    setState(() {
      deadline = null;
      target = null;
      failed = false;
      feedback = 'Таймер отменён.';
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tick?.cancel();
    link.dispose();
    delay.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entry = int.tryParse(delay.text.trim()) ?? 0;
    final seconds = busy ? remaining : entry.clamp(0, 86400);
    String two(int value) => value.toString().padLeft(2, '0');
    final time =
        '${seconds >= 3600 ? '${seconds ~/ 3600}:' : ''}${two(seconds ~/ 60 % 60)}:${two(seconds % 60)}';
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              children: [
                Row(
                  children: [
                    const Icon(Icons.link_rounded, color: Color(0xff146058)),
                    const SizedBox(width: 8),
                    Text(
                      'LINK TIMER',
                      style: theme.textTheme.labelLarge?.copyWith(
                        letterSpacing: 2,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                Text(
                  'Переход по таймеру',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: const Color(0xff133e39),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        opening
                            ? 'Открываем ссылку…'
                            : deadline == null
                            ? 'Задержка перехода'
                            : 'До перехода',
                        style: const TextStyle(color: Color(0xffd0e7dc)),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          time,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 64,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      LinearProgressIndicator(
                        value: deadline == null ? 0 : 1 - remaining / total,
                        color: const Color(0xffb6efaf),
                        backgroundColor: const Color(0xff456962),
                        borderRadius: BorderRadius.circular(5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                Form(
                  key: form,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: link,
                        enabled: !busy,
                        keyboardType: TextInputType.url,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Диплинк',
                          hintText: 'myapp://profile/42',
                          prefixIcon: Icon(Icons.link),
                        ),
                        validator: (v) => destination(v ?? '') == null
                            ? 'Введите ссылку со схемой, например myapp://home'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: delay,
                        enabled: !busy,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        onFieldSubmitted: (_) => start(),
                        decoration: const InputDecoration(
                          labelText: 'Задержка, секунды',
                          prefixIcon: Icon(Icons.timer_outlined),
                        ),
                        validator: (v) {
                          final s = int.tryParse((v ?? '').trim());
                          return s == null || s < 1 || s > 86400
                              ? 'Введите от 1 до 86 400 секунд'
                              : null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: opening
                        ? null
                        : deadline != null
                        ? cancel
                        : start,
                    icon: Icon(
                      deadline == null
                          ? Icons.play_arrow_rounded
                          : Icons.stop_rounded,
                    ),
                    label: Text(
                      deadline == null ? 'Запустить таймер' : 'Отменить таймер',
                    ),
                  ),
                ),
                if (feedback != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        feedback!,
                        style: TextStyle(
                          color: failed
                              ? theme.colorScheme.error
                              : theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 18),
                Text(
                  'Если свернуть приложение, просроченный таймер откроет ссылку при возврате.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
