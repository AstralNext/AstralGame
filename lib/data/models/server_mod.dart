import 'package:freezed_annotation/freezed_annotation.dart';

part 'server_mod.freezed.dart';
part 'server_mod.g.dart';

class ServerMod {

  ServerMod({
    int? id,
    this.enable = false,
    required this.name,
    required this.url,
    this.sortOrder = 0,
  }) : id = id ?? generateNextId();

  factory ServerMod.fromJson(Map<String, dynamic> json) => ServerMod(
        id: (json['id'] as num).toInt(),
        name: json['name'] as String? ?? '',
        url: json['url'] as String? ?? '',
        enable: json['enable'] as bool? ?? false,
        sortOrder: (json['sortOrder'] as num?)?.toInt() ?? 0,
      );
  final int id;
  final String name;
  final String url;
  final bool enable;

  /// 排序顺序
  final int sortOrder;

  static int _nextId = 1;

  static void setNextId(int value) {
    _nextId = value;
  }

  /// 获取下一个唯一 ID
  static int generateNextId() {
    return _nextId++;
  }

  ServerMod copyWith({
    String? name,
    String? url,
    bool? enable,
    int? sortOrder,
  }) {
    return ServerMod(
      id: id,
      name: name ?? this.name,
      url: url ?? this.url,
      enable: enable ?? this.enable,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'url': url,
        'enable': enable,
        'sortOrder': sortOrder,
      };
}

/// 服务器地址支持的协议前缀。
///
/// 导入校验与「添加服务器」对话框共用这一份列表：只有能保存的地址才能导入，
/// 避免手工添加任意 scheme 后「导出成功、导回来却整份文件失败」。
abstract final class ServerUrlScheme {
  /// 受支持的 scheme，顺序即为提示文案里的展示顺序。
  static const List<String> supported = [
    'tcp',
    'faketcp',
    'udp',
    'ws',
    'wss',
    'quic',
    'wg',
    'http',
    'https',
  ];

  /// 提示文案里的 scheme 列表，例如 `tcp/faketcp/udp`。
  static final String hint = supported.join('/');

  /// 示例地址，用于输入框提示与校验失败文案。
  static const String example = 'tcp://192.168.1.10:11010';

  /// 判断地址是否带受支持的协议前缀（scheme 不区分大小写）。
  static bool isSupported(String url) {
    final normalized = url.trim().toLowerCase();
    return supported.any((scheme) => normalized.startsWith('$scheme://'));
  }
}

/// 进网 peer 条目（TOML `[[peer]]` / 短码载荷）。仅 URI，不使用 peer_public_key。
@freezed
abstract class PeerEndpoint with _$PeerEndpoint {
  const factory PeerEndpoint({required final String uri}) = _PeerEndpoint;

  factory PeerEndpoint.fromJson(Map<String, dynamic> json) =>
      _$PeerEndpointFromJson(json);
}
