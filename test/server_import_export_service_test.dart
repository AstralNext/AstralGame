import 'dart:convert';

import 'package:astral_game/data/services/room/server_import_export_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = ServerImportExportService();

  test('parseServers accepts tcp and faketcp alongside existing schemes', () {
    final jsonText = jsonEncode([
      {'name': 'tcp-node', 'url': 'tcp://example.com:11010', 'enable': true},
      {'name': 'faketcp-node', 'url': 'faketcp://example.com:11010'},
      {'name': 'udp-node', 'url': 'udp://example.com:11010'},
      {'name': 'ws-node', 'url': 'ws://example.com:11011'},
      {'name': 'wss-node', 'url': 'wss://example.com:11012'},
      {'name': 'quic-node', 'url': 'quic://example.com:11012'},
      {'name': 'wg-node', 'url': 'wg://example.com:11011'},
      {'name': 'http-node', 'url': 'http://example.com:8080'},
      {'name': 'https-node', 'url': 'https://example.com:8443'},
    ]);

    final result = service.parseServers(jsonText);
    expect(result.length, 9);
    expect(result.first.url, 'tcp://example.com:11010');
    expect(result.first.enable, isTrue);
    expect(result[1].url, 'faketcp://example.com:11010');
  });

  test('parseServers rejects bare host:port and unsupported schemes', () {
    final bare = jsonEncode([
      {'name': 'bad-bare', 'url': 'example.com:11010'},
    ]);
    expect(() => service.parseServers(bare), throwsA(isA<FormatException>()));

    final ftp = jsonEncode([
      {'name': 'bad-ftp', 'url': 'ftp://example.com:21'},
    ]);
    expect(() => service.parseServers(ftp), throwsA(isA<FormatException>()));
  });

  test('parseServers deduplicates identical urls', () {
    final dup = jsonEncode([
      {'name': 'first', 'url': 'tcp://example.com:11010'},
      {'name': 'second', 'url': 'tcp://example.com:11010'},
    ]);
    final result = service.parseServers(dup);
    expect(result.length, 1);
    expect(result.single.name, 'first');
  });

  test('parseServers accepts upper-case schemes', () {
    final jsonText = jsonEncode([
      {'name': 'upper', 'url': 'TCP://example.com:11010'},
    ]);

    final result = service.parseServers(jsonText);
    expect(result.single.url, 'TCP://example.com:11010');
  });

  test('parseServers reports the offending url when scheme is unsupported', () {
    final ftp = jsonEncode([
      {'name': 'bad-ftp', 'url': 'ftp://example.com:21'},
    ]);

    expect(
      () => service.parseServers(ftp),
      throwsA(
        isA<FormatException>().having(
          (e) => e.message,
          'message',
          contains('ftp://example.com:21'),
        ),
      ),
    );
  });
}
