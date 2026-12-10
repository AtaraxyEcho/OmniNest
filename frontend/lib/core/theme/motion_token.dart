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

  /// 液态玻璃底栏选中水滴滑块弹簧时长（原型 `.nav-glider` 620ms）。
  static const navBeadSpring = Duration(milliseconds: 620);

  /// 液态玻璃底栏图标抬升回弹时长（原型 `.bottom-nav button > span` 500ms）。
  static const navIconBounce = Duration(milliseconds: 500);

  /// 液态玻璃水纹折射呼吸周期（兼容常量）。
  static const liquidRipple = Duration(seconds: 14);

  /// 液态玻璃交互折射脉冲阻尼回落时长（原型 `liquidRefract.ts` `D = 900ms`）。
  static const liquidPulse = Duration(milliseconds: 900);

  /// 液态玻璃底栏水滴滑块果冻拉伸回弹时长（原型 `liquidRefract.ts` `760ms`）。
  static const navBeadJelly = Duration(milliseconds: 760);

  /// 液态玻璃底栏长按激活拖拽阈值（原型 `liquidRefract.ts:184` `280ms`）。
  static const navDragHold = Duration(milliseconds: 280);

  /// 液态玻璃底栏长按拖拽抬升/落位过渡时长（原型 `liquid.css` `300ms`）。
  static const navDragLift = Duration(milliseconds: 300);

  /// 迷你播放器横滑切歌回弹时长（原型 `liquid.css` `.mini-main` `500ms`）。
  static const miniSwipeReturn = Duration(milliseconds: 500);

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

  /// 液态玻璃底栏水滴滑块过冲弹簧曲线（原型 `cubic-bezier(.34, 1.45, .5, 1)`）。
  static const navBeadCurve = Cubic(0.34, 1.45, 0.5, 1.0);

  /// 液态玻璃底栏图标抬升弹簧曲线（原型 `cubic-bezier(.34, 1.6, .5, 1)`）。
  static const navIconBounceCurve = Cubic(0.34, 1.6, 0.5, 1.0);

  /// 液态玻璃水滴长按抬升变形曲线（原型 `cubic-bezier(.2, .9, .3, 1.25)`）。
  static const navDragCurve = Cubic(0.20, 0.90, 0.30, 1.25);

  /// 迷你播放器横滑切歌回弹曲线（原型 `cubic-bezier(.2, 1.1, .3, 1)`）。
  static const miniSwipeCurve = Cubic(0.20, 1.10, 0.30, 1.0);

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
