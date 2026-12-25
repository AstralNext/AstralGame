import 'dart:async';
import 'dart:io';

import 'package:astral_game/config/app_dimensions.dart';
import 'package:astral_game/config/network_constants.dart';
import 'package:astral_game/config/theme.dart';
import 'package:astral_game/data/models/festival.dart';
import 'package:astral_game/data/services/integrations/alcy_wallpaper_service.dart';
import 'package:astral_game/data/services/settings/app_settings_service.dart';
import 'package:astral_game/data/services/integrations/hitokoto_service.dart';
import 'package:astral_game/data/state/settings_state.dart';
import 'package:astral_game/di.dart';
import 'package:astral_game/ui/widgets/app_toast.dart';
import 'package:astral_game/ui/widgets/festival_badge.dart';
import 'package:astral_game/ui/widgets/festival_particles.dart';
import 'package:astral_game/utils/festival_calendar.dart';
import 'package:astral_game/utils/logger.dart';
import 'package:astral_game/utils/runtime_platform.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:signals/signals_flutter.dart';

/// 每日风景卡：展示风景图 + 格言，支持下载。
///
/// 桌面端鼠标悬停展示下载按钮；移动端长按触发下载。
class DailySceneryCard extends StatefulWidget {
  const DailySceneryCard({super.key, required this.username});

  final String username;

  @override
  State<DailySceneryCard> createState() => DailySceneryCardState();
}

@visibleForTesting
class DailySceneryCardState extends State<DailySceneryCard> {
  static const _fallbackAsset = 'assets/scenery/daily.jpg';

  String _title = '';
  String _subtitle = '';
  String? _wallpaperUrl;
  Uint8List? _wallpaperBytes;
  bool _textLoading = true;
  bool _wallpaperRequested = false;
  bool _downloading = false;
  bool _hovering = false;

  @override
  void initState() {
    super.initState();
    _title = '欢迎，${widget.username}';
    _subtitle = '准备好开一局了吗？';
    _loadHitokoto();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_wallpaperRequested) {
      _wallpaperRequested = true;
      _loadWallpaper();
    }
  }

  Future<void> _loadHitokoto() async {
    try {
      final quote = await getIt<HitokotoService>().fetch();
      if (!mounted) return;
      setState(() {
        _title = quote.text;
        _subtitle = quote.attribution.isNotEmpty
            ? quote.attribution
            : '欢迎，${widget.username}';
        _textLoading = false;
      });
    } catch (e) {
      appLogger.w('[SceneryCard] 操作失败', error: e);
      if (!mounted) return;
      setState(() => _textLoading = false);
    }
  }

  /// 每次启动：先展示上次启动预取好的壁纸，同时后台换一张存起来给下次启动。
  Future<void> _loadWallpaper() async {
    final narrow = MediaQuery.sizeOf(context).width < AppBreakpoints.narrow;
    final settings = getIt<AppSettingsService>();
    final cached = await settings.loadWallpaperBytes(narrow: narrow);
    if (!mounted) return;
    if (cached != null) {
      setState(() {
        _wallpaperBytes = cached;
        _wallpaperUrl = settings.getWallpaperUrl(narrow: narrow);
      });
      unawaited(_prefetchNextWallpaper(narrow));
      return;
    }
    // 首次运行（或缓存丢失）：现取一张并展示，随后它自然成为下次启动的壁纸。
    await _fetchAndShowWallpaper(narrow);
  }

  Future<void> _fetchAndShowWallpaper(bool narrow) async {
    try {
      final url = await getIt<AlcyWallpaperService>().fetchImageUrl(
        narrow: narrow,
      );
      final bytes = await _downloadWallpaper(url);
      if (!mounted) return;
      setState(() {
        _wallpaperUrl = url;
        _wallpaperBytes = bytes;
      });
      await getIt<AppSettingsService>().saveWallpaper(
        narrow: narrow,
        url: url,
        bytes: bytes,
      );
    } catch (e) {
      appLogger.w('[SceneryCard] 操作失败', error: e);
      // 保留本地 fallback
    }
  }

  /// 为下次启动准备新壁纸：只落盘，不替换当前展示的这张。
  Future<void> _prefetchNextWallpaper(bool narrow) async {
    try {
      final url = await getIt<AlcyWallpaperService>().fetchImageUrl(
        narrow: narrow,
      );
      final bytes = await _downloadWallpaper(url);
      await getIt<AppSettingsService>().saveWallpaper(
        narrow: narrow,
        url: url,
        bytes: bytes,
      );
    } catch (e) {
      appLogger.w('[SceneryCard] 预取下次壁纸失败', error: e);
    }
  }

  Future<Uint8List> _downloadWallpaper(String url) async {
    final res = await http
        .get(Uri.parse(url))
        .timeout(kWallpaperDownloadTimeout);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw StateError('图片下载失败：${res.statusCode}');
    }
    return res.bodyBytes;
  }

  String _imageExt() {
    final url = (_wallpaperUrl ?? '').toLowerCase();
    if (url.contains('.png')) return '.png';
    if (url.contains('.webp')) return '.webp';
    if (url.contains('.gif')) return '.gif';
    return '.jpg';
  }

  Future<Uint8List> _currentImageBytes() async {
    // 当前展示的壁纸已在内存里，保存时不必再下一次。
    final cached = _wallpaperBytes;
    if (cached != null && cached.isNotEmpty) return cached;
    final url = _wallpaperUrl?.trim();
    if (url != null && url.isNotEmpty) return _downloadWallpaper(url);
    final data = await rootBundle.load(_fallbackAsset);
    return data.buffer.asUint8List();
  }

  bool _isPhoneLayout() {
    if (!RuntimePlatform.isMobile) return false;
    return MediaQuery.sizeOf(context).width < AppBreakpoints.narrow;
  }

  bool get _revealDownloadOnHover => RuntimePlatform.isDesktop;

  bool get _downloadByLongPress => RuntimePlatform.isMobile;

  Future<void> _downloadCurrentImage() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    HapticFeedback.mediumImpact();
    try {
      final bytes = await _currentImageBytes();
      final name =
          'astral-wallpaper-${DateTime.now().millisecondsSinceEpoch}${_imageExt()}';
      if (_isPhoneLayout()) {
        final tmp = await getTemporaryDirectory();
        final file = File(p.join(tmp.path, name));
        await file.writeAsBytes(bytes, flush: true);
        await Share.shareXFiles([XFile(file.path)], text: 'Astral 壁纸');
        return;
      }
      final ext = _imageExt().replaceFirst('.', '');
      final path = await FilePicker.platform.saveFile(
        dialogTitle: '保存壁纸',
        fileName: name,
        type: FileType.custom,
        allowedExtensions: [ext],
        bytes: bytes,
        lockParentWindow: true,
      );
      if (path == null || path.isEmpty) return;
      if (RuntimePlatform.isDesktop) {
        await File(path).writeAsBytes(bytes, flush: true);
      }
      if (!mounted) return;
      showAppToast(context, RuntimePlatform.isMobile ? '已保存' : '已保存到 $path');
    } catch (e) {
      appLogger.w('[SceneryCard] 操作失败', error: e);
      if (!mounted) return;
      showAppToast(context, '下载失败');
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  Widget _buildBackground() {
    final bytes = _wallpaperBytes;
    if (bytes != null && bytes.isNotEmpty) {
      // 限制解码分辨率，避免全分辨率壁纸占用内存。
      final dpr = MediaQuery.maybeOf(context)?.devicePixelRatio ?? 2;
      final cacheW = (MediaQuery.sizeOf(context).width * dpr).round();
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: cacheW,
        errorBuilder: (context, error, stackTrace) => _buildFallback(),
      );
    }
    return _buildFallback();
  }

  Widget _buildFallback() {
    return Image.asset(
      _fallbackAsset,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                context.astralPalette.accent.withValues(alpha: 0.55),
                context.astralPalette.canvas,
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Watch((context) {
      final today = DateTime.now();
      final festival = getIt<SettingsState>().festivalEggEnabled.value
          ? FestivalCalendar.resolve(today)
          : null;
      return _buildCard(
        context,
        festival,
        festival?.greetingFor(today, name: widget.username) ?? '',
      );
    });
  }

  Widget _buildCard(
    BuildContext context,
    Festival? festival,
    String festivalGreeting,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final showDownloadButton =
        _revealDownloadOnHover && (_hovering || _downloading);

    Widget card = ClipRRect(
      borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildBackground(),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x00000000),
                  Color(0x66000000),
                  Color(0xB3000000),
                ],
                stops: [0.35, 0.72, 1],
              ),
            ),
          ),
          if (festival != null)
            Positioned.fill(
              child: FestivalParticles(
                mood: festival.mood,
                color: festival.color,
              ),
            ),
          if (festival != null)
            Positioned(
              top: 12,
              left: 16,
              child: FestivalBadge(
                festival: festival,
                userName: widget.username,
              ),
            ),
          Positioned(
            top: 10,
            right: 10,
            child: IgnorePointer(
              ignoring: !showDownloadButton,
              child: AnimatedOpacity(
                duration: AppDimensions.motionBase,
                opacity: showDownloadButton ? 1 : 0,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.38),
                  shape: const CircleBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: IconButton(
                    tooltip: '下载当前图片',
                    onPressed: _downloading ? null : _downloadCurrentImage,
                    icon: _downloading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.download_rounded,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: AnimatedOpacity(
              duration: AppDimensions.motionPage,
              opacity: _textLoading ? 0.55 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (festival != null) ...[
                    Row(
                      children: [
                        Icon(festival.icon, size: 15, color: festival.color),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${festival.name} · $festivalGreeting',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.94),
                              fontWeight: FontWeight.w700,
                              shadows: const [
                                Shadow(blurRadius: 8, color: Color(0x66000000)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  Text(
                    _title,
                    style: textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                      height: 1.2,
                      shadows: const [
                        Shadow(blurRadius: 12, color: Color(0x66000000)),
                      ],
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _subtitle,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.88),
                      height: 1.35,
                      shadows: const [
                        Shadow(blurRadius: 8, color: Color(0x66000000)),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    if (_downloadByLongPress) {
      card = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: _downloading ? null : _downloadCurrentImage,
        child: card,
      );
    }

    if (_revealDownloadOnHover) {
      card = MouseRegion(
        onEnter: (_) => setState(() => _hovering = true),
        onExit: (_) => setState(() => _hovering = false),
        child: card,
      );
    }

    return card;
  }
}
