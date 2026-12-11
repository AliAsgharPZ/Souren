#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 u_size;
uniform sampler2D u_texture;
uniform vec2 u_touch;
uniform float u_pressed;
uniform float u_radius;
uniform float u_refraction;

out vec4 fragColor;

void main() {
  vec2 pixel = FlutterFragCoord().xy;
  vec2 uv = pixel / u_size;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif

  vec2 halfSize = u_size * 0.5;
  float radius = min(u_radius, min(halfSize.x, halfSize.y));
  vec2 q = abs(pixel - halfSize) - (halfSize - vec2(radius));
  float sd = length(max(q, vec2(0.0))) +
      min(max(q.x, q.y), 0.0) - radius;

  vec2 normal = normalize(vec2(dFdx(sd), dFdy(sd)) + vec2(0.0001));
  float rim = exp(-max(-sd, 0.0) / 8.0);
  vec2 touchPixel = u_touch * u_size;
  float touchGlow = exp(-distance(pixel, touchPixel) / max(u_size.x * 0.34, 1.0));
  vec2 touchDirection = normalize(pixel - touchPixel + vec2(0.001));

  vec2 offset = normal * rim * (u_refraction + u_pressed * 1.15);
  offset += touchDirection * touchGlow * u_pressed * 0.65;
  vec2 sampleUv = clamp(uv + offset / u_size, vec2(0.001), vec2(0.999));

  vec4 backdrop = texture(u_texture, sampleUv);
  float highlight = rim * 0.16 + touchGlow * (0.035 + 0.12 * u_pressed);
  vec3 polished = mix(backdrop.rgb, vec3(backdrop.a), 0.075);
  polished += vec3(highlight) * backdrop.a;
  fragColor = vec4(polished, backdrop.a);
}
