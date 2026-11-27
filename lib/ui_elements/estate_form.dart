import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:image_picker/image_picker.dart';

final List<String> _images = [];

class EstateForm extends StatefulWidget {
  const EstateForm({super.key, this.listing});
  final Map<String, dynamic>? listing;

  @override
  State<EstateForm> createState() => _EstateFormState();
}

class _EstateFormState extends State<EstateForm> {
  Map<String, dynamic>? schema;
  Map<String, dynamic>? locations; // { "VAN": { "BAHÇESARAY": ["..."] }, ... }
  final Map<String, dynamic> values = {}; // key: "satici/ilan/detay/fiyat"
  final Map<String, int> _resets = {};

  static const String _ilPath = 'satici/ilan/detay/il';
  static const String _ilcePath = 'satici/ilan/detay/ilce';
  static const String _mahallePath = 'satici/ilan/detay/mahalle';
  static const String _defaultIl = 'eskişehir';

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
      locations = jsonDecode(results[1]) as Map<String, dynamic>;
      if (widget.listing == null) {
        _initDefaultLocation();
      } else {
        for (final e in schema!.entries) {
          if (e.key == 'satici') _prefill(e.key, e.key, e.value, widget.listing!);
        }
        _images
          ..clear()
          ..addAll(((widget.listing!['images'] as List?) ?? []).cast<String>());
      }
      debugPrint((schema!['satici']['ilan']['detay'] as Map).keys.join(', '));

    });
  }

  void _initDefaultLocation() {
    values[_ilPath] = _defaultIl;
    values.remove(_ilcePath);
    values.remove(_mahallePath);
  }
  void _prefill(String path, String key, dynamic node, Map<String, dynamic> l) {
    if (node is List) return;
    final m = node as Map<String, dynamic>;
    if (m.containsKey('items')) {
      for (final i in ((l[key] as List?) ?? []).cast<String>()) {
        values['$path/$i'] = true;
      }
    } else if (m.containsKey('label')) {
      final v = l[key];
      if (v == null || v == '') return;
      values[path] = m['type'] == 'bool' ? v : v.toString();
    } else {
      for (final e in m.entries) {
        _prefill('$path/${e.key}', e.key, e.value, l);
      }
    }
  }
  // Case-insensitive lookup for Turkish characters (İ/i, I/ı, Ş/ş, Ğ/ğ, Ü/ü, Ö/ö, Ç/ç)
  String _norm(String s) => s
      .trim()
      .replaceAll('İ', 'i')
      .replaceAll('I', 'ı')
      .toLowerCase();

  String? _findProvinceKey(String? ilValue) {
    if (locations == null || ilValue == null) return null;
    final target = _norm(ilValue);
    for (final k in locations!.keys) {
      if (_norm(k) == target) return k;
    }
    return null;
  }

  Map<String, dynamic>? _ilcelerFor(String? ilValue) {
    final provKey = _findProvinceKey(ilValue);
    if (provKey == null) return null;
    final raw = locations![provKey];
    return raw is Map<String, dynamic> ? raw : null;
  }

  List<String> _ilOptions() {
    if (locations == null || locations!.isEmpty) return [_defaultIl];
    return locations!.keys.map((k) => k.toString()).toList();
  }

  List<String> _ilceOptions() {
    final ilceler = _ilcelerFor(values[_ilPath] as String?);
    if (ilceler == null) return const [];
    return ilceler.keys.map((k) => k.toString()).toList();
  }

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

  void _onLocationFieldChanged(String path, String? newValue) {
    setState(() {
      if (path == _ilPath) {
        values[_ilPath] = newValue;
        values.remove(_ilcePath);
        values.remove(_mahallePath);
      } else if (path == _ilcePath) {
        values[_ilcePath] = newValue;
        values.remove(_mahallePath);
      } else if (path == _mahallePath) {
        values[_mahallePath] = newValue;
      }
    });
  }

  Widget _node(String path, String key, dynamic node) {
    if (node is List) return const SizedBox.shrink();
    final m = node as Map<String, dynamic>;
    if (m.containsKey('items')) return _group(path, m);
    if (m.containsKey('label')) return _field(path, m);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            key.replaceAll('_', ' '),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final e in m.entries) _node('$path/${e.key}', e.key, e.value),
      ],
    );
  }

  Widget _field(String path, Map<String, dynamic> f) {
    final label = f['label'] as String;
    final isLocationField =
        path == _ilPath || path == _ilcePath || path == _mahallePath;

    if (f.containsKey('options') || isLocationField) {
      final o = _optionsForField(path, f);
      final currentVal = values[path] as String?;
      final validVal = (currentVal != null && o.contains(currentVal))
          ? currentVal
          : null;

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DropdownButtonFormField<String>(
          key: ValueKey('$path-$validVal-${o.length}'),
          initialValue: validVal,
          decoration: InputDecoration(labelText: label.toUpperCase()),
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
        title: Text(label),
        value: values[path] ?? false,
        onChanged: (v) => setState(() => values[path] = v),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
        child: TextFormField(
          initialValue: values[path]?.toString(),
          decoration: InputDecoration(labelText: label),
          keyboardType: switch (f['type']) {
            'number' => TextInputType.number,
            'multiline' => TextInputType.multiline,
            _ => TextInputType.text,
          },
          inputFormatters: f['type'] == 'number'
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          maxLines: f['type'] == 'multiline' ? null : 1,
          onChanged: (v) => values[path] = v.trim(),
        ),
    );
  }

  Widget _group(String path, Map<String, dynamic> g) {
    return ExpansionTile(
      title: Text((g['label'] as String).toUpperCase()),
      children: [
        for (final item in (g['items'] as List).cast<String>())
          CheckboxListTile(
            title: Text(item),
            value: values['$path/$item'] ?? false,
            onChanged: (v) => setState(() => values['$path/$item'] = v!),
          ),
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
      return m['type'] == 'bool' ? (v ?? false) : v;
    }
    final out = <String, dynamic>{};
    for (final e in m.entries) {
      final v = _collect('$path/${e.key}', e.value);
      if (v != null && v != '' && !(v is List && v.isEmpty)) out[e.key] = v;
    }
    return out;
  }

  Future<void> _submit(String kind) async {
    final username = context.read<AuthProvider>().username;
    final data = _collect(kind, schema![kind]) as Map<String, dynamic>;
    if (kind == 'satici') {
      (data['ilan'] as Map<String, dynamic>)['images'] = _images;
    }
    final editing = widget.listing != null;
    final body = jsonEncode({'username': username, kind: data});
    debugPrint(body);
    final headers = {'Content-Type': 'application/json'};
    final res = editing
        ? await http.put(
            Uri.parse('${Constants.listings}/${widget.listing!['id']}'),
            headers: headers,
            body: body,
          )
        : await http.post(
            Uri.parse('${Constants.listings}$kind'),
            headers: headers,
            body: body,
          );
    if (!mounted) return;
    final ok = res.statusCode == (editing ? 200 : 201);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Saved' : res.body)),
    );
    if (ok && editing) {
      Navigator.pop(context, true);
      return;
    }
    if (ok) {
      // ...your existing setState reset block, unchanged
    }
    if (ok) {
      setState(() {
        values.removeWhere((k, _) => k.startsWith('$kind/'));
        if (kind == 'satici') {
          _images.clear();
          _initDefaultLocation();
        }
        _resets[kind] = (_resets[kind] ?? 0) + 1;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.listing != null ? 'Düzenle' : 'İlan ver')),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      floatingActionButton: schema == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _submit('satici'),
              icon: const Icon(Icons.check),
              label: const Text('Gönder'),
            ),
      body: schema == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                KeyedSubtree(
                  key: ValueKey('satici-${_resets['satici'] ?? 0}'),
                  child: _node('satici', 'satici', schema!['satici']),
                ),
                _imagePicker(),
                ],
              ),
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
      ..files.add(
        http.MultipartFile.fromBytes('file', await f.readAsBytes(), filename: f.name),
      );
    final res = await req.send();
    final body = await res.stream.bytesToString();
    if (res.statusCode == 200) return (jsonDecode(body) as Map)['url'] as String;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Upload failed (${res.statusCode})')),
      );
    }
    return null;
  }

  Widget _imagePicker() => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text('Resimler', style: Theme.of(context).textTheme.titleMedium),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final url in _images)
                Stack(
                  children: [
                    Image.network(url, width: 96, height: 96, fit: BoxFit.cover),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: InkWell(
                        onTap: () => setState(() => _images.remove(url)),
                        child: const Icon(Icons.close, size: 18),
                      ),
                    ),
                  ],
                ),
              OutlinedButton.icon(
                onPressed: _pickImages,
                icon: const Icon(Icons.add_photo_alternate),
                label: const Text('Resim Ekle'),
              ),
            ],
          ),
        ],
      );
}
