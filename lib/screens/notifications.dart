import 'package:estateapp/providers/notification_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:estateapp/utils/open_listing.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final items = context.watch<NotificationService>().items;
    return Scaffold(
      appBar: AppBar(title: const Text('Bildirimler')),
      body: items.isEmpty
          ? const Center(child: Text('Yeni bildirim yok'))
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final n = items[i];
                final isReminder = n['kind'] == 'reminder';
                final shownKind = n['listing_kind'] ?? n['kind'];
                return ListTile(
                  onTap: () => openListing(n),
                  leading: Icon(isReminder
                      ? Icons.alarm
                      : shownKind == 'alici'
                          ? Icons.person_search
                          : Icons.home_work),
                  title: Text('${n['title'] ?? 'Yeni ilan'}'),
                  subtitle: Text(
                    [if ((n['body'] ?? '') != '') '${n['body']}', NotificationService.stamp(n)]
                        .join('\n'),
                  ),
                );
              },
            ),
    );
  }
}
