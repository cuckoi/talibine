import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:flutter/services.dart';

class ListingDetail extends StatefulWidget {
  const ListingDetail({super.key, required this.listing});
  final Map<String, dynamic> listing;

  @override
  State<ListingDetail> createState() => _ListingDetailState();
}

class _ListingDetailState extends State<ListingDetail> {
  int _page = 0;
  Map<String, dynamic>? _schema;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/estate.json').then((s) {
      if (mounted) setState(() => _schema = jsonDecode(s)['satici']);
    });
  }
  static const _hidden = {
    'id', 'images', 'ek_detay', 'satici_detay', 'published_by', 'sold_by',
    'inserted_at', 'updated_at',
  };

  String _show(dynamic v) => v is bool ? (v ? 'Evet' : 'Hayır') : '$v';
  bool _filled(dynamic v) => v != null && v != '' && !(v is List && v.isEmpty);

  Widget _row(String k, dynamic v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 140, child: Text(k, style: Theme.of(context).textTheme.bodySmall)),
            Expanded(child: Text(_show(v))),
          ],
        ),
      );

  Widget _title(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 8),
        child: Text(t, style: Theme.of(context).textTheme.titleMedium),
      );

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final images = (l['images'] as List? ?? []).cast<String>();
    final specs = l.entries.where((e) => !_hidden.contains(e.key) && _filled(e.value));
    final detay = (_schema?['ilan']?['detay'] as Map?) ?? {};
    final ek = (_schema?['ilan']?['ek_detay'] as Map?) ?? {};
    final contact = (_schema?['satici_detay'] as Map?) ?? {};
    final ekVals = (l['ek_detay'] as Map?) ?? {};
    final contactVals = (l['satici_detay'] as Map?) ?? {};
    return Scaffold(
      appBar: AppBar(title: Text('${l['fiyat'] ?? '-'} ₺')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            children: [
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final e in detay.entries)
                      if (e.value is Map && (e.value as Map).containsKey('label') && _filled(l[e.key]))
                        _row(e.value['label'], l[e.key]),
                    for (final e in ek.entries)
                      if (_filled(ekVals[e.key])) ...[
                        _title(e.value['label']),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [for (final v in ekVals[e.key] as List) Chip(label: Text('$v'))],
                        ),
                      ],
                    if (contact.keys.any((k) => _filled(contactVals[k]))) _title('Satıcı'),
                    for (final e in contact.entries)
                      if (_filled(contactVals[e.key])) _row(e.value['label'], contactVals[e.key]),
                    _title('İlan sahibi'),
                    _row('yayınlayan', l['published_by']),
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
