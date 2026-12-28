import 'dart:convert';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:estateapp/ui_elements/listings_list.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Search over seller ('satici') or buyer ('alici') listings. The user has
/// to pick which one first.
class SearchForm extends StatefulWidget {
  const SearchForm({super.key});

  @override
  State<SearchForm> createState() => _SearchFormState();
}

class _SearchFormState extends State<SearchForm> {
  Map<String, dynamic>? ilan; // satici/ilan: detay + ek_detay (buyers share it)
  Map<String, dynamic>? locations;
  final Map<String, dynamic> values = {};
  String? _kind; // 'satici' | 'alici'

  static const String _ilPath = 'ilan/detay/il';
  static const String _ilcePath = 'ilan/detay/ilce';
  static const String _mahallePath = 'ilan/detay/mahalle';
  static const String _defaultIl = 'eskişehir';

  static const _sectionTitles = {'detay': 'ilan detayı', 'ek_detay': 'ek özellikler'};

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
    return sortedTr(locations!.keys);
  }

  List<String> _ilceOptions() {
    final keys = _ilcelerFor(values[_ilPath] as String?)?.keys;
    return keys == null ? const [] : sortedTr(keys);
  }

  List<String> _mahalleOptions() {
    final ilceler = _ilcelerFor(values[_ilPath] as String?);
    final selectedIlce = values[_ilcePath] as String?;
    if (ilceler == null || selectedIlce == null) return const [];
    final target = _norm(selectedIlce);
    for (final entry in ilceler.entries) {
      if (_norm(entry.key) == target && entry.value is List) {
        return sortedTr((entry.value as List).cast<String>());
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

  // Stable keys so the dropdown just used keeps its focus node (see EstateForm).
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

  Map<String, dynamic> _detay(String path, Map<String, dynamic> fields) {
    final out = <String, dynamic>{};
    for (final e in fields.entries) {
      final f = e.value as Map<String, dynamic>;
      final p = '$path/${e.key}';
      final money = f['format'] == 'money';
      final dynamic v = f.containsKey('options')
          ? values[p]
          : switch (f['type']) {
              'bool' => values[p] == true ? true : null,
              'number' => {
                  'min': money ? parseMoney(values['$p/min']) : values['$p/min'],
                  'max': money ? parseMoney(values['$p/max']) : values['$p/max'],
                },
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
    final kind = _kind;
    if (kind == null) return;
    final filters = {
      'detay': _detay('ilan/detay', ilan!['detay'] as Map<String, dynamic>),
      'ek_detay': _ekDetay('ilan/ek_detay', ilan!['ek_detay'] as Map<String, dynamic>),
    };
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ListingsList(kind: kind, filters: filters),
      ),
    );
  }

  Widget _node(String path, String key, dynamic node) {
    if (node is List) return const SizedBox.shrink();
    final m = node as Map<String, dynamic>;
    if (m.containsKey('items')) return _group(path, m);
    if (m.containsKey('label')) return _field(path, m);
    return FormSection(
      title: _sectionTitles[key] ?? key,
      children: [for (final e in m.entries) _node('$path/${e.key}', e.key, e.value)],
    );
  }

  Widget _field(String path, Map<String, dynamic> f) {
    final label = capitalizeTr(f['label'] as String);
    final isLocationField = path == _ilPath || path == _ilcePath || path == _mahallePath;

    if (f.containsKey('options') || isLocationField) {
      final o = _optionsForField(path, f);
      final currentVal = values[path] as String?;
      // match case-insensitively (e.g. 'eskişehir' vs 'ESKİŞEHİR')
      String? resolvedVal;
      if (currentVal != null) {
        for (final item in o) {
          if (_norm(item) == _norm(currentVal)) resolvedVal = item;
        }
      }
      if (resolvedVal != null) values[path] = resolvedVal;

      String display(String v) => isLocationField ? titleCaseTr(v) : capitalizeTr(v);

      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          key: _dropdownKey(path),
          initialValue: resolvedVal,
          isExpanded: true,
          decoration: InputDecoration(labelText: label),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('—')),
            for (final v in o) DropdownMenuItem<String>(value: v, child: Text(display(v))),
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

    if (f['type'] == 'number') {
      final money = f['format'] == 'money';
      return Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            for (final side in ['min', 'max']) ...[
              if (side == 'max') const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  decoration: InputDecoration(
                    labelText: '$label ${side == 'min' ? '(en az)' : '(en çok)'}',
                    suffixText: money ? '₺' : null,
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: money
                      ? [MoneyInputFormatter()]
                      : [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (v) => values['$path/$side'] = v,
                ),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => values[path] = v,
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
                label: Text(capitalizeTr(item)),
                selected: values['$path/$item'] == true,
                onSelected: (v) => setState(() => values['$path/$item'] = v),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _kindPicker() => FormSection(
        title: 'ne arıyorsunuz?',
        children: [
          SegmentedButton<String>(
            emptySelectionAllowed: true,
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: 'satici',
                icon: Icon(Icons.storefront),
                label: Text('Satıcı ilanları'),
              ),
              ButtonSegment(
                value: 'alici',
                icon: Icon(Icons.person_search),
                label: Text('Alıcılar'),
              ),
            ],
            selected: {?_kind},
            onSelectionChanged: (s) => setState(() => _kind = s.isEmpty ? null : s.first),
          ),
          if (_kind == null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                'Aramaya başlamak için önce alıcı veya satıcı seçin.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 8),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final ready = ilan != null && locations != null;
    return Scaffold(
      appBar: AppBar(title: const Text('İlan ara')),
      floatingActionButton: ready && _kind != null
          ? FloatingActionButton.extended(
              onPressed: _search,
              icon: const Icon(Icons.search),
              label: const Text('Ara'),
            )
          : null,
      body: !ready
          ? const Center(child: CircularProgressIndicator())
          : FormPage(
              children: [
                _kindPicker(),
                if (_kind != null)
                  for (final e in ilan!.entries) _node('ilan/${e.key}', e.key, e.value),
              ],
            ),
    );
  }
}
