import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:estateapp/ui_elements/reminder_dialog.dart';
import 'package:estateapp/utils/format.dart';
import 'package:estateapp/utils/image_upload.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

/// "Projeler": one submission creates many SellerListings.
///
/// Flow tree:
///   kategori: [konut, ticari, konut-ticari]
///     -> alt tipler:
///         konut:         [müstakil, site, apt]
///         ticari:        [dükkan, ofis, dükkan-ofis]
///         konut-ticari:  union of the two
///   units: [ {oda_sayisi, m2, is_dubleks, amount, fiyat}, ... ] (repeatable)
///   finally: bitiş tarihi + krediye uygun
class ProjectsForm extends StatefulWidget {
  const ProjectsForm({super.key});

  @override
  State<ProjectsForm> createState() => _ProjectsFormState();
}

class _ProjectsFormState extends State<ProjectsForm> {
  static const _odaOptions = [
    '1+0', '1+1', '2+1', '3+1', '4+1', '4+2',
    '5+1', '5+2', '6+1', '6+2', '7+1', '7+2', '7+3', '8+1', '8+2', '8+3',
  ];
  static const _konut = ['konut'];
  static const _ticari = ['iş yeri'];
  static const _konutSub = ['müstakil', 'site', 'apartman dairesi'];
  static const _ticariSub = ['dükkan', 'ofis', 'dükkan / ofis'];

  Map<String, dynamic>? locations;
  String? _topKategori; // 'konut' | 'ticari' | 'konut-ticari'
  final Set<String> _altTipler = {};
  final _title = TextEditingController();
  String _il = 'eskişehir';
  String? _ilce;
  String? _mahalle;
  final List<_Unit> _units = [_Unit()];
  DateTime? _bitisTarihi;
  bool _krediyeUygun = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/addr.json').then((s) {
      if (mounted) setState(() => locations = jsonDecode(s) as Map<String, dynamic>);
    });
  }

  @override
  void dispose() {
    _title.dispose();
    for (final u in _units) {
      u.dispose();
    }
    super.dispose();
  }

  String _norm(String s) =>
      s.trim().replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  Map<String, dynamic>? _ilcelerFor(String il) {
    if (locations == null) return null;
    final target = _norm(il);
    for (final k in locations!.keys) {
      if (_norm(k) == target) {
        final v = locations![k];
        return v is Map<String, dynamic> ? v : null;
      }
    }
    return null;
  }

  List<String> _ilOptions() =>
      locations == null ? ['eskişehir'] : sortedTr(locations!.keys);

  List<String> _ilceOptions() {
    final keys = _ilcelerFor(_il)?.keys;
    return keys == null ? const [] : sortedTr(keys);
  }

  List<String> _mahalleOptions() {
    final ilceler = _ilcelerFor(_il);
    if (ilceler == null || _ilce == null) return const [];
    final target = _norm(_ilce!);
    for (final e in ilceler.entries) {
      if (_norm(e.key) == target && e.value is List) {
        return sortedTr((e.value as List).cast<String>());
      }
    }
    return const [];
  }

  List<String> _altTipOptions() {
    switch (_topKategori) {
      case 'konut':
        return _konutSub;
      case 'ticari':
        return _ticariSub;
      case 'konut-ticari':
        return [..._konutSub, ..._ticariSub];
      default:
        return const [];
    }
  }

  List<String> _kategoriler() {
    return switch (_topKategori) {
      'konut' => _konut,
      'ticari' => _ticari,
      'konut-ticari' => [..._konut, ..._ticari],
      _ => const [],
    };
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _bitisTarihi ?? DateTime(now.year + 1, now.month, now.day),
      firstDate: now,
      lastDate: DateTime(now.year + 20),
      helpText: 'Bitiş tarihi',
    );
    if (picked != null) setState(() => _bitisTarihi = picked);
  }

  bool get _canSubmit =>
      _topKategori != null &&
      _altTipler.isNotEmpty &&
      _units.any((u) => u.hasAnyInput);

  Future<void> _submit() async {
    final username = context.read<AuthProvider>().username;
    final units = [
      for (final u in _units)
        if (u.hasAnyInput)
          {
            'kategori': _unitKategori(u.altTip),
            'alt_tip': u.altTip ?? _altTipler.first,
            'oda_sayisi': u.odaSayisi,
            'm2': int.tryParse(u.m2.text.trim()),
            'is_dubleks': u.isDubleks,
            'amount': int.tryParse(u.amount.text.trim()) ?? 1,
            'fiyat': parseMoney(u.fiyat.text),
            'images': u.images,
          }..removeWhere((_, v) => v == null || v == '' || (v is List && v.isEmpty)),
    ];
    final body = jsonEncode({
      'username': username,
      'project': {
        if (_title.text.trim().isNotEmpty) 'title': _title.text.trim(),
        'kategoriler': _kategoriler(),
        'alt_tipler': _altTipler.toList(),
        'il': _il,
        if (_ilce != null) 'ilce': _ilce,
        if (_mahalle != null) 'mahalle': _mahalle,
        if (_bitisTarihi != null)
          'bitis_tarihi':
              '${_bitisTarihi!.year}-${_bitisTarihi!.month.toString().padLeft(2, '0')}-${_bitisTarihi!.day.toString().padLeft(2, '0')}',
        'krediye_uygun': _krediyeUygun,
        'units': units,
      },
    });
    setState(() => _saving = true);
    http.Response? res;
    try {
      res = await http.post(
        Uri.parse(Constants.projects),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );
    } catch (_) {
      res = null;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    final ok = res != null && res.statusCode == 201;
    final msg = ok
        ? 'Proje kaydedildi'
        : res == null
            ? 'Bağlantı hatası'
            : 'Hata (${res.statusCode}): ${res.body}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    if (!ok) return;
    final projectId = _projectIdFrom(res.body);
    setState(() {
      _title.clear();
      _topKategori = null;
      _altTipler.clear();
      _ilce = null;
      _mahalle = null;
      for (final u in _units) {
        u.dispose();
      }
      _units
        ..clear()
        ..add(_Unit());
      _bitisTarihi = null;
      _krediyeUygun = false;
    });
    if (projectId != null && username != null) {
      await showReminderDialog(
        context,
        username: username,
        listingKind: 'proje',
        listingId: projectId,
      );
    }
  }

  int? _projectIdFrom(String body) {
    try {
      final j = jsonDecode(body);
      final p = (j is Map ? j['project'] : null);
      if (p is Map && p['id'] is num) return (p['id'] as num).toInt();
    } catch (_) {}
    return null;
  }

  // konut-ticari projects still need each listing row tagged konut or ticari;
  // infer from the alt tip the user picked for the unit.
  String _unitKategori(String? altTip) {
    if (altTip != null && _ticariSub.contains(altTip)) return 'iş yeri';
    return 'konut';
  }

  @override
  Widget build(BuildContext context) {
    if (locations == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Yeni proje')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving || !_canSubmit ? null : _submit,
        icon: _saving
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.check),
        label: const Text('Kaydet'),
      ),
      body: FormPage(
        children: [
          FormSection(
            title: 'proje',
            children: [
              TextField(
                controller: _title,
                decoration: const InputDecoration(labelText: 'Proje adı (isteğe bağlı)'),
              ),
              fieldGap,
              _kategoriPicker(),
              if (_topKategori != null) ...[
                fieldGap,
                _altTipPicker(),
              ],
            ],
          ),
          FormSection(
            title: 'konum',
            children: [
              _locationDropdown('İl', _il, _ilOptions(), (v) {
                if (v == null) return;
                setState(() {
                  _il = v;
                  _ilce = null;
                  _mahalle = null;
                });
              }),
              fieldGap,
              _locationDropdown('İlçe', _ilce, _ilceOptions(), (v) {
                setState(() {
                  _ilce = v;
                  _mahalle = null;
                });
              }),
              fieldGap,
              _locationDropdown('Mahalle', _mahalle, _mahalleOptions(),
                  (v) => setState(() => _mahalle = v)),
            ],
          ),
          FormSection(
            title: 'birimler',
            children: [
              for (var i = 0; i < _units.length; i++) ...[
                _unitTile(i),
                fieldGap,
              ],
              OutlinedButton.icon(
                onPressed: () => setState(() => _units.add(_Unit())),
                icon: const Icon(Icons.add),
                label: const Text('Birim ekle'),
              ),
            ],
          ),
          FormSection(
            title: 'teslim',
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bitiş tarihi'),
                subtitle: Text(_bitisTarihi == null
                    ? 'Seçilmedi'
                    : '${_bitisTarihi!.day.toString().padLeft(2, '0')}.${_bitisTarihi!.month.toString().padLeft(2, '0')}.${_bitisTarihi!.year}'),
                trailing: const Icon(Icons.event),
                onTap: _pickDate,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Krediye uygun'),
                value: _krediyeUygun,
                onChanged: (v) => setState(() => _krediyeUygun = v),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _kategoriPicker() => DropdownButtonFormField<String>(
        initialValue: _topKategori,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Kategori'),
        items: const [
          DropdownMenuItem(value: 'konut', child: Text('Konut')),
          DropdownMenuItem(value: 'ticari', child: Text('Ticari')),
          DropdownMenuItem(value: 'konut-ticari', child: Text('Konut / Ticari')),
        ],
        onChanged: (v) => setState(() {
          _topKategori = v;
          _altTipler.clear();
          for (final u in _units) {
            u.altTip = null;
          }
        }),
      );

  Widget _altTipPicker() => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final t in _altTipOptions())
            FilterChip(
              label: Text(capitalizeTr(t)),
              selected: _altTipler.contains(t),
              onSelected: (v) => setState(() {
                v ? _altTipler.add(t) : _altTipler.remove(t);
              }),
            ),
        ],
      );

  Widget _locationDropdown(
      String label, String? value, List<String> options, ValueChanged<String?> onChanged) {
    String? resolved;
    if (value != null) {
      for (final o in options) {
        if (_norm(o) == _norm(value)) resolved = o;
      }
    }
    return DropdownButtonFormField<String>(
      key: ValueKey('$label-${options.length}-$value'),
      initialValue: resolved,
      isExpanded: true,
      decoration: InputDecoration(labelText: label),
      items: [
        for (final o in options)
          DropdownMenuItem(value: o, child: Text(titleCaseTr(o))),
      ],
      onChanged: options.isEmpty ? null : onChanged,
    );
  }

  Widget _unitTile(int i) {
    final u = _units[i];
    final altTips = _altTipOptions().where(_altTipler.contains).toList();
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text('Birim ${i + 1}', style: Theme.of(context).textTheme.titleSmall)),
                if (_units.length > 1)
                  IconButton(
                    tooltip: 'Birimi kaldır',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() {
                      _units.removeAt(i).dispose();
                    }),
                  ),
              ],
            ),
            if (altTips.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                key: ValueKey('alt-$i-${altTips.join(",")}'),
                initialValue: altTips.contains(u.altTip) ? u.altTip : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Alt tip'),
                items: [
                  for (final t in altTips)
                    DropdownMenuItem(value: t, child: Text(capitalizeTr(t))),
                ],
                onChanged: (v) => setState(() => u.altTip = v),
              ),
              fieldGap,
            ],
            DropdownButtonFormField<String>(
              key: ValueKey('oda-$i-${u.odaSayisi ?? ""}'),
              initialValue: u.odaSayisi,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Oda sayısı'),
              items: [
                for (final o in _odaOptions) DropdownMenuItem(value: o, child: Text(o)),
              ],
              onChanged: (v) => setState(() => u.odaSayisi = v),
            ),
            fieldGap,
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: u.m2,
                    decoration: const InputDecoration(labelText: 'm²'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: u.amount,
                    decoration: const InputDecoration(labelText: 'Adet'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
              ],
            ),
            fieldGap,
            TextField(
              controller: u.fiyat,
              decoration: const InputDecoration(labelText: 'Fiyat', suffixText: '₺'),
              keyboardType: TextInputType.number,
              inputFormatters: [MoneyInputFormatter()],
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dubleks'),
              value: u.isDubleks,
              onChanged: (v) => setState(() => u.isDubleks = v),
            ),
            fieldGap,
            const SectionHeader('resimler', level: 2),
            ImagePickerStrip(
              images: u.images,
              onAdd: () async {
                final urls = await pickAndUploadImages(context);
                if (!mounted || urls.isEmpty) return;
                setState(() => u.images.addAll(urls));
              },
              onRemove: (url) => setState(() => u.images.remove(url)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Unit {
  String? odaSayisi;
  final m2 = TextEditingController();
  final amount = TextEditingController(text: '1');
  final fiyat = TextEditingController();
  bool isDubleks = false;
  String? altTip;
  final List<String> images = [];

  bool get hasAnyInput =>
      odaSayisi != null ||
      m2.text.trim().isNotEmpty ||
      fiyat.text.trim().isNotEmpty ||
      altTip != null ||
      images.isNotEmpty;

  void dispose() {
    m2.dispose();
    amount.dispose();
    fiyat.dispose();
  }
}
