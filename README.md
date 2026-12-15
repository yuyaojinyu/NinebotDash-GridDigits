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

## 外部素材来源（可核验）

主题里的两件摆件不是手绘几何，都是从网上下载的公开 3D 文件换算而来。下载好的原始包保存在本地，可按下面的链接与校验值复核。

| 项目 | 素材一（左） | 素材二（右） |
| --- | --- | --- |
| 名字 | Pan（全身扫描件） | loungeDesignChair（低模休闲椅） |
| 来源页 | https://threedscans.com/uncategorized/pan/ | https://kenney.nl/assets/furniture-kit |
| 直链 | https://threedscans.com/wp-content/uploads/2025/10/Pan.stl.zip | 页面点 Download 取带签名的临时链接 |
| 下载文件 | `Pan.stl.zip`（内含 `Pan.stl`） | `kenney_furniture-kit.zip`（取 `Models/OBJ format/loungeDesignChair.obj`、`loungeDesignChair.mtl`） |
| 文件大小 | 19,388,843 字节 | 5,130,729 字节 |
| MD5 | `FDBEB0AEF96019A2703332604D29567F` | `2C67BA2886FB25EEB10B4C01F62CC2D6` |
| 原始规模 | 500,012 个三角形（二进制 STL，25,000,684 字节） | 60 个顶点 / 232 个四边形面 |
| 进主题的规模 | 311 个顶点 / 677 个三角形 | 60 个顶点 / 232 个四边形面（未简化） |
| 换算 | 体素聚类（grid=18）简化 → 归一化到高 1.80 m、绕 Y 轴 18°、落点 x=-0.68 z=-3.35 | 归一化到高 0.55 m、绕 Y 轴 -32°、落点 x=+0.68 z=-3.30，材质色取自 MTL 原文 |

**异曲同工之处**：扫描件与游戏低模在数据层面是同一种东西——都是一张顶点表加一张面表，只是扫描件用三角形、密度极高（50 万面），游戏资产用四边形、极低（232 面），且自带材质色。所以两者可以共用同一条渲染管线 `gdMesh`：把顶点表、面表、颜色表塞进去即可，区别只是前者要先做一次简化。

**渲染方式**：面心深度分 20 层由远及近绘制（画家算法，避免网格自遮挡穿插），法线由面片两边叉积算出，光照沿用主题的平行光 L=(0.38, 0.62, 0.69)，取 |n·L| 做双面漫反射（简化后原始绕序不可靠，故不做背面剔除）。地面另加六边形接触阴影，让两件东西"踩"在地板上。

**遮挡关系**：绘制顺序为 房间 → 网格地板 → 素材（`gdProps`）→ 数字（`gdDigits`）→ `km/h` 文本，所以数字永远在素材前面。

**关于贴图**：本轮两件素材本身不带贴图——扫描件只有几何（STL 无 UV），Kenney 这套本来就是纯色材质（MTL 里的 Kd）。想上贴图的话，Kenney 包内另有 702 张 PNG 与带 UV 的 OBJ（如 `pottedPlant.obj` 含 `vt`），下一版可以试。
