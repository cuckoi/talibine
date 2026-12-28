import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/estate_form.dart';
import 'package:estateapp/ui_elements/listing_card.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class ListingsList extends StatefulWidget {
  const ListingsList({
    super.key,
    required this.kind,
    this.filters = const {},
    this.title,
  });
  final String kind; // 'satici' | 'alici'
  final Map<String, dynamic> filters;
  final String? title;

  @override
  State<ListingsList> createState() => _ListingsListState();
}

class _ListingsListState extends State<ListingsList> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  bool _grid = false;

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await http.post(
      Uri.parse(Constants.search),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'kind': widget.kind, ...widget.filters}),
    );
    if (res.statusCode != 200) throw Exception('Hata (${res.statusCode})');
    return ((jsonDecode(res.body) as Map)['results'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> _close(Map<String, dynamic> l, String action) async {
    final username = context.read<AuthProvider>().username;
    final res = await http.post(
      Uri.parse('${Constants.listings}${widget.kind}/${l['id']}/$action'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': username}),
    );
    if (!mounted) return;
    if (res.statusCode == 200) {
      setState(() => _future = _load());
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata! (${res.statusCode})')),
      );
    }
  }

  void _edit(Map<String, dynamic> l) {
    Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => EstateForm(listing: l, section: widget.kind)),
    ).then((saved) {
      if (saved == true && mounted) setState(() => _future = _load());
    });
  }

  @override
  Widget build(BuildContext context) {
    final defaultTitle = widget.kind == 'satici' ? 'Satılık / kiralık ilanlar' : 'Alıcılar';
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title ?? defaultTitle),
        actions: [
          IconButton(
            tooltip: _grid ? 'Liste' : 'Izgara',
            icon: Icon(_grid ? Icons.view_agenda_outlined : Icons.grid_view_outlined),
            onPressed: () => setState(() => _grid = !_grid),
          ),
        ],
      ),
      body: _body(),
    );
  }

  Widget _body() {
    final username = context.watch<AuthProvider>().username;
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        if (snap.hasError) return Center(child: Text('${snap.error}'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final items = snap.data!;
        if (items.isEmpty) return const Center(child: Text('Sonuç bulunamadı'));
        Widget card(Map<String, dynamic> l) {
          final isMine = username != null && l['published_by'] == username;
          return ListingCard(
            listing: l,
            kind: widget.kind,
            onSold: isMine ? () => _close(l, 'sold') : null,
            onArchive: isMine ? () => _close(l, 'archive') : null,
            onDelete: isMine ? () => _close(l, 'remove') : null,
            onEdit: isMine ? () => _edit(l) : null,
          );
        }

        return RefreshIndicator(
          onRefresh: () async {
            setState(() => _future = _load());
            await _future;
          },
          child: _grid
              ? LayoutBuilder(builder: (ctx, c) {
                  // Target ~360px per cell; narrow phones fall back to a
                  // single column so the ListingCard (image + content +
                  // action buttons) doesn't overflow its cell.
                  const spacing = 16.0;
                  const targetWidth = 360.0;
                  final usable = c.maxWidth - spacing * 2;
                  final cross = (usable / targetWidth).floor().clamp(1, 4);
                  final cellWidth = (usable - spacing * (cross - 1)) / cross;
                  // Height budget: 16/9 image + ~260px for price, location,
                  // kind, stamps and any action buttons.
                  final cellHeight = cellWidth * 9 / 16 + 260;
                  return GridView.builder(
                    padding: const EdgeInsets.all(spacing),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cross,
                      mainAxisSpacing: spacing,
                      crossAxisSpacing: spacing,
                      childAspectRatio: cellWidth / cellHeight,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) => card(items[i]),
                  );
                })
              : Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 16),
                      itemBuilder: (_, i) => card(items[i]),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
