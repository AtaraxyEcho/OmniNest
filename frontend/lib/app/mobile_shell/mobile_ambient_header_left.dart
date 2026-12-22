import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/appearance/application/desktop_appearance_controller.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/feedback/omni_haptic.dart';
import 'package:omninest/core/widgets/backdrop_visual_scope.dart';
import 'package:omninest/core/widgets/mobile_ui.dart';
import 'package:omninest/core/widgets/omni_icons.dart';
import 'package:omninest/features/portal/portal_ui.dart';
import 'package:omninest/features/portal/portal_weather.dart';

/// 四空间顶栏左上角无框衬线日期与天气标头（严格对齐原型 `App.tsx:AmbientHeaderLeft` 与 `polish.css:149-183`）。
///
/// 原型已移除左上角重复时钟（与系统状态栏时间重复），改为：
/// - 左侧 `40px` Instrument Serif 当日数字（`.amb-daynum`）；
/// - 右侧两行：有天气时显示 `月 · 周几` + `[天气图标 13.5] 温度 天况`，无天气时优雅回退为 `完整月份` + `完整星期`；
/// - 点击后弹出天气详情面板（全透明无框，直接浮在原始壁纸之上）。
class MobileAmbientHeaderLeft extends ConsumerStatefulWidget {
  const MobileAmbientHeaderLeft({super.key});

  @override
  ConsumerState<MobileAmbientHeaderLeft> createState() =>
      _MobileAmbientHeaderLeftState();
}

class _MobileAmbientHeaderLeftState
    extends ConsumerState<MobileAmbientHeaderLeft> {
  Timer? _ticker;
  DateTime _now = DateTime.now();

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (!mounted) return;
      final next = DateTime.now();
      if (next.day != _now.day || next.month != _now.month) {
        setState(() => _now = next);
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final env = context.env;
    final backdropVisual = BackdropVisualScope.of(context);
    final weather = ref.watch(realtimeWeatherProvider).asData?.value;
    final fahrenheit = ref.watch(
      desktopAppearanceProvider.select((value) => value.weatherFahrenheit),
    );
    final locale = Localizations.localeOf(context);
    final localeTag = locale.toLanguageTag();
    final isZh = locale.languageCode == 'zh';

    final dayNum = '${_now.day}';
    final monthShort =
        isZh
            ? '${_now.month}月'
            : DateFormat.MMM('en_US').format(_now).toUpperCase();
    final monthLong =
        isZh
            ? DateFormat.MMMM('zh_CN').format(_now)
            : DateFormat.MMMM('en_US').format(_now).toUpperCase();
    final wdShort =
        isZh
            ? DateFormat.E('zh_CN').format(_now)
            : DateFormat.E('en_US').format(_now).toUpperCase();
    final wdLong = DateFormat.EEEE(localeTag).format(_now);

    final hasWx =
        weather != null && weather.updateTime.isNotEmpty && !weather.isDegraded;
    final wxTemp =
        hasWx
            ? '${formatWeatherTempValue(weather.temp, fahrenheit: fahrenheit)}°'
            : '';
    final wxCond = hasWx ? weather.text : '';
    final line1 = hasWx ? '$monthShort · $wdShort' : monthLong;

    final inkColor = backdropVisual.floatingInk(env, topZone: true);
    final mutedColor = backdropVisual.floatingMutedInk(env, topZone: true);
    final shadows = backdropVisual.floatingShadows(env, topZone: true);
    final semanticLabel =
        hasWx
            ? '$dayNum $line1 · $wxTemp $wxCond'
            : '$dayNum $monthLong $wdLong';

    return MobilePressable(
      semanticLabel: semanticLabel,
      pressedScale: 0.97,
      pressedOpacity: 0.62,
      onTap: () {
        OmniHaptic.tap();
        unawaited(
          showWeatherDetailSheet(
            context,
            weather: weather ?? WeatherData.empty(),
          ),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 2, 10, 2),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              MediaQuery.withNoTextScaling(
                child: Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    dayNum,
                    maxLines: 1,
                    style: TextStyle(
                      fontFamily: AppTypography.serifFamily,
                      fontFamilyFallback: AppTypography.serifFamilyFallback,
                      fontSize: AppTypography.ambientDayNum,
                      fontWeight: FontWeight.w400,
                      height: 0.8,
                      letterSpacing: -1.2,
                      fontFeatures: const <FontFeature>[
                        FontFeature.liningFigures(),
                      ],
                      color: inkColor,
                      shadows: shadows,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      line1,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmall,
                        fontWeight: FontWeight.w600,
                        height: 1.1,
                        letterSpacing: 0.3,
                        color: inkColor.withValues(alpha: 0.92),
                        shadows: shadows,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (hasWx)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          OmniIcon(
                            icon: OmniIcons.weatherFor(
                              int.tryParse(weather.icon) ?? -1,
                            ),
                            size: 13.5,
                            color: inkColor.withValues(alpha: 0.88),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            wxTemp,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: AppTypography.bodySmall,
                              fontWeight: FontWeight.w600,
                              height: 1.12,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: inkColor,
                              shadows: shadows,
                            ),
                          ),
                          if (wxCond.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                wxCond,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w500,
                                  height: 1.12,
                                  color: mutedColor,
                                  shadows: shadows,
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                    else
                      Text(
                        wdLong,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppTypography.bodySmall,
                          fontWeight: FontWeight.w500,
                          height: 1.12,
                          color: mutedColor,
                          shadows: shadows,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
