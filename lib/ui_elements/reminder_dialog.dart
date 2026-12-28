import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/ui_elements/form_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Modal shown right after a new satıcı/alıcı listing is saved. The user
/// can skip it; otherwise it POSTs to /api/reminders and the server fans
/// out a notification every `interval_days` starting from `erteleme`.
Future<void> showReminderDialog(
  BuildContext context, {
  required String username,
  required String listingKind,
  required int listingId,
}) async {
  final aciklama = TextEditingController();
  final interval = TextEditingController(text: '7');
  var erteleme = DateTime.now().add(const Duration(days: 7));
  var saving = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setState) {
          Future<void> pick() async {
            final d = await showDatePicker(
              context: ctx,
              initialDate: erteleme,
              firstDate: DateTime.now(),
              lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
            );
            if (d == null || !ctx.mounted) return;
            final t = await showTimePicker(
              context: ctx,
              initialTime: TimeOfDay.fromDateTime(erteleme),
            );
            if (!ctx.mounted) return;
            setState(() {
              erteleme = DateTime(d.year, d.month, d.day, t?.hour ?? 9, t?.minute ?? 0);
            });
          }

          Future<void> save() async {
            final days = int.tryParse(interval.text.trim());
            if (days == null || days < 1) {
              ScaffoldMessenger.of(ctx).showSnackBar(
                const SnackBar(content: Text('Gün sayısı en az 1 olmalı')),
              );
              return;
            }
            setState(() => saving = true);
            http.Response? res;
            try {
              res = await http.post(
                Uri.parse(Constants.reminders),
                headers: {'Content-Type': 'application/json'},
                body: jsonEncode({
                  'username': username,
                  'reminder': {
                    'listing_kind': listingKind,
                    'listing_id': listingId,
                    'aciklama': aciklama.text.trim(),
                    'next_fire_at': erteleme.toUtc().toIso8601String(),
                    'interval_days': days,
                  },
                }),
              );
            } catch (_) {
              res = null;
            }
            if (!ctx.mounted) return;
            setState(() => saving = false);
            final ok = res != null && res.statusCode == 201;
            ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
              content: Text(ok ? 'Hatırlatma kuruldu' : 'Hatırlatma kurulamadı'),
            ));
            if (ok) Navigator.pop(ctx);
          }

          final dt = erteleme;
          String two(int n) => n.toString().padLeft(2, '0');
          final pretty =
              '${two(dt.day)}.${two(dt.month)}.${dt.year} ${two(dt.hour)}:${two(dt.minute)}';

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeader('hatırlatma'),
                TextField(
                  controller: aciklama,
                  decoration: const InputDecoration(labelText: 'Açıklama'),
                  minLines: 2,
                  maxLines: 4,
                ),
                fieldGap,
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Erteleme'),
                  subtitle: Text(pretty),
                  trailing: const Icon(Icons.event),
                  onTap: pick,
                ),
                TextField(
                  controller: interval,
                  decoration: const InputDecoration(labelText: 'Her kaç günde bir'),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: saving ? null : () => Navigator.pop(ctx),
                        child: const Text('Vazgeç'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: saving ? null : save,
                        child: saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Kaydet'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
