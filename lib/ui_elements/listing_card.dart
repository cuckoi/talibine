import 'package:flutter/material.dart';
import 'package:estateapp/ui_elements/listing_detail.dart';

class ListingCard extends StatefulWidget {
  const ListingCard({super.key, required this.listing, this.onSold, this.onEdit});
    final Map<String, dynamic> listing;
    final Future<void> Function()? onSold;
    final VoidCallback? onEdit;

  @override
  State<ListingCard> createState() => _ListingCardState();
}

class _ListingCardState extends State<ListingCard> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final images = (l['images'] as List? ?? []).cast<String>();
    final location = [l['ilce'], l['mahalle'], l['il']]
        .where((v) => v != null && v != '')
        .join(', ');
    final kind = [l['kategori'], l['islem']].where((v) => v != null).join(' · ');
    final text = Theme.of(context).textTheme;
  Future<void> _confirmSold() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mark as sold?'),
        content: const Text('The listing will no longer appear in search.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sold')),
        ],
      ),
    );
    if (ok == true) await widget.onSold!();
  }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ListingDetail(listing: l)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: images.isEmpty
                  ? const ColoredBox(
                      color: Colors.black12,
                      child: Center(child: Icon(Icons.image_not_supported)),
                    )
                  : Image.network(images[_selected], fit: BoxFit.cover, width: double.infinity),
            ),
            if (images.length > 1)
              SizedBox(
                height: 64,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.all(8),
                  itemCount: images.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => GestureDetector(
                    onTap: () => setState(() => _selected = i),
                    child: Opacity(
                      opacity: i == _selected ? 1 : .6,
                      child: Image.network(images[i], width: 64, height: 48, fit: BoxFit.cover),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${l['fiyat'] ?? '-'} ₺', style: text.titleLarge),
                  if (location.isNotEmpty) Text(location),
                  if (kind.isNotEmpty) Text(kind, style: text.bodySmall),
                  Text('Published by ${l['published_by']}', style: text.bodySmall),
                if (widget.onEdit != null || widget.onSold != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (widget.onEdit != null)
                        TextButton.icon(
                          onPressed: widget.onEdit,
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Düzenle'),
                        ),
                      if (widget.onSold != null)
                        TextButton.icon(
                          onPressed: _confirmSold,
                          icon: const Icon(Icons.sell_outlined),
                          label: const Text('Satıldı'),
                        ),
                    ],
                  ),               
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
