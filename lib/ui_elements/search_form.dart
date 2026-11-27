import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:estateapp/ui_elements/listings_list.dart';

class SearchForm extends StatefulWidget {
  const SearchForm({super.key});

  @override
  State<SearchForm> createState() => _SearchFormState();
}

class _SearchFormState extends State<SearchForm> {
  Map<String, dynamic>? ilan; // satici/ilan: detay + ek_detay
  Map<String, dynamic>? locations;
  final Map<String, dynamic> values = {};

  static const String _ilPath = 'ilan/detay/il';
  static const String _ilcePath = 'ilan/detay/ilce';
  static const String _mahallePath = 'ilan/detay/mahalle';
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
    final schema = jsonDecode(results[0]) as Map<String, dynamic>;
    setState(() {
      ilan = schema['satici']['ilan'] as Map<String, dynamic>;
      locations = jsonDecode(results[1]) as Map<String, dynamic>;
      values[_ilPath] = _defaultIl;
    });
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

  Map<String, dynamic> _detay(String path, Map<String, dynamic> fields) {
    final out = <String, dynamic>{};
    for (final e in fields.entries) {
      final f = e.value as Map<String, dynamic>;
      final p = '$path/${e.key}';
      final dynamic v = f.containsKey('options')
          ? values[p]
          : switch (f['type']) {
              'bool' => values[p] == true ? true : null,
              'number' => {'min': values['$p/min'], 'max': values['$p/max']},
              _ => {'like': values[p]},
            };
      if (v is Map) v.removeWhere((_, x) => x == null || x == '');
      if (v != null && v != '' && !(v is Map && v.isEmpty)) out[e.key] = v;
    }
    return out;
  }

  Map<String, dynamic> _ekDetay(String path, Map<String, dynamic> groups) {
    final out = <String, dynamic>{};
    for (final e in groups.entries) {
      final g = e.value as Map<String, dynamic>;
      final picked = [
        for (final i in (g['items'] as List).cast<String>())
          if (values['$path/${e.key}/$i'] == true) i,
      ];
      if (picked.isNotEmpty) out[e.key] = picked;
    }
    return out;
  }

  void _search() {
    final filters = {
      'detay': _detay('ilan/detay', ilan!['detay'] as Map<String, dynamic>),
      'ek_detay': _ekDetay('ilan/ek_detay', ilan!['ek_detay'] as Map<String, dynamic>),
    };
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Sonuçlar')),
          body: ListingsList(filters: filters),
        ),
      ),
    );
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
      // Ensure the initial value exists in the list even if casing differs (e.g., 'eskişehir' vs 'ESKİŞEHİR')
      final validVal = currentVal == null
          ? null
          : o.firstWhere(
              (item) => _norm(item) == _norm(currentVal),
              orElse: () => '',
            );
      final resolvedVal = (validVal != null && validVal.isNotEmpty) ? validVal : null;
      if (resolvedVal != null && values[path] != resolvedVal) {
        values[path] = resolvedVal;
      }

      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: DropdownButtonFormField<String>(
          key: ValueKey('$path-$resolvedVal-${o.length}'),
          initialValue: resolvedVal,
          decoration: InputDecoration(labelText: label.toUpperCase()),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('—')),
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

    if (f['type'] == 'number') {
      return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            for (final side in ['min', 'max']) ...[
              if (side == 'max') const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  decoration: InputDecoration(labelText: '$label $side'),
                  keyboardType: TextInputType.number,
                  onChanged: (v) => values['$path/$side'] = v,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TextField(
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => values[path] = v,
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
  @override
  Widget build(BuildContext context) {
    final ready = ilan != null && locations != null;
    return Scaffold(
      appBar: AppBar(title: const Text('Sonuçlar')),
      floatingActionButton: ready
          ? FloatingActionButton(onPressed: _search, child: const Icon(Icons.search))
          : null,
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final e in ilan!.entries) _node('ilan/${e.key}', e.key, e.value),
                ],
              ),
            ),
    );
  }
}
