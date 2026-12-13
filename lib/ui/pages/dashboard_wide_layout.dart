import 'package:astral_game/config/app_dimensions.dart';
import 'package:astral_game/config/theme.dart';
import 'package:astral_game/data/services/connection/connection_service.dart';
import 'package:astral_game/data/services/room/node_management_service.dart';
import 'package:astral_game/data/state/room_state.dart';
import 'package:astral_game/di.dart';
import 'package:astral_game/ui/widgets/dashboard_home_panel.dart';
import 'package:astral_game/ui/widgets/room_members_section.dart';
import 'package:astral_game/ui/widgets/room_open_games_panel.dart';
import 'package:flutter/material.dart';
import 'package:signals/signals_flutter.dart';

import 'dashboard_room_view.dart';

class DashboardWideLayout extends StatelessWidget {
  const DashboardWideLayout({
    super.key,
    required this.nodeManagement,
    required this.roomState,
    required this.callbacks,
  });

  final NodeManagementService nodeManagement;
  final RoomState roomState;
  final DashboardCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final view = DashboardRoomView(
        roomState: roomState,
        connection: getIt<ConnectionService>(),
      );

      final Widget content;
      if (!view.showRoom) {
        content = Padding(
          // 左侧不再额外留白：主体直接贴到页面内边距，靠近侧栏胶囊。
          padding: const EdgeInsets.fromLTRB(0, 0, AppDimensions.space4, 0),
          child: DashboardHomePanel(
            isConnected: false,
            username: nodeManagement.currentUsername.value,
            callbacks: callbacks,
          ),
        );
      } else {
        content = Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 6,
              child: _MembersPane(
                nodeManagement: nodeManagement,
                roomState: roomState,
              ),
            ),
            const SizedBox(width: AppDimensions.sectionGap),
            Expanded(
              flex: 3,
              child: _RoomPane(
                nodeManagement: nodeManagement,
                roomState: roomState,
                callbacks: callbacks,
              ),
            ),
          ],
        );
      }

      return content;
    });
  }
}

class _MembersPane extends StatelessWidget {
  const _MembersPane({required this.nodeManagement, required this.roomState});

  final NodeManagementService nodeManagement;
  final RoomState roomState;

  @override
  Widget build(BuildContext context) {
    final palette = context.astralPalette;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        border: Border.all(color: palette.divider.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.space16,
          AppDimensions.space16,
          AppDimensions.space16,
          AppDimensions.space12,
        ),
        child: RoomMembersPanel(
          roomState: roomState,
          nodeManagement: nodeManagement,
        ),
      ),
    );
  }
}

class _RoomPane extends StatelessWidget {
  const _RoomPane({
    required this.nodeManagement,
    required this.roomState,
    required this.callbacks,
  });

  final NodeManagementService nodeManagement;
  final RoomState roomState;
  final DashboardCallbacks callbacks;

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final view = DashboardRoomView(
        roomState: roomState,
        connection: getIt<ConnectionService>(),
      );
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DashboardHomePanel(
            isConnected: true,
            isLinking: view.isLinking,
            roomDisplayName: roomState.activeRoomDisplayLabel,
            roomGameId: view.session?.gameId,
            roomShortCode: roomState.activeShareCode,
            callbacks: callbacks,
          ),
          const SizedBox(height: AppDimensions.sectionGap),
          Expanded(
            child: view.isConnected
                ? RoomOpenGamesPanel(gameId: view.session?.gameId)
                : const SizedBox.shrink(),
          ),
        ],
      );
    });
  }
}
