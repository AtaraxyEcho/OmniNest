part of 'mobile_sample_kit.dart';

/// 样例 .photo-mosaic：1.45fr 1fr 1fr 三列 × 两行 120、gap 5、圆角 19；
/// 首格跨两行特写、第四格跨两列；tiles 恰为 4 张，多余由调用方截断。
class SamplePhotoMosaic extends StatelessWidget {
  const SamplePhotoMosaic({required this.tiles, super.key});

  /// 恰取 4 条：(url, overlay 可选如 +N, onTap)。
  final List<({String? url, Widget? overlay, VoidCallback? onTap})> tiles;

  @override
  Widget build(BuildContext context) {
    final list = tiles.take(4).toList();
    Widget tile(int index, {double? width, double? height}) {
      final data = list.length > index ? list[index] : null;
      return InkWell(
        onTap: data?.onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (data?.url != null && data!.url!.isNotEmpty)
              _SampleNetworkImage(url: data.url!)
            else
              const ColoredBox(color: _mediaPlaceholder),
            if (data?.overlay != null) Positioned.fill(child: data!.overlay!),
          ],
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 5.0;
          const rowHeight = 120.0;
          // 1.45fr : 2fr 用 flex 表达并交给布局引擎分配：手算宽度在
          // 浮点累加下会溢出数像素（Row overflowed 5px 的根因）。
          return SizedBox(
            height: rowHeight * 2 + gap,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 145,
                  child: SizedBox(height: rowHeight * 2 + gap, child: tile(0)),
                ),
                const SizedBox(width: gap),
                Expanded(
                  flex: 200,
                  child: Column(
                    children: [
                      SizedBox(
                        height: rowHeight,
                        child: Row(
                          children: [
                            Expanded(child: tile(1)),
                            const SizedBox(width: gap),
                            Expanded(child: tile(2)),
                          ],
                        ),
                      ),
                      const SizedBox(height: gap),
                      SizedBox(height: rowHeight, child: tile(3)),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 样例 .series-badge：左上角玻璃胶囊 mono 徽标（7px 语义档·字距 1）。
class SampleSeriesBadge extends StatelessWidget {
  const SampleSeriesBadge({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(7),
      child: MobileEnvBlur(
        sigma: 8,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: _onArtworkBadgeFill,
            borderRadius: BorderRadius.circular(7),
            // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
            border: Border.all(color: _onArtworkHairline),
          ),
          child: Text(
            label.toUpperCase(),
            style: const TextStyle(
              fontSize: AppTypography.labelFloor,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w700,
              // polarity-stable：压在影像上，对比由图片本身提供，两极性同值
              color: _onArtworkIcon,
            ),
          ),
        ),
      ),
    );
  }
}
