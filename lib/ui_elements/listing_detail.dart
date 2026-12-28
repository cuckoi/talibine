import 'dart:convert';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ListingDetail extends StatefulWidget {
  const ListingDetail({super.key, required this.listing, this.kind = 'satici'});
  final Map<String, dynamic> listing;
  final String kind; // 'satici' | 'alici'

  @override
  State<ListingDetail> createState() => _ListingDetailState();
}

String _titlePrice(String kind, Map<String, dynamic> l) {
  if (kind != 'alici') return formatMoney(l['fiyat']);
  final min = l['fiyat_min'], max = l['fiyat_max'];
  if (min == null && max == null) return '-';
  if (min == null) return '${formatMoney(max)}\'ye kadar';
  if (max == null) return '${formatMoney(min)} ve üzeri';
  return '${formatMoney(min)} – ${formatMoney(max)}';
}

class _ListingDetailState extends State<ListingDetail> {
  int _page = 0;
  Map<String, dynamic>? _schema; // full estate.json

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/estate.json').then((s) {
      if (mounted) setState(() => _schema = jsonDecode(s) as Map<String, dynamic>);
    });
  }

  String _show(Map f, dynamic v) {
    if (v is bool) return v ? 'Evet' : 'Hayır';
    if (f['format'] == 'money') return formatMoney(v);
    return '$v';
  }

  bool _filled(dynamic v) => v != null && v != '' && !(v is List && v.isEmpty);

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 140,
              child: Text(
                capitalizeTr(k),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
            Expanded(child: Text(v)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final images = (l['images'] as List? ?? []).cast<String>();
    final ilan = _schema?['satici']?['ilan'] as Map?;
    final detay = (ilan?['detay'] as Map?) ?? {};
    final ek = (ilan?['ek_detay'] as Map?) ?? {};
    final contactKey = '${widget.kind}_detay';
    final contact = (_schema?[widget.kind]?[contactKey] as Map?) ?? {};
    final ekVals = (l['ek_detay'] as Map?) ?? {};
    final contactVals = (l[contactKey] as Map?) ?? {};
    final updated = updatedStamp(l['inserted_at'], l['updated_at']);

    return Scaffold(
      appBar: AppBar(title: Text(_titlePrice(widget.kind, l))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            children: [
              if (images.isNotEmpty || widget.kind == 'satici')
                AspectRatio(
                  aspectRatio: 4 / 3,
                  child: images.isEmpty
                      ? const ColoredBox(
                          color: Colors.black12,
                          child: Center(child: Icon(Icons.image_not_supported, size: 48)),
                        )
                      : Stack(
                          children: [
                            PageView.builder(
                              itemCount: images.length,
                              onPageChanged: (i) => setState(() => _page = i),
                              itemBuilder: (_, i) => InteractiveViewer(
                                child: Image.network(images[i], fit: BoxFit.cover),
                              ),
                            ),
                            if (images.length > 1)
                              Positioned(
                                right: 12,
                                bottom: 12,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  color: Colors.black54,
                                  child: Text(
                                    '${_page + 1}/${images.length}',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                ),
                              ),
                          ],
                        ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FormSection(
                      title: 'ilan detayı',
                      children: [
                        if (widget.kind == 'alici' &&
                            (_filled(l['fiyat_min']) || _filled(l['fiyat_max'])))
                          _row('bütçe', _titlePrice(widget.kind, l)),
                        for (final e in detay.entries)
                          if (e.value is Map &&
                              (e.value as Map).containsKey('label') &&
                              e.key != 'fiyat' &&
                              _filled(l[e.key]))
                            _row(e.value['label'], _show(e.value as Map, l[e.key])),
                        if (widget.kind == 'satici' && _filled(l['fiyat']))
                          _row('fiyat', _show(detay['fiyat'] as Map? ?? {}, l['fiyat'])),
                        const SizedBox(height: 8),
                      ],
                    ),
                    if (ek.keys.any((k) => _filled(ekVals[k])))
                      FormSection(
                        title: 'ek özellikler',
                        children: [
                          for (final e in ek.entries)
                            if (_filled(ekVals[e.key])) ...[
                              SectionHeader(e.value['label'], level: 2),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final v in ekVals[e.key] as List) Chip(label: Text(capitalizeTr('$v'))),
                                ],
                              ),
                            ],
                          const SizedBox(height: 8),
                        ],
                      ),
                    if (contact.keys.any((k) => _filled(contactVals[k])))
                      FormSection(
                        title: widget.kind == 'alici' ? 'alıcı' : 'satıcı',
                        children: [
                          for (final e in contact.entries)
                            if (_filled(contactVals[e.key]))
                              _row(e.value['label'], '${contactVals[e.key]}'),
                          const SizedBox(height: 8),
                        ],
                      ),
                    FormSection(
                      title: 'ilan sahibi',
                      children: [
                        _row('yayınlayan', '${l['published_by'] ?? '-'}'),
                        Text(addedStamp(l['published_by'], l['inserted_at'])),
                        if (updated != null) Text(updated),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
