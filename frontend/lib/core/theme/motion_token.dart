import 'package:material_ui/material_ui.dart';

/// 全局动画时长与曲线常量，所有动画引用此文件，不硬编码。
/// 参考标准：Material Design 3、Apple HIG、Linear/Stripe/Vercel。
class MotionToken {
  const MotionToken._();

  // ── 时长 ─────────────────────────────────────────────────────────

  /// hover、toggle、颜色切换
  static const fast = Duration(milliseconds: 150);

  /// 页面切换、面板展开
  static const normal = Duration(milliseconds: 300);

  /// 阅读器和工作台页面切换
  static const pageSwitch = Duration(milliseconds: 220);

  /// 单元素入场
  static const slow = Duration(milliseconds: 400);

  /// stagger 总时长
  static const stagger = Duration(milliseconds: 900);

  /// 图表数据动画
  static const chart = Duration(milliseconds: 800);

  /// 数值计数的滚动动画
  static const counter = Duration(milliseconds: 600);

  /// 播放器中央动作闪现（样例 `.v-flash` 的 .7s）：播放/暂停时的一次性
  /// 图标提示，不是交互反馈，所以不占 <320ms 的交互预算。
  static const playerFlash = Duration(milliseconds: 700);

  /// 桌面细环加载指示器的旋转周期（样例 `.spinner` 1s 一圈的近似值）。
  static const spinner = Duration(milliseconds: 900);

  // ── 移动端适配原型专属时长常量（供 MotionToken.reduced 消费）────────

  /// 移动端按下缩放反馈（原型 180ms）。
  static const press = Duration(milliseconds: 180);

  /// 移动端气泡提示弹出入场（原型 `.m-toast` l-pop 280ms）。
  static const toastPop = Duration(milliseconds: 280);

  /// 标签页内容入场（原型 `.tab-body` tab-in 420ms）。
  static const tabEnter = Duration(milliseconds: 420);

  /// 移动端视频播放器入场 / 退场（原型 `media.css:102-103` 250ms / 200ms）。
  static const mobileVideoEnter = Duration(milliseconds: 250);
  static const mobileVideoExit = Duration(milliseconds: 200);

  /// 底部抽屉入场（原型 280ms）。
  static const sheetEnter = Duration(milliseconds: 280);

  /// 底部抽屉退场（原型 polish.css:25-27 m-sheet-out 250ms）。
  static const sheetExit = Duration(milliseconds: 250);

  /// 移动端四空间方向性切换（原型 240ms）。
  static const spaceSwitch = Duration(milliseconds: 240);

  /// 移动端平板/横屏四空间序贯切换（原型 `--motion-t: .4s`）。
  static const mobileSpaceTablet = Duration(milliseconds: 400);

  /// 移动端模块页与沉浸浮层入场（原型 `--motion-t: .4s`）。
  static const mobilePushEnter = Duration(milliseconds: 400);

  /// 移动端模块页退场与轻浮层/详情切换（原型 `--motion-t-fast: .3s`）。
  static const mobilePushExit = Duration(milliseconds: 300);

  /// 平板侧轨弹簧激活滑块（`tablet-v2.css:367` 360ms）与微交互（180ms/280ms）。
  static const tabletRailGlider = Duration(milliseconds: 360);
  static const tabletRailIcon = Duration(milliseconds: 280);
  static const tabletPlayerToggle = Duration(milliseconds: 360);
  static const tabletDialogEnter = Duration(milliseconds: 300);
  static const tabletDialogExit = Duration(milliseconds: 220);

  /// 光学液态玻璃底栏选中舱位滑移时长（样例 `.optical-active-pill` 420ms）。
  static const opticalPillGlide = Duration(milliseconds: 420);

  /// 药丸滑移按跨越的舱位数分档（样例 `setActiveTab`：跨 1 格 370ms、2 格 440ms、≥3 格 500ms）。
  static const opticalPillGlideNear = Duration(milliseconds: 370);
  static const opticalPillGlideMid = Duration(milliseconds: 440);
  static const opticalPillGlideFar = Duration(milliseconds: 500);

  /// 光学水滴形态过渡时长（样例 `.optical-droplet` 240ms）。
  static const opticalDropletMorph = Duration(milliseconds: 240);

  /// 光学水滴长按抬升为放大镜的过渡时长（样例 `.is-long-pressing` 280ms）。
  static const opticalLensMorph = Duration(milliseconds: 280);

  /// 光学底栏长按进入拖拽预览的阈值（样例 220ms）。
  static const opticalLongPressHold = Duration(milliseconds: 220);

  /// 水滴切页滑移关键帧时长（样例 `droplet-glide-near` 420ms / `droplet-glide-far` 520ms）。
  static const opticalGlideNear = Duration(milliseconds: 420);
  static const opticalGlideFar = Duration(milliseconds: 520);

  /// 水滴滑移清透材质撤回延迟（样例 `setTimeout(..., far ? 530 : 430)`）。
  static const opticalGlideNearHold = Duration(milliseconds: 430);
  static const opticalGlideFarHold = Duration(milliseconds: 530);

  /// 水滴滑移时的焦散扫光时长（样例 `droplet-caustic-sweep` 440ms）。
  static const opticalCausticSweep = Duration(milliseconds: 440);

  /// 光学水滴落位回弹保持时长（样例 `is-settling` 140ms）。
  static const opticalSettleHoldTap = Duration(milliseconds: 140);

  /// 光学底栏拖拽期间松开后撤掉抬升态的延迟（样例 120ms）。
  static const opticalDragRelease = Duration(milliseconds: 120);

  /// 长按拖拽时镜片拉伸的回落延迟（样例 80ms）。
  static const opticalScrubVelocityReset = Duration(milliseconds: 80);

  /// 光学底栏整体抬升缩放过渡（样例 `.optical-glass` 120ms）。
  static const opticalDockLift = Duration(milliseconds: 120);

  /// 光学底栏舱位按压缩放（样例 `.dock-tab` 200ms）。
  static const opticalTabPress = Duration(milliseconds: 200);

  /// 光学底栏图标与标签的选中形变（样例 320ms / 280ms）与墨色切换（样例 200ms）。
  static const opticalTabIcon = Duration(milliseconds: 320);
  static const opticalTabLabel = Duration(milliseconds: 280);
  static const opticalTabInk = Duration(milliseconds: 200);

  /// 舱位图标不透明度过渡（样例 `.dock-tab-icon` opacity 180ms）。
  static const opticalTabIconOpacity = Duration(milliseconds: 180);

  /// 新选中舱位的进入关键帧（样例 `tab-icon-enter` 380ms / `tab-label-enter` 340ms）。
  static const opticalTabEnterIcon = Duration(milliseconds: 380);
  static const opticalTabEnterLabel = Duration(milliseconds: 340);

  /// 进入动效播完后摘掉状态类的延迟（样例 `setTimeout(..., 400)`）。
  static const opticalTabEnterHold = Duration(milliseconds: 400);

  /// 跨多格时中间舱位被「扫过」的逐格延迟与保持时长（样例 `is-swept`）。
  static const opticalTabSweptDelay = Duration(milliseconds: 65);
  static const opticalTabSweptHold = Duration(milliseconds: 160);

  /// 光学迷你播放器按压倾斜过渡（样例 `.mini-player-glass` 260ms）。
  static const opticalMiniPress = Duration(milliseconds: 260);

  /// 迷你播放器播控按压后撤掉倾斜态的保持时长（样例 150ms）。
  static const opticalMiniPressHold = Duration(milliseconds: 150);

  /// 播控光晕按压缩拢（样例 `:active::before` 100ms）、取消淡出（160ms）与释放扩散（480ms）。
  static const opticalBloomPress = Duration(milliseconds: 100);
  static const opticalBloomFadeOut = Duration(milliseconds: 160);
  static const opticalBloomRelease = Duration(milliseconds: 480);

  /// 播控图标按压回弹（样例 300ms）。
  static const opticalIconPop = Duration(milliseconds: 300);

  /// 迷你播放器横滑切歌：旧曲划出（样例 140ms）与对侧涌入（样例 240ms）。
  static const opticalSwipeOut = Duration(milliseconds: 140);
  static const opticalSwipeIn = Duration(milliseconds: 240);

  /// 进度条宽度过渡（样例 `.mini-progress-fill` 240ms）。
  static const opticalProgress = Duration(milliseconds: 240);

  /// 播放态封面回落（样例 `#mini-track-cover` 380ms / 投影 360ms）与抬升（`.is-playing` 480ms / 投影 440ms）。
  static const opticalCoverRest = Duration(milliseconds: 380);
  static const opticalCoverLift = Duration(milliseconds: 480);
  static const opticalCoverShadowRest = Duration(milliseconds: 360);
  static const opticalCoverShadowLift = Duration(milliseconds: 440);

  /// 均衡器显隐（样例 `.mini-eq` opacity 220ms / transform 240ms）。
  static const opticalEqFade = Duration(milliseconds: 220);
  static const opticalEqSpread = Duration(milliseconds: 240);

  /// 均衡器三条柱的脉冲周期与起播延迟（样例 `eq-pulse` 780 / 620 / 860ms alternate）。
  static const opticalEqPulseA = Duration(milliseconds: 780);
  static const opticalEqPulseB = Duration(milliseconds: 620);
  static const opticalEqPulseC = Duration(milliseconds: 860);
  static const opticalEqPulseDelayB = Duration(milliseconds: 180);
  static const opticalEqPulseDelayC = Duration(milliseconds: 320);

  /// 底部环境光晕的色相与强度过渡（样例 `::after` background 420ms / opacity 280ms）。
  static const opticalAmbientHue = Duration(milliseconds: 420);
  static const opticalAmbientFade = Duration(milliseconds: 280);

  /// 开关拨杆与轻量弹簧（原型 250ms）。
  static const spring = Duration(milliseconds: 250);

  /// 列表前 8 行错峰上浮单行时长（原型 340ms）。
  static const listRise = Duration(milliseconds: 340);

  /// 循环模式按钮旋转入场（原型 350ms）。
  static const modePop = Duration(milliseconds: 350);

  /// 滑动选择丸与标签页内容入场（原型 420ms）。
  static const inkSlide = Duration(milliseconds: 420);

  /// 照片从缩略图展开到沉浸查看器（原型 460ms）。
  static const photoViewerEnter = Duration(milliseconds: 460);

  /// 照片查看器缩回来源缩略图（原型 360ms）。
  static const photoViewerExit = Duration(milliseconds: 360);

  /// 播放器红心弹跳动画（原型 550ms）。
  static const heartPop = Duration(milliseconds: 550);

  /// 播放器红心涟漪外扩与封面暂停缩放（原型 600ms）。
  static const coverPause = Duration(milliseconds: 600);

  /// 滚动歌词当前行平滑缩放与明度过渡（<320ms 交互预算内）。
  static const lyricLineScale = Duration(milliseconds: 280);

  /// 滚动歌词浏览准星淡入淡出。
  static const lyricScrollGuide = Duration(milliseconds: 180);

  /// Hero 封面 Ken Burns 慢速呼吸周期（原型 32s）。
  static const ambientDrift = Duration(seconds: 32);

  /// Places Hero 图片切换入场（样例 `.mph-hero-in` 800ms）。
  static const placesHeroImageEnter = Duration(milliseconds: 800);

  /// Places Hero 文案入场（样例 `.mph-rise` 500ms）。
  static const placesHeroCopyEnter = Duration(milliseconds: 500);

  /// Places 地点胶囊居中滚动。
  static const placesChipScroll = Duration(milliseconds: 300);

  /// Places Hero 当前页指示点宽度过渡（原型 300ms）。
  static const placesDotSlide = Duration(milliseconds: 300);

  /// Globe 航线单段飞行（样例 2.6s）。
  static const globeRouteLeg = Duration(milliseconds: 2600);

  /// Globe 航线站点停留（样例 800ms）。
  static const globeRoutePause = Duration(milliseconds: 800);

  /// Globe 地点脉冲环周期（样例 ping 2.4s）。
  static const globePinPulse = Duration(milliseconds: 2400);

  /// 媒体库、影院 Hero 与相册漫游长周期 Ken Burns 平移缩放（原型 40s）。
  static const kenBurns = Duration(seconds: 40);

  /// 根据当前无障碍设置解析动画时长。
  static Duration resolve(BuildContext context, Duration duration) {
    // 只订阅 disableAnimations 的精细节点，避免窗口缩放/软键盘变化触发重建。
    return (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
        ? Duration.zero
        : duration;
  }

  /// 在尚未建立组件上下文时根据平台无障碍设置解析动画时长。
  static Duration resolveForPlatform(Duration duration) {
    return prefersReducedOnPlatform() ? Duration.zero : duration;
  }

  /// 在尚未建立组件上下文时判断平台是否要求关闭动画。
  ///
  /// 给 `initState` 里就要决定「直接落终态还是播一遍」的控制器用：
  /// 那时读 `MediaQuery` 依赖还太早。
  static bool prefersReducedOnPlatform() {
    return WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .disableAnimations;
  }

  /// 统一的减弱动效判定：当前上下文是否要求关闭动画。
  ///
  /// 壳层与状态族的动画必须经此判定决定时长与过渡，调用点不得再散落
  /// 各自的 Duration.zero 分支。
  static bool prefersReduced(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context);
  }

  /// 减弱动效下的时长出口：要求关闭动画时返回零时长，否则返回标准时长。
  ///
  /// 零时长只取消过渡过程，不改变动画结束后的最终视觉状态。
  static Duration reduced(BuildContext context, Duration duration) {
    return prefersReduced(context) ? Duration.zero : duration;
  }

  // ── 曲线 ─────────────────────────────────────────────────────────

  /// 主曲线 — 出场/入场通用（Material 3 standard easing）
  static const curve = Curves.easeOutCubic;

  /// 阅读器页面切换曲线，较短位移下保持干净收束
  static const pageCurve = Curves.easeOutQuart;

  /// 页面切换出场曲线（稍快）
  static const curveIn = Curves.easeInCubic;

  /// 移动端轻快回弹入场曲线（原型 `--m-ease-out: cubic-bezier(.22, .8, .24, 1)`）。
  static const easeOutMobile = Cubic(0.22, 0.8, 0.24, 1.0);

  /// 移动端收起退场曲线（原型 `--m-ease-in: cubic-bezier(.4, 0, 1, 1)`）。
  static const easeInMobile = Cubic(0.4, 0.0, 1.0, 1.0);

  /// 移动端页面退场主缓动（原型 `--motion-ease-out: cubic-bezier(.4, 0, .6, 1)`）。
  static const mobileExitCurve = Cubic(0.4, 0.0, 0.6, 1.0);

  /// 移动端滑动丸 / Tab 切页 / 共享元素主缓动（原型 `--m-ease: cubic-bezier(.32, .72, 0, 1)`）。
  static const easeSmooth = Cubic(0.32, 0.72, 0.0, 1.0);

  /// 移动端开关拨杆弹簧曲线（原型 `--m-spring: cubic-bezier(.34, 1.4, .64, 1)`）。
  static const springCurve = Cubic(0.34, 1.4, 0.64, 1.0);

  /// 光学底栏选中舱位过冲弹簧（样例 `cubic-bezier(.28, 1.32, .48, 1)`）。
  static const opticalPillCurve = Cubic(0.28, 1.32, 0.48, 1.0);

  /// 光学水滴常态形变与舱位按压回弹（样例 `cubic-bezier(.22, 1.4, .36, 1)`）。
  static const opticalDropletCurve = Cubic(0.22, 1.4, 0.36, 1.0);

  /// 光学水滴长按抬升为放大镜（样例 `cubic-bezier(.22, 1.48, .36, 1)`）。
  static const opticalLensCurve = Cubic(0.22, 1.48, 0.36, 1.0);

  /// 光学底栏整体抬升缩放（样例 `cubic-bezier(.2, .9, .3, 1)`）。
  static const opticalDockLiftCurve = Cubic(0.20, 0.90, 0.30, 1.0);

  /// 光学图标选中/回弹形变（样例 `cubic-bezier(.34, 1.56, .64, 1)`）。
  static const opticalIconPopCurve = Cubic(0.34, 1.56, 0.64, 1.0);

  /// 光学底栏标签选中形变（样例 `cubic-bezier(.34, 1.45, .64, 1)`）。
  static const opticalTabLabelCurve = Cubic(0.34, 1.45, 0.64, 1.0);

  /// 水滴滑移关键帧与焦散扫光的分段缓动（样例 `cubic-bezier(.22, 1, .36, 1)`）。
  static const opticalGlideCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  /// 新选中舱位图标进入（样例 `tab-icon-enter` `cubic-bezier(.22, 1.45, .36, 1)`）。
  static const opticalTabEnterIconCurve = Cubic(0.22, 1.45, 0.36, 1.0);

  /// 新选中舱位标签进入（样例 `tab-label-enter` `cubic-bezier(.22, 1.35, .36, 1)`）。
  static const opticalTabEnterLabelCurve = Cubic(0.22, 1.35, 0.36, 1.0);

  /// 播放态封面抬升（样例 `.is-playing` `cubic-bezier(.22, 1.08, .36, 1)`）。
  static const opticalCoverLiftCurve = Cubic(0.22, 1.08, 0.36, 1.0);

  /// 播放态封面回落（样例 `#mini-track-cover` `cubic-bezier(.25, .8, .25, 1)`）。
  static const opticalCoverRestCurve = Cubic(0.25, 0.80, 0.25, 1.0);

  /// 迷你播放器按压倾斜（样例 `cubic-bezier(.22, 1.35, .36, 1)`）。
  static const opticalMiniPressCurve = Cubic(0.22, 1.35, 0.36, 1.0);

  /// 迷你播放器横滑对侧涌入（样例 `cubic-bezier(.22, 1.15, .36, 1)`）。
  static const opticalSwipeCurve = Cubic(0.22, 1.15, 0.36, 1.0);

  /// 播控光晕释放扩散（样例 `cubic-bezier(.16, 1, .3, 1)`）。
  static const opticalBloomCurve = Cubic(0.16, 1.0, 0.30, 1.0);

  /// 平板侧轨弹簧滑块曲线（`tablet.css:288` `cubic-bezier(.22, 1.12, .36, 1)`）。
  static const tabletRailCurve = Cubic(0.22, 1.12, 0.36, 1.0);

  /// 平板居中弹窗退场曲线（`tablet.css:126` `cubic-bezier(.4, 0, .9, .4)`）。
  static const tabletDialogExitCurve = Cubic(0.4, 0.0, 0.9, 0.4);

  // ── 位移 ─────────────────────────────────────────────────────────

  /// 桌面端页面切换上滑距离
  static const slideDesktop = Offset(0, 0.03);

  /// 移动端页面切换上滑距离
  static const slideMobile = Offset(0, 0.05);

  /// 内容入场上滑距离
  static const slideContent = Offset(0, 0.08);

  // ── Stagger 参数 ─────────────────────────────────────────────────

  /// 每个元素的动画时长占比（占 controller 时长）
  static const double elementExtent = 0.35;

  /// 元素间的交错延迟占比
  static const double elementStagger = 0.08;

  /// 计算第 [index] 个元素的 stagger 延迟。
  ///
  /// [total] 非正数时没有可分配的间隔，直接返回零延迟，避免整除崩溃。
  static Duration staggerDelay(int index, {required int total}) {
    if (total <= 0 || index <= 0) {
      return Duration.zero;
    }
    return Duration(milliseconds: (stagger.inMilliseconds * index) ~/ total);
  }
}
