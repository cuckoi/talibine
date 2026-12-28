import 'dart:convert';
import 'package:estateapp/constants/constants.dart';
import 'package:estateapp/ui_elements/listing_detail.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:logger/logger.dart';

final navigatorKey = GlobalKey<NavigatorState>();


Future<void> openListing(Map n) async {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  // Reminder notifications carry kind="reminder"; the actual satici/alici/proje
  // lives in listing_kind. Older rows pre-dating that column fall back to kind.
  final kind = '${n['listing_kind'] ?? n['kind'] ?? 'satici'}';
  if (kind == 'proje' || kind == 'reminder') return;
  final url = '${Constants.listings}$kind/${n['listing_id']}';
  try {
    final res = await http.get(Uri.parse(url));
    debugPrint('openListing: GET $url -> ${res.statusCode} ${res.body}');
    if (res.statusCode != 200) return;
    nav.push(MaterialPageRoute(
      builder: (_) => ListingDetail(
        listing: jsonDecode(res.body) as Map<String, dynamic>,
        kind: kind,
      ),
    ));
  } catch (e, st) {
    debugPrint('openListing failed: $e\n$st');
  }
}
