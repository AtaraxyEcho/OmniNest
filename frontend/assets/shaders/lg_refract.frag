#version 460 core
#include <flutter/runtime_effect.glsl>

// ImageFilter.shader 契约：首个 uniform 必须为 vec2（引擎写入绑定纹理物理尺寸），
// 首个 sampler2D 为背景滤镜输入纹理。
//
// 严格对齐原型 `src/mobile/liquidRefract.ts`：
// - 凸面圆弧剖面 SDF 20dp 边缘折射，中心区域平坦清透且仅 1 次采样；
// - 修正 SVG feDisplacementMap 0.5 归一化系数（uScale 即真实最大逻辑像素位移 ~9.5dp），
//   杜绝脉冲期过度折叠与边缘撕裂；
// - 边缘叠加细腻 RGB 色散（1.08 / 1.00 / 0.92）与单 Pass Rec.709 色彩控制。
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

  // 兼容局部裁剪纹理与全屏快照两种 BackdropFilter 坐标系；同时校验 frag 落点避免坐标误判。
  bool hasValidOrigin =
      uOrigin.x >= -1.0 &&
      uOrigin.y >= -1.0 &&
      (uOrigin.x > 0.5 || uOrigin.y > 0.5);
  bool isFullScreenTexture =
      hasValidOrigin &&
      (safeSize.x > uWidgetSize.x * 1.15 || safeSize.y > uWidgetSize.y * 1.5) &&
      frag.x >= (uOrigin.x - 8.0) &&
      frag.x <= (uOrigin.x + uWidgetSize.x + 8.0) &&
      frag.y >= (uOrigin.y - 8.0) &&
      frag.y <= (uOrigin.y + uWidgetSize.y + 8.0);
  vec2 boxSize = isFullScreenTexture
      ? max(uWidgetSize, vec2(1.0))
      : max(safeSize, vec2(1.0));
  vec2 localPos = isFullScreenTexture ? (frag - uOrigin) : frag;

  vec2 halfSize = max(boxSize * 0.5, vec2(1.0));
  vec2 p = localPos - halfSize;
  float r = min(uRadius, min(halfSize.x, halfSize.y));

  // 对齐 liquidRefract.ts:44-54：凸面圆弧剖面斜率，外缘平滑弯曲、中心平直无畸变。
  vec2 q = abs(p) - (halfSize - r);
  vec2 o = max(q, vec2(0.0));
  float oLen = length(o);
  float depth = -(oLen + min(max(q.x, q.y), 0.0) - r);

  float bezelPx = max(min(uBezel * dpr, r), 1.0);
  float t = clamp(depth / bezelPx, 0.0, 1.0);
  float u = 1.0 - t;
  // 平滑凸面折射曲线：在 u->1 时平缓封顶至 1.0，避免贴边 1px 梯度奇点造成锯齿折叠。
  float mag = min(1.0, (u / sqrt(1.0 - u * u + 0.08)) / 3.65);

  vec2 baseUv = frag / safeSize;
  vec2 blurStep = (uBlurPx > 0.05) ? vec2(uBlurPx * dpr) / safeSize : vec2(0.0);
  vec3 rgb;

  if (mag < 0.002 || uScale <= 0.001) {
    if (uBlurPx > 0.05) {
      // 浅色模式单 Pass 极轻量亚像素微柔化（对齐原型 --lg-blur: 0.5px），暗态跳过保持单采样。
      rgb = sampleSoft(baseUv, blurStep);
    } else {
      rgb = sampleTex(toSampleUv(baseUv));
    }
  } else {
    vec2 signP = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    vec2 n;
    if (oLen > 0.0001) {
      n = (o / oLen) * signP;
    } else if (q.x > q.y) {
      n = vec2(signP.x, 0.0);
    } else {
      n = vec2(0.0, signP.y);
    }

    // 限制最大位移不超过半高 42%，防止脉冲峰值把对侧边缘折入当前侧；
    // 收敛色散至 ±2.2%（1.022 / 1.0 / 0.978），保留微弱光学棱镜感同时消除文字彩边。
    float maxDispPx = min(uScale * dpr, min(halfSize.x, halfSize.y) * 0.42);
    vec2 disp = (-n * mag * maxDispPx) / safeSize;
    vec2 uvR = baseUv + disp * 1.022;
    vec2 uvG = baseUv + disp;
    vec2 uvB = baseUv + disp * 0.978;
    if (uBlurPx > 0.05) {
      vec3 gSoft = sampleSoft(uvG, blurStep);
      rgb.r = mix(gSoft.r, sampleTex(toSampleUv(uvR)).r, 0.65);
      rgb.g = gSoft.g;
      rgb.b = mix(gSoft.b, sampleTex(toSampleUv(uvB)).b, 0.65);
    } else {
      rgb.r = sampleTex(toSampleUv(uvR)).r;
      rgb.g = sampleTex(toSampleUv(uvG)).g;
      rgb.b = sampleTex(toSampleUv(uvB)).b;
    }
  }

  // Rec.709 饱和度提振与亮度控制（单 Pass 完成）。
  float luma = dot(rgb, vec3(0.2126, 0.7152, 0.0722));
  rgb = mix(vec3(luma), rgb, uSaturation) * uBrightness;

  fragColor = vec4(clamp(rgb, 0.0, 1.0), 1.0);
}
