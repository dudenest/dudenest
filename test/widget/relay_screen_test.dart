import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:network_image_mock/network_image_mock.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dudenest/core/network/relay_client.dart';
import 'package:dudenest/features/files/gallery_settings.dart';
import 'package:dudenest/features/files/tile_manifest_cache.dart';
import 'package:dudenest/features/relay/relay_screen.dart';

RelayClient _relay(MockClientHandler h) =>
    RelayClient('http://relay.test', client: MockClient(h));

Widget _wrap(Widget child) => MaterialApp(home: child);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shows empty state when no files', (tester) async {
    final relay = _relay((req) async {
      if (req.url.path == '/files/manifest') {
        return http.Response(
            '{"revision":"r0","unchanged":false,"files":[]}', 200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/files')
        return http.Response('{"files":[]}', 200,
            headers: {'content-type': 'application/json'});
      if (req.url.path == '/providers')
        return http.Response('{"providers":[]}', 200,
            headers: {'content-type': 'application/json'});
      return http.Response('error', 404);
    });
    await tester.pumpWidget(_wrap(RelayScreen(relay: relay)));
    await tester.pumpAndSettle();
    expect(find.textContaining('No files yet'), findsOneWidget);
  });

  testWidgets('shows file list on success', (tester) async {
    final relay = _relay((req) async {
      if (req.url.path == '/files/manifest') {
        return http.Response(
            jsonEncode({
              'revision': 'r1',
              'unchanged': false,
              'files': [
                {
                  'file_id': 'f1',
                  'name': 'photo.jpg',
                  'size': 1024,
                  'hash': 'h1',
                  'created': '2026-04-06T12:00:00Z'
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/files')
        return http.Response(
            jsonEncode({
              'files': [
                {
                  'file_id': 'f1',
                  'name': 'photo.jpg',
                  'size': 1024,
                  'hash': 'h1',
                  'created': '2026-04-06T12:00:00Z'
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'});
      if (req.url.path == '/providers')
        return http.Response('{"providers":[]}', 200,
            headers: {'content-type': 'application/json'});
      return http.Response('error', 404);
    });

    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(_wrap(RelayScreen(relay: relay)));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Default view is Grid, which doesn't show names. Switch to List.
      await tester.tap(find.byIcon(Icons.list));
      await tester.pump();

      expect(find.text('photo.jpg'), findsOneWidget);
    });
  });

  testWidgets('recovers full file list when unchanged manifest has empty cache',
      (tester) async {
    final seen = <String>[];
    final relay = _relay((req) async {
      seen.add(req.url.path);
      if (req.url.path == '/files/manifest') {
        return http.Response('{"revision":"r1","unchanged":true}', 200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/files') {
        return http.Response(
            jsonEncode({
              'files': [
                {
                  'file_id': 'p1',
                  'name': 'photo.jpg',
                  'size': 1024,
                  'folder': 'photos',
                  'created': '2026-04-06T12:00:00Z'
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/providers') {
        return http.Response('{"providers":[]}', 200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('error', 404);
    });

    await TileManifestCache.save(relay.baseUrl, 'r0', [], GallerySettings());

    await mockNetworkImagesFor(() async {
      await tester
          .pumpWidget(_wrap(RelayScreen(relay: relay, folder: 'photos')));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.list));
      await tester.pump();

      expect(find.text('photo.jpg'), findsOneWidget);
      expect(seen, contains('/files'));
    });
  });

  testWidgets('falls back to /files when old relay treats manifest as file ID',
      (tester) async {
    final relay = _relay((req) async {
      if (req.url.path == '/files/manifest') {
        return http.Response(
            '{"error":"download: load filemap: open /var/lib/dudenest/maps/manifest.json: no such file or directory"}',
            500,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/files') {
        return http.Response(
            jsonEncode({
              'files': [
                {
                  'file_id': 'f1',
                  'name': 'photo.jpg',
                  'size': 1024,
                  'hash': 'h1',
                  'created': '2026-04-06T12:00:00Z'
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/providers') {
        return http.Response('{"providers":[]}', 200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('error', 404);
    });

    await mockNetworkImagesFor(() async {
      await tester.pumpWidget(_wrap(RelayScreen(relay: relay)));
      await tester.pump();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.byIcon(Icons.list));
      await tester.pump();
      expect(find.text('photo.jpg'), findsOneWidget);
    });
  });

  testWidgets('Files tab shows all cloud files as a list without thumbnails',
      (tester) async {
    final seen = <String>[];
    final relay = _relay((req) async {
      seen.add(req.url.path);
      if (req.url.path == '/files/manifest') {
        return http.Response(
            jsonEncode({
              'revision': 'r2',
              'unchanged': false,
              'files': [
                {
                  'file_id': 'p1',
                  'name': 'photo.jpg',
                  'size': 1024,
                  'folder': 'photos',
                  'created': '2026-04-06T12:00:00Z'
                },
                {
                  'file_id': 'd1',
                  'name': 'report.pdf',
                  'size': 2048,
                  'folder': 'files',
                  'created': '2026-04-06T12:00:00Z'
                }
              ]
            }),
            200,
            headers: {'content-type': 'application/json'});
      }
      if (req.url.path == '/providers') {
        return http.Response('{"providers":[]}', 200,
            headers: {'content-type': 'application/json'});
      }
      return http.Response('error', 404);
    });
    await tester.pumpWidget(_wrap(RelayScreen(relay: relay, folder: 'files')));
    await tester.pump();
    await tester.pump();
    expect(find.text('photo.jpg'), findsOneWidget);
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.textContaining('JPG'), findsOneWidget);
    expect(find.textContaining('PDF'), findsOneWidget);
    expect(find.byTooltip('List'), findsOneWidget);
    expect(find.byTooltip('Long names'), findsNothing); // removed from the view toggle
    expect(find.byTooltip('Refresh'), findsOneWidget);
    expect(find.byTooltip('Gallery'), findsNothing);
    expect(seen.where((p) => p.endsWith('/thumbnail')), isEmpty);
  });

  for (final width in [360.0, 412.0]) {
    testWidgets('Photos title fits on a $width px phone', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final relay = _relay((req) async => http.Response(
          switch (req.url.path) {
            '/files/manifest' => '{"revision":"r0","unchanged":false,"files":[]}',
            '/providers' => '{"providers":[{"id":"p","quota_used_gb":1.2,"quota_total_gb":2.0}]}',
            _ => '{"files":[]}',
          },
          200, headers: {'content-type': 'application/json'}));
      await tester.pumpWidget(_wrap(RelayScreen(relay: relay, folder: 'photos')));
      await tester.pumpAndSettle();
      final title = tester.renderObject<RenderParagraph>(find.text('Photos'));
      // The test font is wider than the real ones: this short storage label takes the room of "112.3/1150.0 GB".
      // "Photos" itself needs about 70 px in Roboto.
      expect(title.constraints.maxWidth, greaterThan(80));
      await tester.tap(find.byTooltip('List'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Gallery'), findsOneWidget);
    });
  }
}
