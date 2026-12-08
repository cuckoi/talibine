import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/ui_elements/estate_form.dart';
import 'package:estateapp/utils/format.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class Expertise extends StatelessWidget {
  const Expertise({super.key});

  Future<void> _calculate(BuildContext context, Map<String, dynamic> data) async {
    final ilan = data['ilan'] as Map<String, dynamic>;
    final res = await http.post(
      Uri.parse(Constants.expertise),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'detay': ilan['detay'], 'ek_detay': ilan['ek_detay']}),
    );
    if (!context.mounted) return;
    if (res.statusCode != 200) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(res.body)));
      return;
    }
    showModalBottomSheet(
      context: context,
      builder: (_) => _Result(jsonDecode(res.body) as Map<String, dynamic>),
    );
  }

  @override
  Widget build(BuildContext context) {
    return EstateForm(
      title: 'Ekspertiz',
      hidden: const {
        'satici/satici_detay',
        'satici/ilan/detay/fiyat',
        'satici/ilan/detay/aciklama',
        'satici/ilan/detay/tasinmaz_numarasi',
      },
      onSubmit: (data) => _calculate(context, data),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result(this.r);
  final Map<String, dynamic> r;

  String _fmt(dynamic v) => formatMoney(v);

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [Text(label), Text(value)],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final count = (r['count'] as num?)?.toInt() ?? 0;
    final text = Theme.of(context).textTheme;
    if (count == 0) {
      return const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Eşleşen satılmış ilan yok'),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_fmt(r['avg_price']), style: text.headlineMedium),
          Text('ortalama · $count satılmış ilan', style: text.bodySmall),
          const SizedBox(height: 16),
          _row('Medyan', _fmt(r['median_price'])),
          _row('En düşük', _fmt(r['min_price'])),
          _row('En yüksek', _fmt(r['max_price'])),
          _row('m² başına ortalama', _fmt(r['avg_price_per_m2'])),
        ],
      ),
    );
  }
}
