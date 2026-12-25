import 'dart:convert';
import 'dart:io';

import 'package:astral_game/data/models/server_mod.dart';
import 'package:astral_game/utils/logger.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path_lib;
import 'package:path_provider/path_provider.dart';

/// 服务器列表导入/导出。
///
/// 导出：把当前列表序列化成 JSON，通过系统保存对话框让用户选路径。
/// 导入：通过系统文件选择对话框读取 JSON，校验字段后返回，由调用方决定覆盖或合并。
class ServerImportExportService {
  static const _exportFileName = 'astral-servers.json';

  /// 导出当前服务器列表到用户选择的文件。
  ///
  /// 返回保存后的文件路径；用户取消选择返回 null。
  Future<String?> exportServers(List<ServerMod> servers) async {
    if (servers.isEmpty) {
      throw const FormatException('当前服务器列表为空，无需导出');
    }
    final json = const JsonEncoder.withIndent(
      '  ',
    ).convert(servers.map((s) => s.toJson()).toList());

    String? savePath;
    if (Platform.isAndroid || Platform.isIOS) {
      // 移动端没有可靠的保存目录对话框：先写到临时目录，由调用方分享。
      final tmpDir = await getTemporaryDirectory();
      final file = File(path_lib.join(tmpDir.path, _exportFileName));
      await file.writeAsString(json);
      savePath = file.path;
    } else {
      savePath = await FilePicker.platform.saveFile(
        dialogTitle: '导出服务器列表',
        fileName: _exportFileName,
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (savePath == null) return null;
      final file = File(savePath);
      await file.writeAsString(json);
    }
    appLogger.i('[ServerImportExport] 导出 ${servers.length} 台服务器到 $savePath');
    return savePath;
  }

  /// 让用户选择一个 JSON 文件并解析成服务器列表。
  ///
  /// 校验：必须是数组、每项含非空 name 与 url。返回解析后的列表；
  /// 用户取消选择返回 null；格式错误抛出 [FormatException]。
  Future<List<ServerMod>?> pickAndParseServers() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: '导入服务器列表',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (result == null || result.files.isEmpty) return null;

    final file = File(result.files.single.path!);
    final content = await file.readAsString();
    return parseServers(content);
  }

  /// 解析 JSON 字符串为服务器列表（抽出来便于单元测试）。
  List<ServerMod> parseServers(String content) {
    dynamic decoded;
    try {
      decoded = jsonDecode(content);
    } catch (e) {
      throw FormatException('文件不是合法 JSON：$e');
    }
    if (decoded is! List) {
      throw const FormatException('JSON 顶层必须是数组');
    }
    final servers = <ServerMod>[];
    final seenUrls = <String>{};
    for (var i = 0; i < decoded.length; i++) {
      final item = decoded[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('第 ${i + 1} 项不是对象');
      }
      final name = (item['name'] as String? ?? '').trim();
      final url = (item['url'] as String? ?? '').trim();
      if (name.isEmpty) {
        throw FormatException('第 ${i + 1} 项缺少 name');
      }
      if (url.isEmpty) {
        throw FormatException('第 ${i + 1} 项缺少 url');
      }
      if (!url.startsWith('http://') &&
          !url.startsWith('https://') &&
          !url.startsWith('tcp://') &&
          !url.startsWith('faketcp://') &&
          !url.startsWith('udp://') &&
          !url.startsWith('wss://') &&
          !url.startsWith('ws://') &&
          !url.startsWith('quic://') &&
          !url.startsWith('wg://')) {
        throw FormatException(
          '第 ${i + 1} 项 url 必须带协议前缀（tcp/faketcp/udp/ws/wss/quic/wg/http/https）',
        );
      }
      // 同一文件内去重
      if (!seenUrls.add(url)) continue;
      servers.add(
        ServerMod(
          name: name,
          url: url,
          enable: item['enable'] as bool? ?? false,
          sortOrder: (item['sortOrder'] as num?)?.toInt() ?? i,
        ),
      );
    }
    if (servers.isEmpty) {
      throw const FormatException('文件里没有有效服务器');
    }
    return servers;
  }
}
