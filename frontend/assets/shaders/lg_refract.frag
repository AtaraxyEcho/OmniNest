#version 460 core
#include <flutter/runtime_effect.glsl>

// ImageFilter.shader 契约：首个 uniform 必须为 vec2（引擎写入绑定纹理物理尺寸），
// 首个 sampler2D 为背景滤镜输入纹理。
//
// 严格对齐最新版样例 `home_optical_liquid_glass (1).html` 的 `buildRoundedRectRefractionMap`
// 与 `#optical-bevel-refract`(scale=16) / `#mini-player-bevel-refract`(scale=14)：
// - 统一采用圆角矩形 SDF，仅在最外 10dp 窄环带（bezel = min(10, min(w,h)*0.30)）内位移；
// - 边缘 1.5dp 内平滑归零（edgeFade = clamp(depth / 1.5dp, 0, 1)），幅度曲线为
//   pow(sin(t * pi/2), 1.45) * edgeFade，沿外法线向外取样（三通道同位移）；
// - 支持单 Pass 饱和/亮度调整；与外层 `ImageFilter.blur` 组合时按样例顺序先折射再高斯模糊。
uniform vec2 uSize;
uniform vec2 uWidgetSize;
uniform vec2 uOrigin;
uniform float uDpr;
uniform float uRadius;
uniform float uBezel;
uniform float uScale;
uniform float uSaturation;
uniform float uBrightness;
uniform float uBlurPx;
uniform sampler2D uTex;

out vec4 fragColor;

vec3 sampleTex(vec2 uv) {
  return texture(uTex, clamp(uv, vec2(0.001), vec2(0.999))).rgb;
}

vec2 toSampleUv(vec2 uv) {
#ifdef IMPELLER_TARGET_OPENGLES
  return vec2(uv.x, 1.0 - uv.y);
#else
  return uv;
#endif
}

vec3 sampleSoft(vec2 uv, vec2 blurStep) {
  vec3 c = sampleTex(toSampleUv(uv)) * 0.40;
  c += sampleTex(toSampleUv(uv + vec2(blurStep.x, blurStep.y))) * 0.15;
  c += sampleTex(toSampleUv(uv + vec2(-blurStep.x, blurStep.y))) * 0.15;
  c += sampleTex(toSampleUv(uv + vec2(blurStep.x, -blurStep.y))) * 0.15;
  c += sampleTex(toSampleUv(uv + vec2(-blurStep.x, -blurStep.y))) * 0.15;
  return c;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  float dpr = max(uDpr, 1.0);

  // 兼容局部裁剪纹理与全屏快照两种 BackdropFilter 坐标系；外层组合 blur 时会扩张
  // 求值包围盒，因此校验容差留足 48dp，防止边沿像素误判为局部坐标。
  float originMargin = 48.0 * dpr;
  bool hasValidOrigin =
      uOrigin.x >= -1.0 &&
      uOrigin.y >= -1.0 &&
      (uOrigin.x > 0.5 || uOrigin.y > 0.5);
  bool isFullScreenTexture =
      hasValidOrigin &&
      (safeSize.x > uWidgetSize.x * 1.15 || safeSize.y > uWidgetSize.y * 1.5) &&
      frag.x >= (uOrigin.x - originMargin) &&
      frag.x <= (uOrigin.x + uWidgetSize.x + originMargin) &&
      frag.y >= (uOrigin.y - originMargin) &&
      frag.y <= (uOrigin.y + uWidgetSize.y + originMargin);
  vec2 boxSize = isFullScreenTexture
      ? max(uWidgetSize, vec2(1.0))
      : max(safeSize, vec2(1.0));
  vec2 localPos = isFullScreenTexture ? (frag - uOrigin) : frag;

  vec2 halfSize = max(boxSize * 0.5, vec2(1.0));
  vec2 p = localPos - halfSize;
  float r = min(uRadius, min(halfSize.x, halfSize.y));

  // 圆角矩形 SDF（兼容全圆角胶囊与 24dp 迷你条）：depth 为距外缘的向内距离（物理像素）。
  vec2 q = abs(p) - (halfSize - r);
  vec2 o = max(q, vec2(0.0));
  float oLen = length(o);
  float depth = -(oLen + min(max(q.x, q.y), 0.0) - r);

  // 样例 buildRoundedRectRefractionMap：bezel = min(10, min(w,h) * 0.30)，
  // edgeFade = min(1, distFromEdge / 1.5)，mag = pow(sin(t * pi/2), 1.45) * edgeFade。
  float bezelPx = max(min(uBezel * dpr, min(boxSize.x, boxSize.y) * 0.30), 1.0);
  float t = 1.0 - clamp(depth / bezelPx, 0.0, 1.0);
  float edgeFade = clamp(depth / (1.5 * dpr), 0.0, 1.0);
  float mag = pow(sin(t * 1.5707963), 1.45) * edgeFade;
  bool inBezel = depth > 0.0 && depth < bezelPx;

  vec2 baseUv = frag / safeSize;
  vec2 blurStep = (uBlurPx > 0.05) ? vec2(uBlurPx * dpr) / safeSize : vec2(0.0);
  vec3 rgb;

  if (!inBezel || uScale <= 0.001) {
    if (uBlurPx > 0.05) {
      rgb = sampleSoft(baseUv, blurStep);
    } else {
      rgb = sampleTex(toSampleUv(baseUv));
    }
  } else {
    vec2 signP = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    vec2 n;
    if (q.x > 0.0 && q.y > 0.0) {
      n = (o / max(oLen, 0.0001)) * signP;
    } else if (q.x > q.y) {
      n = vec2(signP.x, 0.0);
    } else {
      n = vec2(0.0, signP.y);
    }

    float maxDispPx = min(uScale * dpr, min(halfSize.x, halfSize.y) * 0.42);
    vec2 uv = baseUv + (n * mag * maxDispPx) / safeSize;
    if (uBlurPx > 0.05) {
      rgb = sampleSoft(uv, blurStep);
    } else {
      rgb = sampleTex(toSampleUv(uv));
    }
  }

  // 当外层由 ImageFilter.compose 统一执行饱和/亮度矩阵时传 1.0/1.0 跳过，避免二次计算。
  if (abs(uSaturation - 1.0) > 0.001 || abs(uBrightness - 1.0) > 0.001) {
    float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
    rgb = mix(vec3(luma), rgb, uSaturation) * uBrightness;
  }

  fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0);
}
