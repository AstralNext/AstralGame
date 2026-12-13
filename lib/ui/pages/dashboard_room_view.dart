import 'package:astral_game/data/models/active_room_session.dart';
import 'package:astral_game/data/services/connection/connection_service.dart';
import 'package:astral_game/data/state/room_state.dart';

/// 房间视图派生状态：宽窄屏布局共用同一份推导，避免各写一遍。
///
/// 必须在 `Watch` 内构造——构造函数会读取 signal 以建立订阅，
/// 放在 Watch 外面会失去响应式更新。
class DashboardRoomView {
  DashboardRoomView({
    required RoomState roomState,
    required ConnectionService connection,
  }) : session = roomState.session.value,
       isConnected = roomState.isConnected.value,
       isLinking = connection.isLinking.value;

  /// 当前房间会话；为空表示还在空闲页。
  final ActiveRoomSession? session;

  /// 传输真正可用（TUN/VPN 就绪）才算已连接，实例存在与否不作为 UI 口径。
  final bool isConnected;

  /// 已有会话且仍在建联。
  final bool isLinking;

  bool get showRoom => session != null;
}
