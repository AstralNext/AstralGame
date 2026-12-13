import 'dart:async';
import 'dart:convert';

import 'package:astral_game/config/network_constants.dart';
import 'package:astral_game/data/services/connection/connectivity_status_service.dart';
import 'package:astral_game/utils/logger.dart';
import 'package:http/http.dart' as http;
import 'package:signals/signals_core.dart';

class IspInfoService {
  IspInfoService(this._connectivity);

  final ConnectivityStatusService _connectivity;
  void Function()? _effectDispose;
  Timer? _debounceTimer;
  bool _disposed = false;

  final label = signal<String>('');

  /// 本机归属省份（如「山东」），用于测速节点默认筛选；查不到为空串。
  final province = signal<String>('');

  /// 本机运营商（如「电信」），用于测速节点默认筛选；查不到为空串。
  final isp = signal<String>('');

  final loading = signal<bool>(false);

  // 单一数据源：ipip.net 免费接口。自动识别客户端真实 IP，
  // 无需传参，UTF-8 JSON，location = [国家, 省, 市, 区县, 运营商]（全中文）。
  static const _apiUrl = 'https://myip.ipip.net/json';
  static const _timeout = kIspInfoTimeout;
  static const _unknown = '未知运营商';

  void start() {
    if (_effectDispose != null) return;
    appLogger.i('[IspInfoService] start()');
    _fetchNow();
    _effectDispose = effect(() {
      final kind = _connectivity.current.value;
      if (kind == NetworkKind.none || kind == NetworkKind.unknown) {
        _debounceTimer?.cancel();
        label.value = _unknown;
        return;
      }
      _debounceTimer?.cancel();
      _debounceTimer = Timer(const Duration(milliseconds: 800), _fetchNow);
    });
  }

  Future<void> dispose() async {
    _disposed = true;
    _effectDispose?.call();
    _effectDispose = null;
    _debounceTimer?.cancel();
    _debounceTimer = null;
  }

  Future<void> _fetchNow() async {
    if (_disposed) return;
    loading.value = true;
    try {
      final resp = await http.get(Uri.parse(_apiUrl)).timeout(_timeout);
      if (_disposed) return;
      if (resp.statusCode != 200) {
        appLogger.w('[IspInfo] ipip HTTP ${resp.statusCode}');
        _applyUnknown();
        return;
      }
      final data = jsonDecode(resp.body) as Map<String, dynamic>;
      final parsed = _parse(data);
      if (parsed == null) {
        _applyUnknown();
        return;
      }
      final newLabel = parsed.place.isEmpty
          ? parsed.isp
          : '${parsed.place} ${parsed.isp}'.trim();
      if (newLabel != label.value) label.value = newLabel;
      if (parsed.province != province.value) province.value = parsed.province;
      if (parsed.isp != isp.value) isp.value = parsed.isp;
      appLogger.i('[IspInfo] 归属: $newLabel');
    } catch (e) {
      appLogger.e('[IspInfo] 异常: $e');
      _applyUnknown();
    } finally {
      if (!_disposed) loading.value = false;
    }
  }

  void _applyUnknown() {
    label.value = _unknown;
    province.value = '';
    isp.value = '';
  }

  /// 从响应中解析归属地；解析不出有效内容返回 null。
  static ({String place, String province, String isp})? _parse(
    Map<String, dynamic> json,
  ) {
    if (json['ret'] != 'ok') return null;
    final loc =
        ((json['data'] as Map<String, dynamic>?)?['location'] as List?) ??
        const [];
    String part(int i) =>
        (loc.length > i ? (loc[i]?.toString() ?? '') : '').trim();

    final place = '${part(0)}${part(1)}'; // 国家+省，如「中国山东」
    final isp = part(4);
    if (place.isEmpty && isp.isEmpty) return null;
    return (place: place, province: part(1), isp: isp);
  }
}
