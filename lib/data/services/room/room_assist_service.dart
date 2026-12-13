import 'dart:async';

import 'package:astral_game/data/models/game_assist_rules.dart';
import 'package:astral_game/data/services/games/game_assist_rules_service.dart';
import 'package:astral_game/data/services/games/windows_game_process.dart';
import 'package:astral_game/data/services/games/windows_process_watch.dart';
import 'package:astral_game/utils/logger.dart';
import 'package:astral_game/utils/runtime_platform.dart';
import 'package:astral_game/src/rust/api/forward.dart';
import 'package:astral_game/src/rust/api/magic_wall.dart';
import 'package:path/path.dart' as p;

/// Windows 房间辅助：按进程名自动魔法墙 / 按 JSON 启动 TCP 转发。
class RoomAssistService {
  RoomAssistService(this._rules, this._processes);

  final GameAssistRulesService _rules;
  final WindowsProcessWatch _processes;

  bool _magicWallStarted = false;
  final List<String> _appliedRuleIds = [];
  final Set<String> _appliedAppPaths = {};
  List<GameAssistMagicWallExe> _magicWallTargets = const [];
  String _magicWallGameId = '';

  static String get _platformKey => GameAssistRulesService.platformKey;

  Future<void> startForRoom({
    required bool isHost,
    required String gameId,
  }) async {
    // 当前仅实现 Windows 启动路径。
    if (!RuntimePlatform.isWindows) return;
    final platform = await _rules.platformRules(gameId, _platformKey);
    if (platform == null) {
      appLogger.d('[RoomAssist] 无游戏规则 game=$gameId platform=$_platformKey');
      return;
    }

    await _startMagicWall(platform, gameId);
    await _startForwards(platform.forwards, isHost: isHost, gameId: gameId);
  }

  Future<void> _startMagicWall(
    GameAssistPlatformRules platform,
    String gameId,
  ) async {
    await _stopMagicWallWatch();
    // 先撤销上一次下发的规则，避免连续进房时同一规则重复叠加过滤器
    await _removeAppliedRules();
    if (!platform.magicWall.isActive) {
      appLogger.d('[RoomAssist] 魔法墙未启用 game=$gameId');
      return;
    }

    final targets = platform.magicWallTargets;
    final processTargets = [
      for (final t in targets)
        if (!t.isGlobal) t,
    ];
    final globalRules = [
      for (final t in targets)
        if (t.isGlobal)
          for (final r in t.rules)
            if (r.enabled) r,
    ];
    if (processTargets.isEmpty && globalRules.isEmpty) {
      appLogger.w('[RoomAssist] 魔法墙已开但没有可用规则 game=$gameId');
      return;
    }

    try {
      await startMagicWall();
      _magicWallStarted = true;
      appLogger.i('[RoomAssist] 魔法墙引擎已启动');
    } catch (e) {
      final msg = e.toString();
      if (msg.contains('已经在运行')) {
        _magicWallStarted = true;
        appLogger.i('[RoomAssist] 魔法墙已在运行');
      } else {
        appLogger.w('[RoomAssist] 魔法墙启动失败（可忽略）: $e');
        return;
      }
    }

    _magicWallGameId = gameId;
    _magicWallTargets = processTargets;

    if (globalRules.isNotEmpty) {
      await _applyGlobalMagicWall(globalRules);
    }

    if (processTargets.isEmpty) {
      appLogger.i('[RoomAssist] 魔法墙仅全局规则 game=$gameId');
      return;
    }

    _processes.subscribe(
      key: this,
      exeNames: [for (final t in processTargets) t.process],
      onTick: _onProcesses,
    );
    appLogger.i(
      '[RoomAssist] 魔法墙监视 exe=${[for (final t in processTargets) t.process].join(",")} game=$gameId',
    );
  }

  Future<void> _applyGlobalMagicWall(
    List<GameAssistMagicWallRule> rules,
  ) async {
    var applied = 0;
    for (var i = 0; i < rules.length; i++) {
      final spec = rules[i];
      final specId = spec.id.isEmpty ? 'g$i' : spec.id;
      final ruleId = '${_magicWallGameId}_global_$specId';
      try {
        await addMagicWallRule(
          rule: MagicWallRule(
            id: ruleId,
            name: spec.name,
            enabled: true,
            action: spec.action,
            protocol: spec.protocol,
            direction: spec.direction,
            remoteIp: spec.remoteIp,
            localIp: spec.localIp,
            remotePort: spec.remotePort,
            localPort: spec.localPort,
            description:
                spec.description ??
                'Astral magic_wall $_magicWallGameId global',
          ),
        );
        _appliedRuleIds.add(ruleId);
        applied++;
      } catch (e) {
        appLogger.w('[RoomAssist] 全局魔法墙规则失败 ${spec.name}: $e');
      }
    }
    appLogger.i(
      '[RoomAssist] 全局魔法墙已应用 $applied/${rules.length} 条 game=$_magicWallGameId',
    );
  }

  bool _applyingMagicWall = false;

  void _onProcesses(List<WindowsGameProcess> procs) {
    if (!_magicWallStarted || _magicWallTargets.isEmpty) return;
    unawaited(_applyMagicWall(procs));
  }

  Future<void> _applyMagicWall(List<WindowsGameProcess> procs) async {
    if (!_magicWallStarted || _magicWallTargets.isEmpty || _applyingMagicWall) {
      return;
    }
    _applyingMagicWall = true;
    try {
      for (final proc in procs) {
        final path = proc.path.trim();
        if (path.isEmpty) continue;
        for (var t = 0; t < _magicWallTargets.length; t++) {
          final target = _magicWallTargets[t];
          if (!windowsExeMatches(path, target.process) &&
              !windowsExeMatches(proc.exe, target.process)) {
            continue;
          }
          final key =
              '${path.toLowerCase()}#$t#${target.process.toLowerCase()}';
          if (_appliedAppPaths.contains(key)) continue;
          final name = p.basename(path);
          var failed = false;
          final rules = target.effectiveRules;
          for (var i = 0; i < rules.length; i++) {
            final spec = rules[i];
            final specId = spec.id.isEmpty ? '$i' : spec.id;
            final ruleId =
                '${_magicWallGameId}_${key.hashCode.toUnsigned(32).toRadixString(16)}_$specId';
            try {
              await addMagicWallRule(
                rule: MagicWallRule(
                  id: ruleId,
                  name: spec.name,
                  enabled: true,
                  action: spec.action,
                  protocol: spec.protocol,
                  direction: spec.direction,
                  appPath: path,
                  remoteIp: spec.remoteIp,
                  localIp: spec.localIp,
                  remotePort: spec.remotePort,
                  localPort: spec.localPort,
                  description:
                      spec.description ??
                      'Astral magic_wall $_magicWallGameId ${target.process}',
                ),
              );
              _appliedRuleIds.add(ruleId);
            } catch (e) {
              failed = true;
              appLogger.w(
                '[RoomAssist] 魔法墙规则失败 ${target.process} ${spec.name}: $e',
              );
            }
          }
          if (!failed) {
            _appliedAppPaths.add(key);
            appLogger.i(
              '[RoomAssist] 魔法墙已套到 $name (${target.process}) pid=${proc.pid}',
            );
          }
        }
      }
    } finally {
      _applyingMagicWall = false;
    }
  }

  Future<void> _stopMagicWallWatch() async {
    _processes.unsubscribe(this);
    _magicWallTargets = const [];
    _magicWallGameId = '';
    _applyingMagicWall = false;
  }

  Future<void> _startForwards(
    List<GameAssistForwardRule> forwards, {
    required bool isHost,
    required String gameId,
  }) async {
    final toStart = <GameAssistForwardRule>[];
    for (final f in forwards) {
      if (f.hostOnly && !isHost) continue;
      if (f.listen.isEmpty || f.target.isEmpty) continue;
      // 自研 ForwardServer 目前仅 TCP
      if (f.proto != 'tcp') {
        appLogger.w(
          '[RoomAssist] 跳过非 TCP 转发 proto=${f.proto} listen=${f.listen}',
        );
        continue;
      }
      toStart.add(f);
    }
    if (toStart.isEmpty) {
      appLogger.d('[RoomAssist] 无 TCP 转发可启动 game=$gameId host=$isHost');
      return;
    }

    try {
      await stopAllForwardServers();
    } catch (e) {
      appLogger.w('[RoomAssist] 操作失败', error: e);
    }

    for (final f in toStart) {
      try {
        final index = await createForwardServer(
          listenAddr: f.listen,
          forwardAddr: f.target,
        );
        appLogger.i(
          '[RoomAssist] TCP 转发 ${f.listen} -> ${f.target} (index=$index)',
        );
      } catch (e) {
        appLogger.w('[RoomAssist] TCP 转发失败 ${f.listen}: $e');
      }
    }
  }

  Future<void> _removeAppliedRules() async {
    for (final id in List<String>.from(_appliedRuleIds)) {
      try {
        await removeMagicWallRule(ruleId: id);
      } catch (e) {
        appLogger.w('[RoomAssist] 操作失败', error: e);
      }
    }
    _appliedRuleIds.clear();
    _appliedAppPaths.clear();
  }

  Future<void> stopAll() async {
    if (!RuntimePlatform.isWindows) return;
    await _stopMagicWallWatch();

    try {
      await stopAllForwardServers();
      appLogger.i('[RoomAssist] TCP 转发已全部停止');
    } catch (e) {
      appLogger.w('[RoomAssist] 停止 TCP 转发失败: $e');
    }

    await _removeAppliedRules();

    if (_magicWallStarted) {
      try {
        await stopMagicWall();
        _magicWallStarted = false;
        appLogger.i('[RoomAssist] 魔法墙已停止');
      } catch (e) {
        appLogger.w('[RoomAssist] 停止魔法墙失败: $e');
      }
    }
  }
}
