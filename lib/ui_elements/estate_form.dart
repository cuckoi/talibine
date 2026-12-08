import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Schema-driven listing form (assets/estate.json) for sellers ('satici')
/// and buyers ('alici'). Also used for editing and, with [onSubmit], for
/// the expertise calculation.
class EstateForm extends StatefulWidget {
  const EstateForm({
    super.key,
    this.listing,
    this.section = 'satici',
    this.title,
    this.onSubmit,
    this.hidden = const {},
  });
  final Map<String, dynamic>? listing; // set when editing
  final String section; // 'satici' or 'alici'
  final String? title;
  final Future<void> Function(Map<String, dynamic> data)? onSubmit; // replaces the save
  final Set<String> hidden; // paths to leave out of the form

  @override
  State<EstateForm> createState() => _EstateFormState();
}

class _EstateFormState extends State<EstateForm> {
  Map<String, dynamic>? schema;
  Map<String, dynamic>? locations; // { "VAN": { "BAHÇESARAY": ["..."] }, ... }
  final Map<String, dynamic> values = {}; // key: "satici/ilan/detay/fiyat"
  final List<String> _images = [];
  int _reset = 0;
  bool _saving = false;

  String get _section => widget.section;
  String get _ilPath => '$_section/ilan/detay/il';
  String get _ilcePath => '$_section/ilan/detay/ilce';
  String get _mahallePath => '$_section/ilan/detay/mahalle';
  static const String _defaultIl = 'eskişehir';

  static const _sectionTitles = {
    'satici_detay': 'satıcı bilgileri',
    'alici_detay': 'alıcı bilgileri',
    'detay': 'ilan detayı',
    'ek_detay': 'ek özellikler',
  };

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final results = await Future.wait([
      rootBundle.loadString('assets/estate.json'),
      rootBundle.loadString('assets/addr.json'),
    ]);
    if (!mounted) return;
    setState(() {
      schema = jsonDecode(results[0]) as Map<String, dynamic>;
      // alici.ilan is minified in the JSON: buyers use the full satici spec
      if (schema!['alici']['ilan'] is List) {
        schema!['alici']['ilan'] = schema!['satici']['ilan'];
      }
      locations = jsonDecode(results[1]) as Map<String, dynamic>;
      final l = widget.listing;
      if (l == null) {
        _initDefaultLocation();
      } else {
        _prefill(l);
        _images.addAll(((l['images'] as List?) ?? []).cast<String>());
      }
    });
  }

  void _initDefaultLocation() {
    values[_ilPath] = _defaultIl;
    values.remove(_ilcePath);
    values.remove(_mahallePath);
  }

  // listing JSON is flat: detay fields at the top, ek_detay groups in
  // l['ek_detay'], contact fields in l['<kind>_detay'].
  void _prefill(Map<String, dynamic> l) {
    final s = schema![_section] as Map<String, dynamic>;
    final contactKey = '${_section}_detay';
    final contact = (l[contactKey] as Map?) ?? {};
    for (final e in ((s[contactKey] as Map?) ?? {}).entries) {
      _prefillField('$_section/$contactKey/${e.key}', e.value as Map, contact[e.key]);
    }
    final ilan = s['ilan'] as Map<String, dynamic>;
    for (final e in (ilan['detay'] as Map).entries) {
      _prefillField('$_section/ilan/detay/${e.key}', e.value as Map, l[e.key]);
    }
    final ek = (l['ek_detay'] as Map?) ?? {};
    for (final e in (ilan['ek_detay'] as Map).keys) {
      for (final item in ((ek[e] as List?) ?? []).map((i) => '$i')) {
        values['$_section/ilan/ek_detay/$e/$item'] = true;
      }
    }
  }

  void _prefillField(String path, Map f, dynamic v) {
    if (v == null || v == '') return;
    if (f['type'] == 'bool') {
      values[path] = v == true;
    } else if (f['format'] == 'money') {
      values[path] = moneyText(v);
    } else if (v is num && f['type'] == 'number') {
      values[path] = v.round() == v ? v.round().toString() : v.toString();
    } else {
      values[path] = v.toString();
    }
  }

  // Case-insensitive lookup for Turkish characters (İ/i, I/ı, Ş/ş, Ğ/ğ, Ü/ü, Ö/ö, Ç/ç)
  String _norm(String s) => s.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  Map<String, dynamic>? _ilcelerFor(String? ilValue) {
    if (locations == null || ilValue == null) return null;
    final target = _norm(ilValue);
    for (final k in locations!.keys) {
      if (_norm(k) == target) {
        final raw = locations![k];
        return raw is Map<String, dynamic> ? raw : null;
      }
    }
    return null;
  }

  List<String> _ilOptions() {
    if (locations == null || locations!.isEmpty) return [_defaultIl];
    return locations!.keys.toList();
  }

  List<String> _ilceOptions() =>
      _ilcelerFor(values[_ilPath] as String?)?.keys.toList() ?? const [];

  List<String> _mahalleOptions() {
    final ilceler = _ilcelerFor(values[_ilPath] as String?);
    final selectedIlce = values[_ilcePath] as String?;
    if (ilceler == null || selectedIlce == null) return const [];
    final target = _norm(selectedIlce);
    for (final entry in ilceler.entries) {
      if (_norm(entry.key) == target && entry.value is List) {
        return (entry.value as List).cast<String>();
      }
    }
    return const [];
  }

  List<String> _optionsForField(String path, Map<String, dynamic> f) {
    if (path == _ilPath) return _ilOptions();
    if (path == _ilcePath) return _ilceOptions();
    if (path == _mahallePath) return _mahalleOptions();
    return (f['options'] as List).cast<String>();
  }

  // Stable keys: the dropdown the user just used must keep its element.
  // Re-keying it on its own value disposed its focus node; focus then fell
  // back to an earlier text field which scrolled the page up to itself.
  Key _dropdownKey(String path) {
    if (path == _ilcePath) return ValueKey('$path|${values[_ilPath]}');
    if (path == _mahallePath) {
      return ValueKey('$path|${values[_ilPath]}|${values[_ilcePath]}');
    }
    return ValueKey(path);
  }

  void _onLocationFieldChanged(String path, String? newValue) {
    setState(() {
      values[path] = newValue;
      if (path == _ilPath) {
        values.remove(_ilcePath);
        values.remove(_mahallePath);
      } else if (path == _ilcePath) {
        values.remove(_mahallePath);
      }
    });
  }

  bool _isLeafSection(Map<String, dynamic> m) => m.values.every(
        (v) => v is Map && (v.containsKey('label') || v.containsKey('items')),
      );

  Widget _node(String path, String key, dynamic node) {
    if (widget.hidden.contains(path)) return const SizedBox.shrink();
    if (node is List) return const SizedBox.shrink();
    final m = node as Map<String, dynamic>;
    if (m.containsKey('items')) return _group(path, m);
    if (m.containsKey('label')) return _field(path, m);
    final children = [
      for (final e in m.entries) _node('$path/${e.key}', e.key, e.value),
    ];
    if (_isLeafSection(m)) {
      return FormSection(title: _sectionTitles[key] ?? key, children: children);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _field(String path, Map<String, dynamic> f) {
    final label = capitalizeTr(f['label'] as String);
    final isLocationField = path == _ilPath || path == _ilcePath || path == _mahallePath;

    if (f.containsKey('options') || isLocationField) {
      final o = _optionsForField(path, f);
      final currentVal = values[path] as String?;
      String? validVal;
      if (currentVal != null) {
        for (final item in o) {
          if (_norm(item) == _norm(currentVal)) validVal = item;
        }
      }
      if (validVal != null) values[path] = validVal;

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: _dropdownKey(path),
          initialValue: validVal,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            for (final v in o) DropdownMenuItem<String>(value: v, child: Text(v)),
          ],
          onChanged: o.isEmpty
              ? null
              : (v) {
                  if (isLocationField) {
                    _onLocationFieldChanged(path, v);
                  } else {
                    values[path] = v;
                  }
                },
        ),
      );
    }

    if (f['type'] == 'bool') {
      return SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        value: values[path] ?? false,
        onChanged: (v) => setState(() => values[path] = v),
      );
    }

    final money = f['format'] == 'money';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        initialValue: values[path]?.toString(),
        decoration: InputDecoration(
          labelText: label,
          suffixText: money ? '₺' : null,
        ),
        keyboardType: switch (f['type']) {
          'number' => TextInputType.number,
          'multiline' => TextInputType.multiline,
          _ => TextInputType.text,
        },
        inputFormatters: money
            ? [MoneyInputFormatter()]
            : f['type'] == 'number'
                ? [FilteringTextInputFormatter.digitsOnly]
                : null,
        minLines: f['type'] == 'multiline' ? 3 : null,
        maxLines: f['type'] == 'multiline' ? null : 1,
        onChanged: (v) => values[path] = v.trim(),
      ),
    );
  }

  Widget _group(String path, Map<String, dynamic> g) {
    final items = (g['items'] as List).cast<String>();
    final picked = items.where((i) => values['$path/$i'] == true).length;
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      title: Text(capitalizeTr(g['label'] as String)),
      subtitle: picked == 0 ? null : Text('$picked seçili'),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in items)
              FilterChip(
                label: Text(item),
                selected: values['$path/$item'] == true,
                onSelected: (v) => setState(() => values['$path/$item'] = v),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  dynamic _collect(String path, dynamic node) {
    if (node is List) return null;
    final m = node as Map<String, dynamic>;
    if (m.containsKey('items')) {
      return [
        for (final i in (m['items'] as List).cast<String>())
          if (values['$path/$i'] == true) i,
      ];
    }
    if (m.containsKey('label')) {
      final v = values[path];
      if (m['type'] == 'bool') return v ?? false;
      if (m['format'] == 'money') return parseMoney(v);
      return v;
    }
    final out = <String, dynamic>{};
    for (final e in m.entries) {
      final v = _collect('$path/${e.key}', e.value);
      if (v != null && v != '' && !(v is List && v.isEmpty)) out[e.key] = v;
    }
    return out;
  }

  Future<void> _submit() async {
    final kind = _section;
    final username = context.read<AuthProvider>().username;
    final data = _collect(kind, schema![kind]) as Map<String, dynamic>;
    if (widget.onSubmit != null) {
      await widget.onSubmit!(data);
      return;
    }
    if (kind == 'satici') {
      (data.putIfAbsent('ilan', () => <String, dynamic>{}) as Map)['images'] = _images;
    }
    final editing = widget.listing != null;
    final body = jsonEncode({'username': username, kind: data});
    final headers = {'Content-Type': 'application/json'};
    setState(() => _saving = true);
    http.Response? res;
    try {
      res = editing
          ? await http.put(
              Uri.parse('${Constants.listings}$kind/${widget.listing!['id']}'),
              headers: headers,
              body: body,
            )
          : await http.post(
              Uri.parse('${Constants.listings}$kind'),
              headers: headers,
              body: body,
            );
    } catch (_) {
      res = null;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    final ok = res != null && res.statusCode == (editing ? 200 : 201);
    final message = ok
        ? (editing ? 'Güncellendi' : 'Kaydedildi')
        : res == null
            ? 'Bağlantı hatası'
            : res.statusCode == 403
                ? 'Bu ilanı sadece ilan sahibi düzenleyebilir'
                : 'Hata (${res.statusCode}): ${res.body}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    if (!ok) return;
    if (editing) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      values.clear();
      _images.clear();
      _initDefaultLocation();
      _reset++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final custom = widget.onSubmit != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title ??
              (widget.listing != null
                  ? 'İlanı düzenle'
                  : _section == 'satici'
                      ? 'İlan ver'
                      : 'Alıcı ekle'),
        ),
      ),
      floatingActionButton: schema == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _saving ? null : _submit,
              icon: _saving
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Icon(custom ? Icons.calculate : Icons.check),
              label: Text(custom ? 'Hesapla' : (widget.listing != null ? 'Kaydet' : 'Gönder')),
            ),
      body: schema == null
          ? const Center(child: CircularProgressIndicator())
          : FormPage(
              children: [
                KeyedSubtree(
                  key: ValueKey('$_section-$_reset'),
                  child: _node(_section, _section, schema![_section]),
                ),
                if (_section == 'satici' && !custom) _imagePicker(),
              ],
            ),
    );
  }

  Future<void> _pickImages() async {
    final files = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 80);
    if (files.isEmpty) return;
    final urls = await Future.wait(files.map(_upload));
    if (!mounted) return;
    setState(() => _images.addAll(urls.whereType<String>()));
  }

  Future<String?> _upload(XFile f) async {
    final req = http.MultipartRequest('POST', Uri.parse(Constants.uploads))
      ..files.add(http.MultipartFile.fromBytes('file', await f.readAsBytes(), filename: f.name));
    final res = await req.send();
    final body = await res.stream.bytesToString();
    if (res.statusCode == 200) return (jsonDecode(body) as Map)['url'] as String;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Resim yüklenemedi (${res.statusCode})')),
      );
    }
    return null;
  }

  Widget _imagePicker() => FormSection(
        title: 'resimler',
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final url in _images)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Stack(
                    children: [
                      Image.network(url, width: 96, height: 96, fit: BoxFit.cover),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: InkWell(
                          onTap: () => setState(() => _images.remove(url)),
                          child: const CircleAvatar(
                            radius: 11,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              OutlinedButton.icon(
                onPressed: _pickImages,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Resim ekle'),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
      );
}
