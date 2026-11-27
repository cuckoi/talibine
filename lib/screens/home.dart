import 'package:estateapp/ui_elements/alici_form.dart';
import 'package:estateapp/ui_elements/search_form.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/estate_form.dart';

class Home extends StatelessWidget {
  const Home({super.key});
  void _open(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Talibine'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => context.read<AuthProvider>().logout(),
          ),
        ],
      ),
      body: Center(
        child: Wrap(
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
              icon: Icons.search,
              label: 'Ara',
                onTap: () => _open(context, const SearchForm()),
            ),
            _Option(
              icon: Icons.person_search,
              label: 'Alıcılar',
              onTap: () => _open(context, const AliciForm()),
            ),
          ],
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
    return SizedBox(
      width: 200,
      height: 160,
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 48),
              const SizedBox(height: 12),
              Text(label, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}
