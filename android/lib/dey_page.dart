import 'package:material_ui/material_ui.dart';

import 'data/dey_installer.dart';
import 'data/dey_runtime.dart';
import 'data/word_pack.dart';

class DeyPage extends StatefulWidget {
  const DeyPage({super.key});

  @override
  State<DeyPage> createState() => _DeyPageState();
}

class _DeyPageState extends State<DeyPage> {
  final _task = TextEditingController();
  final _scroll = ScrollController();
  bool _installed = false;
  bool _busy = false;
  int _received = 0;
  int _total = DeyInstaller.expectedBytes + WordPack.compressedBytes;
  String? _error;
  String? _answer;
  String? _plan;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _task.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final value =
        await DeyInstaller.isInstalled() && await WordPack.isInstalled();
    if (mounted) setState(() => _installed = value);
  }

  Future<void> _install() async {
    const total = DeyInstaller.expectedBytes + WordPack.compressedBytes;
    setState(() {
      _busy = true;
      _error = null;
      _received = 0;
      _total = total;
    });
    try {
      // The brain pack contains no database; Dey answers only from the
      // app's own databases, so installing Dey also downloads the whole
      // Souren word database (1,117,282 words). The Ganjoor pack is
      // downloaded separately from settings / on first use.
      await DeyInstaller.downloadAndInstall(onProgress: (received, _) {
        if (mounted) {
          setState(() {
            _received = received;
            _total = total;
          });
        }
      });
      await WordPack.downloadAndInstall(onProgress: (received, _) {
        if (mounted) {
          setState(() {
            _received = DeyInstaller.expectedBytes + received;
            _total = total;
          });
        }
      });
      if (mounted) setState(() => _installed = true);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _ask() async {
    final task = _task.text.trim();
    if (task.isEmpty || _busy) return;
    // Dismiss the keyboard so the answer card is not hidden behind it.
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _answer = null;
      _plan = null;
      _error = null;
    });
    try {
      final result = await DeyRuntime.run(task);
      if (mounted) {
        final plan = result['plan'];
        setState(() {
          _answer = result['answer'] as String;
          _plan = plan is List ? plan.map((e) => e.toString()).join('\n') : null;
        });
        // The answer is appended below the ask button; scroll it into view
        // instead of leaving it off-screen at the bottom of the list.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scroll.hasClients) {
            _scroll.animateTo(
              _scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 350),
              curve: Curves.easeOut,
            );
          }
        });
      }
    } catch (e) {
      // Runtime failures must remain visible; never replace them with a local
      // dictionary hit that falsely suggests the model answered.
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = _total > 0 ? (_received / _total).clamp(0.0, 1.0) : 0.0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('دی'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: ListView(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text('مغز فارسی دِی', style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              'قصد و اسلات را از متن تشخیص می‌دهد؛ معنی واژه و متن شعر فقط از پایگاه دادهٔ خود سورن خوانده می‌شود.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Text(
              'آماده‌سازی اولیهٔ دِی ممکن است کمی طول بکشد؛ داخل مدل دیتابیس جداگانه‌ای نیست و پاسخ‌ها از دیتابیس کامل لغت و گنجور خود سورن خوانده می‌شود.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Icon(_installed ? Icons.check_circle_rounded : Icons.psychology_alt_rounded),
                    const SizedBox(width: 10),
                    Expanded(child: Text(_installed ? 'مدل نصب شده · نسخهٔ ۱.۰.۰' : 'مدل هنوز نصب نشده')),
                  ]),
                  const SizedBox(height: 10),
                  const Text(
                      'حجم دانلود: مدل ۶٬۵۹۰٬۳۱۹ بایت + دیتابیس کامل لغت ۱۳۷٬۶۲۶٬۲۲۸ بایت (۱٬۱۱۷٬۲۸۲ واژه)'),
                  if (_busy && _total > 0) ...[
                    const SizedBox(height: 12),
                    LinearProgressIndicator(value: progress),
                    const SizedBox(height: 6),
                    Text('$_received از $_total بایت', style: theme.textTheme.bodySmall),
                  ],
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _install,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(_installed ? 'بررسی و نصب دوبارهٔ مدل' : 'دانلود و نصب مدل'),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _task,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _ask(),
              decoration: const InputDecoration(
                hintText: 'مثلاً معنی صنعت چیست؟',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _ask,
              child: Text(_busy ? 'در حال پردازش…' : 'پرسیدن از دی'),
            ),
            if (_answer != null) ...[
              const SizedBox(height: 18),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText(_answer!, style: theme.textTheme.bodyLarge),
                ),
              ),
              if (_plan != null) ...[
                const SizedBox(height: 8),
                ExpansionTile(title: const Text('مسیر پردازش'), children: [
                  Padding(padding: const EdgeInsets.all(12), child: Text(_plan!)),
                ]),
              ],
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
            ],
          ],
        ),
      ),
    );
  }
}
