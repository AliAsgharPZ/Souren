import 'package:material_ui/material_ui.dart';

import 'data/dey_installer.dart';
import 'data/dey_runtime.dart';

class DeyPage extends StatefulWidget {
  const DeyPage({super.key});

  @override
  State<DeyPage> createState() => _DeyPageState();
}

class _DeyPageState extends State<DeyPage> {
  final _task = TextEditingController();
  bool _installed = false;
  bool _busy = false;
  int _received = 0;
  int _total = DeyInstaller.expectedBytes;
  String? _error;
  String? _answer;
  String? _plan;
  bool _usedFallback = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final value = await DeyInstaller.isInstalled();
    if (mounted) setState(() => _installed = value);
  }

  Future<void> _install() async {
    setState(() {
      _busy = true;
      _error = null;
      _received = 0;
      _total = DeyInstaller.expectedBytes;
    });
    try {
      await DeyInstaller.downloadAndInstall(onProgress: (received, total) {
        if (mounted) {
          setState(() {
            _received = received;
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
    setState(() {
      _busy = true;
      _answer = null;
      _plan = null;
      _error = null;
      _usedFallback = false;
    });
    try {
      if (_installed) {
        final result = await DeyRuntime.run(task);
        if (result != null && result['answer'] is String) {
          if (mounted) {
            setState(() {
            _answer = result['answer'] as String;
              _plan = (result['plan'] as List?)?.join('\n');
            });
          }
          return;
        }
      }
      final fallback = await DeyRuntime.fallbackLookup(task);
      if (mounted) {
        setState(() {
          _answer = fallback ?? 'در دیتابیس فعلی سورن پاسخی برای این درخواست پیدا نشد.';
          _usedFallback = true;
        });
      }
    } catch (e) {
      final fallback = await DeyRuntime.fallbackLookup(task);
      if (mounted) {
        setState(() {
          _answer = fallback ?? 'اجرای دی ناموفق بود و نتیجه‌ای در داده‌های محلی پیدا نشد.';
          _usedFallback = true;
          _error = e.toString();
        });
      }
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
              'آماده‌سازی اولیهٔ شاخص گنجور ممکن است چند دقیقه طول بکشد و در نسخهٔ مرجع حدود ۱٫۴۶ گیگابایت فضای ذخیره‌سازی لازم دارد.',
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
                  const Text('حجم دانلود: ۶٬۵۹۰٬۳۱۹ بایت'),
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
              if (_usedFallback)
                Text('پاسخ جایگزین از جستجوی محلی سورن است؛ مدل اجرا نشد.',
                    style: theme.textTheme.bodySmall),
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
