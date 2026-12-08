import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/providers/auth_provider.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

class AliciForm extends StatefulWidget {
  const AliciForm({super.key});

  @override
  State<AliciForm> createState() => _AliciFormState();
}

class _AliciFormState extends State<AliciForm> {
  Map<String, dynamic>? detay; // alici/alici_detay from estate.json
  final Map<String, dynamic> values = {};
  final _ilan = TextEditingController();
  final List<String> _ilanlar = [];
  int _reset = 0;

  @override
  void initState() {
    super.initState();
    rootBundle.loadString('assets/estate.json').then((s) {
      final schema = jsonDecode(s) as Map<String, dynamic>;
      setState(() => detay = schema['alici']['alici_detay'] as Map<String, dynamic>);
    });
  }

  @override
  void dispose() {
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
    final alici = {
      for (final e in values.entries)
        if (e.value != null && e.value != '') e.key: e.value,
    };
    final res = await http.post(
      Uri.parse('${Constants.listings}alici'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'username': username,
        'alici': {'alici_detay': alici, 'ilan': {'detay': {'aciklama': _ilanlar.join('\n')}}},
      }),
    );
    if (!mounted) return;
    final ok = res.statusCode == 201;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(ok ? 'Kaydedildi' : res.body)),
    );
    if (ok) {
      setState(() {
        values.clear();
        _ilanlar.clear();
        _reset++;
      });
    }
  }

  Widget _title(String text) => SectionHeader(text);

  Widget _field(String key, Map<String, dynamic> f) {
    final label = f['label'] as String;
    if (f.containsKey('options')) {
      final o = (f['options'] as List).cast<String>();
      return DropdownButtonFormField<String>(
        decoration: InputDecoration(labelText: capitalizeTr(label)),
        items: [for (final v in o) DropdownMenuItem(value: v, child: Text(v))],
        onChanged: (v) => values[key] = v,
      );
    }
    return TextField(
      decoration: InputDecoration(labelText: label),
      keyboardType: f['type'] == 'number' ? TextInputType.number : TextInputType.text,
      onChanged: (v) => values[key] = v,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Alıcılar')),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: detay == null
          ? null
          : FloatingActionButton.extended(
              onPressed: _submit,
              icon: const Icon(Icons.check),
              label: const Text('Gönder'),
            ),
      body: detay == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  KeyedSubtree(
                    key: ValueKey(_reset),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _title('alıcı bilgileri'),
                        for (final e in detay!.entries)
                          _field(e.key, e.value as Map<String, dynamic>),
                      ],
                    ),
                  ),
                  _title('aranan ilanlar'),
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
                        InputChip(
                          label: Text(s),
                          onDeleted: () => setState(() => _ilanlar.remove(s)),
                        ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }
}
