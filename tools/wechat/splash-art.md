# 汪星人幸存者 · 天台启程

[背景原画](rooftop.jpg) 由内置 image_gen 以项目里的[小雪头像](xiaoxue.png)为角色参考生成，导出为 JPEG。未使用 CLI 生成器。

[标题字](wordmark.png) 使用 Noto Sans SC Black 和自行绘制的爪印、星芒。微信启动时由 [splash.cjs](splash.cjs) 根据屏幕尺寸分别排版背景、标题和进度条。[Godot 启动图](../../assets/boot.png) 是同一绘制函数在 1152×648、进度 100 时的静态画面。

## 本次原画提示词

```text
Create the final painted background artwork for a landscape 2D action game title splash screen. Ultra-wide panoramic composition 2.1:1. The small square reference is only a model sheet for the one character, our original miniature schnauzer Xiaoxue. Redesign its pose entirely. Full-bleed art, no typography, absolutely NO text, no logos, no UI, no framing, no letterboxing, no graphic placeholders.
ART DIRECTION: Polished, dynamic, lovingly inked cel-shaded arcade game key art. Bold, variable dark ink contours and confident graphic shapes, delightful warm coral edge light, deep indigo-violet shadows. A vibrant orange-peach setting sun over a layered purple city skyline at dusk, a few lit yellow windows, the streaked roof surface in the foreground at the bottom, sweeping pink cloud shapes, a few stylized four-point stars. Rich, sophisticated color design. Evoke the exhilaration of a puppy sprinting at top speed.
LAYOUT IS ESSENTIAL: Place the only dog centered at 71% from the left, 48% from the top. The dog's ears are completely inside the frame, as are the paws, the full bounding box fits within x=48%-88%, y=17%-81%. A huge luminous round warm sun disk directly behind this dog on the right half. Hero runs slightly toward camera and left in a fantastic foreshortened mid-air gallop with a big front paw reaching toward us, visible soft pink paw pads. Dog-shaped, four-legged, adorable chibi proportions, oversized illustrated head, distinct miniature schnauzer, folded triangular ears, charcoal gray coat with silver highlights, thick arched white eyebrows, very recognizable fluffy white moustache and beard, bright shiny black eyes, a joyful, confident determined expression with a tiny pink tongue, vivid red neckerchief billowing far back to the right. One small brass paw medallion. The dog is chasing one glowing yellow tennis ball in the air just in front of its paw near the center of the composition (x=49%, y=55%). A few dust puffs and golden speed streaks by its back feet. No other creatures, no people.
Reserve the leftmost 43 percent for a title I will overlay myself. This must be QUIET unobstructed, continuous dark plum-indigo dusk sky, a faint near-black silhouette of distant rooftops along the bottom, a few faint stars, low contrast and uncluttered. Keep all bright action in the RIGHT HALF. The whole canvas is a single coherent illustration. No hard vertical split. No title, no words, no icons, no border.
```
