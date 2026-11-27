import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class AliciForm extends StatefulWidget {
  const AliciForm({super.key});

  @override
  State<AliciForm> createState() => _AliciFormState();
}

class _AliciFormState extends State<AliciForm> {
  final _ad = TextEditingController();
  final _telefon = TextEditingController();
  final _kurum = TextEditingController();
  final _ilan = TextEditingController();
  final List<String> _ilanlar = [];
  String? _unvan;

  @override
  void dispose() {
    _ad.dispose();
    _telefon.dispose();
    _kurum.dispose();
    _ilan.dispose();
    super.dispose();
  }

  void _addIlan() {
    final v = _ilan.text.trim();
    if (v.isEmpty) return;
    setState(() => _ilanlar.add(v));
    _ilan.clear();
  }

  Future<void> _submit() async {
    final username = context.read<AuthProvider>().username;
    final detay = {
      if (_unvan != null) 'unvan': _unvan,
      if (_ad.text.isNotEmpty) 'ad_soyad': _ad.text,
      if (_telefon.text.isNotEmpty) 'telefon': _telefon.text,
      if (_kurum.text.isNotEmpty) 'kurum': _kurum.text,
    };
    final res = await http.post(
      Uri.parse('${Constants.listings}alci'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'alci': {'alici_detay': detay, 'ilan': _ilanlar},
      }),
    );
    if (!mounted) return;
    final ok = res.statusCode == 201;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Saved' : res.body)),
    );
    if (ok) {
      _ad.clear();
      _telefon.clear();
      _kurum.clear();
      setState(() {
        _unvan = null;
        _ilanlar.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alıcılar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _submit,
        icon: const Icon(Icons.check),
        label: const Text('Submit'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _unvan,
              decoration: const InputDecoration(labelText: 'ÜNVAN'),
              items: const [
                DropdownMenuItem(value: 'bireysel', child: Text('bireysel')),
                DropdownMenuItem(value: 'kurumsal', child: Text('kurumsal')),
              ],
              onChanged: (v) => _unvan = v,
            ),
            TextField(controller: _ad, decoration: const InputDecoration(labelText: 'Ad soyad')),
            TextField(
              controller: _telefon,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Telefon'),
            ),
            TextField(controller: _kurum, decoration: const InputDecoration(labelText: 'Kurum')),
            const SizedBox(height: 16),
            TextField(
              controller: _ilan,
              decoration: InputDecoration(
                labelText: 'İlan',
                suffixIcon: IconButton(icon: const Icon(Icons.add), onPressed: _addIlan),
              ),
              onSubmitted: (_) => _addIlan(),
            ),
            Wrap(
              spacing: 8,
              children: [
                for (final s in _ilanlar)
                  InputChip(label: Text(s), onDeleted: () => setState(() => _ilanlar.remove(s))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
