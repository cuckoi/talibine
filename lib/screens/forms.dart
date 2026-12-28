import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

/// Customer request forms ("talep formu"): the user generates a shareable
/// link tied to their username; filled-in forms come back tagged with it.
class FormsPage extends StatefulWidget {
  const FormsPage({super.key});

  @override
  State<FormsPage> createState() => _FormsPageState();
}

class _FormsPageState extends State<FormsPage> {
  late Future<Map<String, dynamic>> _future = _load();
  bool _creating = false;

  String? get _username => context.read<AuthProvider>().username;

  Future<Map<String, dynamic>> _load() async {
    final uri = Uri.parse(Constants.forms).replace(queryParameters: {'username': ?_username});
    final res = await http.get(uri);
    if (res.statusCode != 200) throw Exception('Hata (${res.statusCode})');
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _create() async {
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        return AlertDialog(
          title: const Text('Yeni form'),
          content: TextField(
            controller: c,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Başlık (isteğe bağlı)'),
            onSubmitted: (v) => Navigator.pop(ctx, v),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
              onPressed: () => Navigator.pop(ctx, c.text),
              child: const Text('Oluştur'),
            ),
          ],
        );
      },
    );
    if (title == null || !mounted) return;
    setState(() => _creating = true);
    try {
      final res = await http.post(
        Uri.parse(Constants.forms),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': _username, if (title.trim().isNotEmpty) 'title': title.trim()}),
      );
      if (!mounted) return;
      if (res.statusCode == 201) {
        final form = (jsonDecode(res.body) as Map)['form'] as Map;
        _copy('${form['url']}');
        _reload();
      } else {
        _snack('Form oluşturulamadı (${res.statusCode})');
      }
    } catch (_) {
      if (mounted) _snack('Bağlantı hatası');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _copy(String url) {
    Clipboard.setData(ClipboardData(text: url));
    _snack('Bağlantı kopyalandı');
  }

  Widget _formTile(Map<String, dynamic> f) {
    final title = (f['title'] as String?)?.trim();
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.link),
      title: Text(title == null || title.isEmpty ? 'Talep formu #${f['id']}' : title),
      subtitle: Text('${f['url']}\n${addedStamp(f['created_by'], f['inserted_at'])}'),
      isThreeLine: true,
      trailing: IconButton(
        tooltip: 'Bağlantıyı kopyala',
        icon: const Icon(Icons.copy),
        onPressed: () => _copy('${f['url']}'),
      ),
    );
  }

  String _budget(dynamic min, dynamic max) {
    if (min == null && max == null) return '-';
    if (min == null) return '${formatMoney(max)}\'ye kadar';
    if (max == null) return '${formatMoney(min)} ve üzeri';
    return '${formatMoney(min)} – ${formatMoney(max)}';
  }

  Widget _submission(Map<String, dynamic> s) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    String list(dynamic v) => ((v as List?) ?? []).join(', ');
    Widget row(String k, String v) => v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 120, child: Text(k, style: muted)),
                Expanded(child: Text(v)),
              ],
            ),
          );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${s['ad_soyad'] ?? '-'}', style: text.titleMedium),
            if ((s['form_title'] ?? '') != '') Text('${s['form_title']}', style: muted),
            const SizedBox(height: 8),
            row('İrtibat', '${s['irtibat'] ?? ''}'),
            row('Şehir', list(s['sehirler'])),
            row('İlçe', list(s['ilceler'])),
            row('Mahalle', list(s['mahalleler'])),
            row('Bütçe', _budget(s['butce_min'], s['butce_max'])),
            row('Oda sayısı', '${s['oda_sayisi'] ?? ''}'),
            row('Açıklama', '${s['aciklama'] ?? ''}'),
            const SizedBox(height: 6),
            Text(
              '${s['created_by']} formu üzerinden '
              '${addedStamp(null, s['inserted_at'])}',
              style: muted,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Talep formları'),
        actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _creating ? null : _create,
        icon: const Icon(Icons.add_link),
        label: const Text('Form oluştur'),
      ),
      body: FutureBuilder(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final forms = ((snap.data!['forms'] as List?) ?? []).cast<Map<String, dynamic>>();
          final subs = ((snap.data!['submissions'] as List?) ?? []).cast<Map<String, dynamic>>();
          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: FormPage(
              children: [
                FormSection(
                  title: 'formlarım',
                  children: [
                    if (forms.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          'Henüz form yok. "Form oluştur" ile müşterilerinize '
                          'gönderebileceğiniz bir bağlantı oluşturun.',
                        ),
                      ),
                    for (final f in forms) _formTile(f),
                  ],
                ),
                const SectionHeader('doldurulan formlar'),
                if (subs.isEmpty) const Text('Henüz doldurulan form yok.'),
                for (final s in subs) ...[_submission(s), fieldGap],
              ],
            ),
          );
        },
      ),
    );
  }
}
