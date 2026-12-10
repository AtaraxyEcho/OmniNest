import 'package:material_ui/material_ui.dart';
import 'package:omninest/app/theme/app_typography.dart';
import 'package:omninest/app/theme/mobile_env_palette.dart';
import 'package:omninest/core/theme/motion_token.dart';

/// 左滑动作槽的 `--accent-strong` 档：样例在暗态未定义该变量、走 `foundation.css:90`
/// 的 `#5f7a62` 回退，浅态由 `light.css:125` 覆写为 `#3d6b2a`。
///
/// 与 `actionFill`（主操作钮的强调色填充 + 深字）不是同一角色：动作槽是深底白字，
/// 两极都保持白字，因此不并入强调色表。
const Color _swipeActionFillDark = Color(0xFF5F7A62);
const Color _swipeActionFillLight = Color(0xFF3D6B2A);

/// 危险动作槽底色：样例 `foundation.css:91` 写死 `#c35a5a` 两极同值，
/// 不用 `statusDanger`（那是正文/图标用的浅红，深底白字读不出）。
const Color _swipeDangerFill = Color(0xFFC35A5A);

/// 移动端列表行左滑快捷动作定义（对齐原型 `SwipeRow`）。
class MobileSwipeAction {
  const MobileSwipeAction({
    required this.label,
    required this.onPressed,
    this.destructive = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool destructive;
}

/// 移动端通用左滑快捷动作行（对应原型 `src/mobile/kit.tsx` `SwipeRow`）。
///
/// 水平位移超过纵向 1.4 倍后锁定横滑，露出右侧每项 72dp 的动作槽；
/// 展开态点击主体立即收回并拦截透传点击，避免误触发行点击。
class MobileSwipeRow extends StatefulWidget {
  const MobileSwipeRow({required this.actions, required this.child, super.key});

  final List<MobileSwipeAction> actions;
  final Widget child;

  @override
  State<MobileSwipeRow> createState() => _MobileSwipeRowState();
}

class _MobileSwipeRowState extends State<MobileSwipeRow> {
  static const double _actionWidth = 72;

  /// 样例 `detail.css:169` 给 `.m-swipe` 单独定 16px 圆角并裁切，
  /// 动作槽与主体一起被裁，展开时不会在行两端露出直角。
  static const double _cornerRadius = 16;

  double _offset = 0;
  bool _dragging = false;

  double get _maxExtent => widget.actions.length * _actionWidth;

  void _close() {
    if (_offset != 0) {
      setState(() => _offset = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.actions.isEmpty) {
      return widget.child;
    }
    final env = context.env;
    final maxExtent = _maxExtent;
    final revealed = _dragging || _offset != 0;
    final accentStrongFill =
        env.brightness == Brightness.light
            ? _swipeActionFillLight
            : _swipeActionFillDark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(_cornerRadius),
      child: Stack(
        children: [
          Positioned.fill(
            child: Visibility(
              visible: revealed,
              maintainState: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (final action in widget.actions)
                    SizedBox(
                      width: _actionWidth,
                      height: double.infinity,
                      child: Material(
                        color:
                            action.destructive
                                ? _swipeDangerFill
                                : accentStrongFill,
                        child: InkWell(
                          onTap: () {
                            _close();
                            action.onPressed();
                          },
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              child: Text(
                                action.label,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: AppTypography.bodySmall,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          AnimatedContainer(
            duration:
                _dragging
                    ? Duration.zero
                    : MotionToken.reduced(context, MotionToken.pageSwitch),
            curve: MotionToken.easeOutMobile,
            transform: Matrix4.translationValues(_offset, 0, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: (_) => setState(() => _dragging = true),
              onHorizontalDragUpdate: (details) {
                final next = (_offset + details.delta.dx).clamp(
                  -maxExtent - 16,
                  0.0,
                );
                setState(() => _offset = next);
              },
              onHorizontalDragEnd: (_) {
                setState(() {
                  _dragging = false;
                  _offset = _offset < -maxExtent / 2 ? -maxExtent : 0;
                });
              },
              onHorizontalDragCancel: () {
                setState(() {
                  _dragging = false;
                  _offset = _offset < -maxExtent / 2 ? -maxExtent : 0;
                });
              },
              onTap: _offset != 0 ? _close : null,
              child: AbsorbPointer(
                absorbing: _offset != 0,
                child: ColoredBox(
                  color: revealed ? env.stageSolid : Colors.transparent,
                  child: widget.child,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
