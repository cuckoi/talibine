import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/providers/notification_service.dart';
import 'package:estateapp/screens/forms.dart';
import 'package:estateapp/screens/notifications.dart';
import 'package:estateapp/ui_elements/estate_form.dart';
import 'package:estateapp/ui_elements/expertise.dart';
import 'package:estateapp/ui_elements/search_form.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class Home extends StatelessWidget {
  const Home({super.key});
  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationService>().unread;
    final username = context.watch<AuthProvider>().username;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Talibine'),
        actions: [
          IconButton(
            tooltip: 'Bildirimler',
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
            onPressed: () {
              context.read<NotificationService>().markAllRead();
              _open(context, const NotificationsPage());
            },
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (username != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Text(
                    'Hoş geldin, $username',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: [
                  _Option(
                    icon: Icons.add_home_work,
                    label: 'İlan ver',
                    onTap: () => _open(context, const EstateForm()),
                  ),
                  _Option(
                    icon: Icons.person_add_alt,
                    label: 'Alıcı ekle',
                    onTap: () => _open(context, const EstateForm(section: 'alici')),
                  ),
                  _Option(
                    icon: Icons.search,
                    label: 'Ara',
                    onTap: () => _open(context, const SearchForm()),
                  ),
                  _Option(
                    icon: Icons.calculate,
                    label: 'Ekspertiz',
                    onTap: () => _open(context, const Expertise()),
                  ),
                  _Option(
                    icon: Icons.assignment,
                    label: 'Talep formları',
                    onTap: () => _open(context, const FormsPage()),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 160,
      height: 140,
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 28,
                backgroundColor: scheme.primaryContainer,
                child: Icon(icon, size: 30, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 12),
              Text(label, style: Theme.of(context).textTheme.titleSmall),
            ],
          ),
        ),
      ),
    );
  }
}
