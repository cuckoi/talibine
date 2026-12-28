import 'package:estateapp/ui_elements/listing_detail.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';

class ListingCard extends StatefulWidget {
  const ListingCard({
    super.key,
    required this.listing,
    this.kind = 'satici',
    this.onSold,
    this.onArchive,
    this.onDelete,
    this.onEdit,
  });
  final Future<void> Function()? onSold;
  final Future<void> Function()? onArchive;
  final Future<void> Function()? onDelete;
  final Map<String, dynamic> listing;
  final String kind; // 'satici' | 'alici'
  final VoidCallback? onEdit;

  @override
  State<ListingCard> createState() => _ListingCardState();
}

String _price(String kind, Map<String, dynamic> l) {
  if (kind != 'alici') return formatMoney(l['fiyat']);
  final min = l['fiyat_min'], max = l['fiyat_max'];
  if (min == null && max == null) return '-';
  if (min == null) return '${formatMoney(max)}\'ye kadar';
  if (max == null) return '${formatMoney(min)} ve üzeri';
  return '${formatMoney(min)} – ${formatMoney(max)}';
}

class _ListingCardState extends State<ListingCard> {
  int _selected = 0;
  Future<void> _confirm(String title, String body, String action, Future<void> Function() run) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    if (ok == true) await run();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.listing;
    final images = (l['images'] as List? ?? []).cast<String>();
    final location = [l['ilce'], l['mahalle'], l['il']]
        .where((v) => v != null && v != '')
        .join(', ');
    final kind = [l['kategori'], l['islem'], l['oda_sayisi']]
        .where((v) => v != null && v != '')
        .join(' · ');
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final updated = updatedStamp(l['inserted_at'], l['updated_at']);
    final showImages = widget.kind == 'satici' || images.isNotEmpty;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ListingDetail(listing: l, kind: widget.kind)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showImages)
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
                  Text(_price(widget.kind, l), style: text.titleLarge),
                  if (location.isNotEmpty) Text(location),
                  if (kind.isNotEmpty) Text(kind, style: muted),
                  const SizedBox(height: 6),
                  Text(addedStamp(l['published_by'], l['inserted_at']), style: muted),
                  if (updated != null) Text(updated, style: muted),
                  if (widget.onEdit != null || widget.onSold != null)
                    if (widget.onEdit != null)
                      Align(
                        alignment: Alignment.bottomRight,
                        child: Wrap(
                          alignment: WrapAlignment.end,
                          children: [
                            TextButton.icon(
                              onPressed: widget.onEdit,
                              label: const Text('Düzenle'),
                            ),
                            if (widget.onSold != null)
                              TextButton.icon(
                                onPressed: () => _confirm(
                                  widget.kind == 'alici' ? 'Alıcı kapatılsın mı?' : 'Satıldı olarak işaretlensin mi?',
                                  'İlan artık aramalarda görünmeyecek.',
                                  widget.kind == 'alici' ? 'Kapat' : 'Satıldı',
                                  widget.onSold!,
                                ),
                                label: Text(widget.kind == 'alici' ? 'Kapat' : 'Satıldı'),
                              ),
                            if (widget.onArchive != null)
                              TextButton.icon(
                                onPressed: () => _confirm(
                                  'İlan arşivlensin mi?',
                                  'İlan artık aramalarda görünmeyecek.',
                                  'Arşivle',
                                  widget.onArchive!,
                                ),
                                label: const Text('Arşivle'),
                              ),
                            if (widget.onDelete != null)
                              TextButton.icon(
                                onPressed: () => _confirm(
                                  'İlan silinsin mi?',
                                  'İlan silinecek ve arşive taşınacak.',
                                  'Sil',
                                  widget.onDelete!,
                                ),
                                label: const Text('Sil'),
                              ),
                          ],
                        ),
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
