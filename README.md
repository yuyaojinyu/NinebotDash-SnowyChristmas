---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 491d584abbfc91e3a297396456fcb55e_ef1100b1f85b11f1b0e9525400dc9a98
    ReservedCode1: UVjAMqQ2E0Y/Rsvs3x/ZvDdyQ2Meozf3MHc7XZmdqKVUHYNUlcmigGdmnhSjYf69Z5J58IiavZisdjSR3DJPCkYtsENspeCU3PnK8xpWwTsc8d/iEo8VgzktOUFJ3ndSeTwIl/nNldARarGi/UlE63m41on5MLcXKelts1X0DgLiWRt6iFQ6UGhHg1I=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 491d584abbfc91e3a297396456fcb55e_ef1100b1f85b11f1b0e9525400dc9a98
    ReservedCode2: UVjAMqQ2E0Y/Rsvs3x/ZvDdyQ2Meozf3MHc7XZmdqKVUHYNUlcmigGdmnhSjYf69Z5J58IiavZisdjSR3DJPCkYtsENspeCU3PnK8xpWwTsc8d/iEo8VgzktOUFJ3ndSeTwIl/nNldARarGi/UlE63m41on5MLcXKelts1X0DgLiWRt6iFQ6UGhHg1I=
---

---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 491d584abbfc91e3a297396456fcb55e_ad0afc0ef7e811f1aa13525400ffa3eb
    ReservedCode1: kEgtrKTxvPylaMamIknR4Rez4hx9T/7AlxnsHcw31XIuSs9XDgKrK4sbKceFzLNE6WFMZCMIUzbBIvJztjfirE8XxuJZ7sHwyS19gey4P9y+5CWx/ETHxQd5W/vd68ZA7vIng60ES4RfxR9PIv56A2qukwqrOqKxRVPo+v5vmmjM9FQSkE9lRYPd8iI=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 491d584abbfc91e3a297396456fcb55e_ad0afc0ef7e811f1aa13525400ffa3eb
    ReservedCode2: kEgtrKTxvPylaMamIknR4Rez4hx9T/7AlxnsHcw31XIuSs9XDgKrK4sbKceFzLNE6WFMZCMIUzbBIvJztjfirE8XxuJZ7sHwyS19gey4P9y+5CWx/ETHxQd5W/vd68ZA7vIng60ES4RfxR9PIv56A2qukwqrOqKxRVPo+v5vmmjM9FQSkE9lRYPd8iI=
---

# 雪夜圣诞 · Snowy Christmas

NinebotDash 热加载主题（纯代码 3D，零贴图资源）。

- 主题 ID：`snowy_christmas`
- 展示名：雪夜圣诞
- 版本：`0.1.9`（普通视角以圣诞树为轴心的极小半径环绕运镜：机位沿圆弧左右微移、视线锁定树心、过渡圆滑，氮气抬头时自动收敛）
- 入口：`SnowyChristmasTheme.swift` → `drawSnowyChristmasTheme`
- 氮气入口：`drawSnowyChristmasNitro`

## 场景

午夜蓝雪夜：三层星空与银河、流动极光带、雾化远山多层剪影、三层共 14 棵远处雪松林、远山暖光木屋、冷蓝透视雪地与雪垄微光、红围巾雪人、树下礼物堆与树前散落小礼物盒，以及一棵金绿粒子圣诞树。

### 0.1.8 新增的空间感

- **镜面雪地倒影**：以树底投影点为原点向下绘制 6 条逐渐外扩、逐渐变淡的水平倒影弧（冷金 `rgba(255,186,110)`，alpha 0.22 → 0.04，随时间呼吸），并叠 1 次竖向拉长的暖金光柱。
- **远处雪松林**：Z 46–120 分 3 层共 14 棵分层雪松，每棵 3 层三角 + 顶部雪白小三角，颜色随距离由 `rgba(24,46,74)` 过渡到 `rgba(120,150,190)`，远处尺寸小、alpha 低。
- **地面透视**：新增 7 条从消失点向外放射的雪地纹理线（alpha 0.05–0.09），并把树影 `ry` 由 `shR×0.24` 拉到 `shR×0.30`，树影外再加一圈冷蓝反光椭圆 `rgba(120,170,230,0.10)`。
- **近景冷雾**：画面下部横向渐变冷雾（alpha 0.05），拉开前后景层次。

## 圣诞树

圣诞树不使用实体锥台，而由粒子堆叠出锥形体积：

- 螺旋外层 200 粒（金 / 暖金 / 暖白 / 嫩绿 / 青绿五色系，面积加权分布避免底部空洞）
- 随机散点内层 130 粒（补足体积感）
- 极小金粉 120 粒（强闪烁，制造亮片质感）
- 树芯柔光 12 粒

体积与光照：

- 深色锥形底衬分为左右两半分别填充（左半 `rgba(10,44,38,0.80)` 受光、右半 `rgba(4,20,20,0.86)` 背光），左上主光成立。
- 3 条分层暗带改为「暗带 + 亮带」成对，形成层叠树冠。
- 粒子亮度按方位角做光照明暗修正 `lam = 0.62 + 0.38 × (0.5 + 0.5 × cos(ang − 2.2))`，左侧受光偏亮、右侧背光偏暗，再乘深度因子。

树体叠加 4 层金色雾光 + 中心 1 次柔光；树梢亮星带多层光晕与十字星芒。树上挂饰包含釉面彩色玻璃球（主体高光 + 副反光点 + 金属吊帽）、松果、小型礼物盒与三重螺旋垂挂灯串。

## 圣诞老人与雪橇

- 位置固定在画面水平中央：`manX = W×0.52 + sin(t×0.37)×mPx(m,5.0)`，5 寸屏 clamp 到 `[W×0.36, W×0.64]`。
- 9 秒周期循环动画（`cyc = dRem(t, 9.0)`，`u = cyc / 9.0`）：
  - `u 0.00–0.30`：从画面上方外（`-s×1.6`）落到悬停位，前 35% 完成渐显
  - `u 0.30–0.64`：悬停，上下浮动 `±mPx(m,5.0)`
  - `u 0.64–1.00`：向画面上方飞升，末 12% alpha 归零淡出
- 悬停位 `manY = clamp(H×0.30, bandH + mPx(m,88.0), H×0.46)`。
- 造型：红色车身 + 金色描边 + 两道金色滑轨弧线 + 金色雕花；前方驼鹿为浅棕立体造型（背部高光 `rgba(198,164,124)`、底部暗部、白色胸腹、红围巾、白色分叉鹿角、更细四条摆动腿），尾部带星尘。
- **0.1.8 已删除**站在地上的驼鹿（`scDrawReindeer` 定义与调用全部移除），驼鹿只保留雪橇牵引造型。

## 标题

- 手写霓虹描边标题避开顶部安全带与档位礼物盒：`bandH = max(mPx(m,34.0), topInset + mPx(m,12.0))`，`px = W×0.34`，字号 `mSp(m,24.0)`，副标题 `mSp(m,8.5)`。
- 标题整体被压在档位礼物盒顶边之上至少 `mPx(m,10.0)`，不再与档位盒、圣诞老人重叠。
- 描边环由 12 + 8 层降到 4 + 2 层，`drawText` 每帧由 21 次降到 8 次；光晕 1 次、闪点 6 个。氮气时保留轻微上移。

## 氮气

触发时相机抬头幅度更大并推近放大（`camY + 3.60`、`focal × 1.28`）。0.1.4 起已彻底移除从中心向外的风雪冲刺放射线，改为柔和金色雪晶上飘 + 水平拉长的速度模糊光斑。

## 读数层

- 时速环 + 大号数字。
- 功率条：读 `ctx.s.vehiclePowerWatts`，冷蓝→暖金渐变 + 发光端头；`hasPower` 为假时整条不显示。
- 档位礼物盒：红色礼盒外框 + 金色缎带与蝴蝶结。
- 底部状态栏：时间、里程、电量、电压、前后胎压、温度。
- 顶部圣诞丝带：白红斜纹丝带 + 4 个呼吸彩球。
- 所有读数绘制均在 `clipOutKeepouts()` 内。

## 分档运镜

- 1 档：平视（`camY 1.72` / `focalK 1.52` / `horizonK 0.62`）
- 2 档：仰视放大（`camY 2.42` / `focalK 1.86` / `horizonK 0.72`）
- 3 档（含 D 档）：俯视收远（`camY 3.05` / `focalK 1.34` / `horizonK 0.54`）
- 切档按 `dt` 指数平滑，并叠加轻微横向漂移作为运镜呼吸感。

### 0.1.9 环绕运镜（以圣诞树为轴心）

- `ScCam` 新增 `camX` 世界横向机位；`scProj` 的屏幕横坐标改为 `cx + (X - camX) / z * focal`，所有几何共享同一机位，视差统一由投影自然产生。
- 普通视角轨道：`camX = 0.65 * sin(t * 0.285)`（周期约 22 秒，世界单位 ≈ 树基半径 3.95 的 16%），叠加 `camY` 上 `0.06 * cos` 纵向分量，构成极小半径的圆/椭圆绕树摆动。
- 视线大部分锁定树心：`orbitCx = 0.62 * camX / SC_TREE_Z * focal` 反向补偿回屏幕，树在屏幕上仅做约 ±11px 的轻微左右浮动，远山与近景雪地因机位变化反向轻扫，形成环绕感而非整屏平移。
- 机位不直接跳变：`gSc.shotCamX` 以 `dClamp(dt * 1.2)` 指数追随目标值，10 帧下过渡依旧圆滑；氮气抬头时 `orbitK = 1 - 0.88 * nitro` 自动收敛，不干扰抬头看圣诞老人的既有逻辑。
- 远景雪松林反推世界坐标改用屏幕基准 `W * 0.5`，避免该层被机位锁死而失去视差。

## 启动动画

启动时按累计时间 `gSc.launchT` 播放约 1.7 秒开盒序列：礼物盒合盖出现 → 盖子抬起翻转掉落 → 盒口爆出金色光粒与柔光 → 淡出进入正常场景。

## 0.1.8 性能优化

| 项目 | 0.1.6 | 0.1.8 |
| --- | --- | --- |
| 树粒子（螺旋/散点/金粉） | 260 / 180 / 180 | 200 / 130 / 120 |
| 树芯柔光 | 20 | 12 |
| 树雾光层数 | 6 + 1 | 4 + 1 |
| 雪晶 | 44 | 30 |
| 落雪三层 | 64 / 38 / 14 | 44 / 26 / 10 |
| 星空三层 | 88 / 34 / 13 | 60 / 24 / 7 |
| 银河尘带 | 40 | 28 |
| 极光采样步数 | 16 | 12 |
| 标题 drawText | 21 | 8 |
| 稳态全帧 drawRadialGlow | 115 | 75（−34.8%） |

逐球/逐盒/逐片的径向辉光改为双层低透明实心圆（装饰球、礼物堆、丝带彩球、落雪、启动爆粒），保留视觉亮度但显著降低辉光开销。

## 结构

```
SnowyChristmasTheme.swift   主题源码（仅 import Foundation）
theme.json                  主题清单与能力声明
README.md                   说明文档
```

## 安装

在 NinebotDash 的主题管理中选择从仓库拉取：

```
https://github.com/yuyaojinyu/NinebotDash-SnowyChristmas
```

或直接导入 `snowy_christmas_0.1.9.dash.zip` 离线包。

## 适配说明

- 支持多屏：所有尺寸基于 `ctx.screen`、`ctx.metrics`、`mPx/mSp/mLine` 换算，无写死像素。
- 读数层用 `clipOutKeepouts()` 避让系统浮窗；圣诞老人固定在中央并做 clamp（5 寸屏收在 0.36–0.64 宽度内）。
- 帧率自适应：动画以时间积分驱动，不依赖固定帧率；源码无 `while` / `repeat` 循环，全部用 `for in 0..<N`。
- 零外部资源：`assets` 为空，任何光效均由绘制模拟。

## 许可

GPL-3.0-only
*（内容由AI生成，仅供参考）*
*（内容由AI生成，仅供参考）*
