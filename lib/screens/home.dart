import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/providers/notification_service.dart';
import 'package:estateapp/screens/forms.dart';
import 'package:estateapp/screens/notifications.dart';
import 'package:estateapp/screens/projects.dart';
import 'package:estateapp/ui_elements/estate_form.dart';
import 'package:estateapp/ui_elements/expertise.dart';
import 'package:estateapp/ui_elements/listing_card.dart';
import 'package:estateapp/ui_elements/search_form.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  static final List<_Section> _sections = [
    _Section('ilan', 'İlan ver', Icons.add_home_work, (_) => const EstateForm()),
    _Section('alici', 'Alıcı ekle', Icons.person_add_alt,
        (_) => const EstateForm(section: 'alici')),
    _Section('proje', 'Proje ekle', Icons.domain_add, (_) => const ProjectsForm()),
    _Section('ara', 'Ara', Icons.search, (_) => const SearchForm()),
    _Section('ekspertiz', 'Ekspertiz', Icons.calculate, (_) => const Expertise()),
    _Section('form', 'Talep formları', Icons.assignment, (_) => const FormsPage()),
  ];

  _Section _current = _sections.first;

  void _open(_Section s) {
    Navigator.push(context, MaterialPageRoute(builder: s.build));
  }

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
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationsPage()),
              );
            },
          ),
          IconButton(
            tooltip: 'Çıkış yap',
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(() {}),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (username != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  'Hoş geldin, $username',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<_Section>(
                        initialValue: _current,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Bölüm'),
                        items: [
                          for (final s in _sections)
                            DropdownMenuItem(
                              value: s,
                              child: Row(
                                children: [
                                  Icon(s.icon, size: 18),
                                  const SizedBox(width: 8),
                                  Text(s.label),
                                ],
                              ),
                            ),
                        ],
                        // onChanged: (s) => setState(() => _current = s ?? _current),
                        onChanged: (s) => _open(s!),

                      ),
                    ),
                    const SizedBox(width: 8),
                   // FilledButton(
                   //   style: FilledButton.styleFrom(
                   //     minimumSize: const Size(72, 48),
                   //   ),
                   //   onPressed: () => _open(_current),
                   //   child: const Text('Aç'),
                   // ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (username != null)
              _MyListings(username: username, onChanged: () => setState(() {})),
          ],
        ),
      ),
    );
  }
}

class _Section {
  const _Section(this.id, this.label, this.icon, this.build);
  final String id;
  final String label;
  final IconData icon;
  final Widget Function(BuildContext) build;
}

class _MyListings extends StatefulWidget {
  const _MyListings({required this.username, required this.onChanged});
  final String username;
  final VoidCallback onChanged;

  @override
  State<_MyListings> createState() => _MyListingsState();
}

class _MyListingsState extends State<_MyListings> {
  late Future<List<Map<String, dynamic>>> _future = _load();
  String _kind = 'satici';

  Future<List<Map<String, dynamic>>> _load() async {
    final res = await http.post(
      Uri.parse(Constants.search),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'kind': _kind, 'published_by': widget.username}),
    );
    if (res.statusCode != 200) throw Exception('Hata (${res.statusCode})');
    return ((jsonDecode(res.body) as Map)['results'] as List).cast<Map<String, dynamic>>();
  }

  void _reload() => setState(() => _future = _load());

  Future<void> _close(Map<String, dynamic> l, String action) async {
    final res = await http.post(
      Uri.parse('${Constants.listings}$_kind/${l['id']}/$action'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': widget.username}),
    );
    if (!mounted) return;
    if (res.statusCode == 200) {
      _reload();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata (${res.statusCode})')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'İlanlarım',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'satici', label: Text('Satıcı')),
                ButtonSegment(value: 'alici', label: Text('Alıcı')),
              ],
              selected: {_kind},
              onSelectionChanged: (s) {
                setState(() {
                  _kind = s.first;
                  _future = _load();
                });
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        FutureBuilder(
          future: _future,
          builder: (context, snap) {
            if (snap.hasError) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('${snap.error}'),
              );
            }
            if (!snap.hasData) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            final items = snap.data!;
            if (items.isEmpty) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Text('Henüz ilan eklemediniz.'),
              );
            }
            return Column(
              children: [
                for (final l in items)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ListingCard(
                      listing: l,
                      kind: _kind,
                      onSold: () => _close(l, 'sold'),
                      onArchive: () => _close(l, 'archive'),
                      onDelete: () => _close(l, 'remove'),
                      onEdit: () async {
                        final saved = await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => EstateForm(listing: l, section: _kind),
                          ),
                        );
                        if (saved == true) _reload();
                      },
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
