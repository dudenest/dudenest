import 'dart:convert';
import 'package:http/http.dart' as http;

/// Jednocelowy bilet (60 s) do adresu zgody na podłączenie konta. JWT zostaje w nagłówku, więc nie trafia
/// do adresu strony, historii przeglądarki ani logów proxy.
Future<String> fetchConnectTicket(String apiBase, String jwt, {http.Client? client}) async {
  final post = client?.post ?? http.post;
  final resp = await post(Uri.parse('$apiBase/api/v1/direct/connect-ticket'), headers: {'Authorization': 'Bearer $jwt'});
  if (resp.statusCode != 200) throw StateError('connect ticket failed: HTTP ${resp.statusCode}');
  final ticket = (jsonDecode(resp.body) as Map<String, dynamic>)['ticket'] as String?;
  if (ticket == null || ticket.isEmpty) throw StateError('no ticket in response');
  return ticket;
}
