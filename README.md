---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 491d584abbfc91e3a297396456fcb55e_6f072e36f87411f1aa13525400ffa3eb
    ReservedCode1: opr91slSw7fpf/RIYOTkCqU73py4Y2JNSVNUNxAHWTRtljWlCpztqJN5Jamp61KdzCKsWek/wfJ4+yga5XRSGQ2M46Dz5rqQKJyNVTHTSyXBrH0wNEzifRKwACWRW3QsURX6wXuNfzNf8yit2FYbM/HhvcFrXuTSuORVWk5MA9HaXeSnnf+1iV/PC70=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 491d584abbfc91e3a297396456fcb55e_6f072e36f87411f1aa13525400ffa3eb
    ReservedCode2: opr91slSw7fpf/RIYOTkCqU73py4Y2JNSVNUNxAHWTRtljWlCpztqJN5Jamp61KdzCKsWek/wfJ4+yga5XRSGQ2M46Dz5rqQKJyNVTHTSyXBrH0wNEzifRKwACWRW3QsURX6wXuNfzNf8yit2FYbM/HhvcFrXuTSuORVWk5MA9HaXeSnnf+1iV/PC70=
---

# 网格数字 · NinebotDash 主题

纯代码绘制的 NinebotDash 热加载主题，**不使用任何贴图资源**（`assets: []`，主题包只含 3 个文件）。

## 画面构成

- **房间**：一片带网格的地板、空白的四面墙壁与天花板，构成一个封闭的 3D 房间盒。
- **数字**：房间正中悬浮真正 3D 的时速读数。0-9 各有**一整块字形模型**，不再是方块拼接；不足 100 码**不补前导 0**（15 码 → `15`，5 码 → `5`，105 码 → `105`）。
- **镜头**：摄像机以数字中心为轴，**左转 45° → 回中 → 右转 45°** 循环，周期 15 秒，正弦往返（端点自然减速）。

## 为什么是真 3D

| 环节 | 做法 |
| --- | --- |
| 投影 | 所有顶点都是世界坐标，每帧经带 yaw 旋转的透视投影 `gdProj`（`x = cx + xc/zc*focal`、`y = horizon - yc/zc*focal`）落到屏幕 |
| 机位 | 相机真的在半径 3.60 m 的圆上绕原点移动：`camX = R·sin(yaw)`、`camZ = R·cos(yaw)`，视线始终指向数字中心 |
| 数字 | 每位数字是**一整块整体字形**：一条外轮廓环 + 若干孔环，沿 Z 轴挤出厚度 0.22 m；正面按扫描线梯形铺满（无重叠、无空洞），侧壁由轮廓环逐边成型 |
| 剔除 | 侧壁外法线取 `(dy, -dx)`，与「面心 − 机位」同向即背对相机，直接剔除；外环逆时针、孔环顺时针，故孔内壁自动剔除反向面 |
| 光照 | 世界平行光做逐面漫反射（正面最亮、侧面随朝向渐变），且侧壁用 L1 归一化法线，避免逐面开方 |
| 环境 | 地板、四面墙、天花板、墙脚暗带全是世界空间的四边形面片；网格线是宽 0.023 m 的真实长条面片，近粗远细 |
| 排序 | 画家算法：天花板 → 四面墙 → 地面 → 网格 → 数字；三位数字按远到近逐位绘制 |
| 位数 | 100 以上画三位（`105`）、10-99 画两位（`15`）、0-9 画一位（`5`），剩余数字整体居中，绝不画前导 0 |

镜头转到 ±45° 时，能看到数字真实的**侧面厚度**，正面宽度按透视收缩（约占屏宽 52% → 41%），这就是与「伪 3D 斜切」的本质区别。

## 文件结构

```
theme.json           主题清单（schemaVersion 1）
GridDigitsTheme.swift 全部绘制逻辑（约 926 行，含 0-9 十个字形常量表）
README.md            本说明
```

## 兼容性

- 屏幕：`screens: ["all"]`，按 `ctx.screen` 与 `ctx.metrics` 自适应，已按 480×272 / 848×480 / 1024×600 三种基准核算布局。
- HUD：读数标记经 `clipOutKeepouts()` 绘制，避开系统浮窗。
- 氮气：`nitroOpaqueTakeover: false`，仅在氮气时叠加一层地面青蓝辉光，不接管整屏。

## 安装

App 内「主题 → 导入」，选择 GitHub 仓库或 `.ndtheme` 离线包均可。
*（内容由AI生成，仅供参考）*
