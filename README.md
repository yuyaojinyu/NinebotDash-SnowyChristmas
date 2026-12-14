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
- 版本：`0.1.4`（HUD 与镜头层改版：功率条、礼物盒档位、底部状态栏、丝带彩球、分档运镜、启动开盒）
- 入口：`SnowyChristmasTheme.swift` → `drawSnowyChristmasTheme`
- 氮气入口：`drawSnowyChristmasNitro`

## 场景

午夜蓝雪夜：三层星空与银河、流动极光带、雾化远山多层剪影、远山暖光木屋、冷蓝透视雪地与雪垄微光、红围巾雪人与驯鹿、树下礼物堆，以及一棵近两千发光粒子组成的金绿圣诞树。

圣诞树不再使用实体锥台，而是由三层粒子堆叠出锥形轮廓：

- 螺旋外层 780 粒（金 / 暖金 / 暖白 / 嫩绿 / 青绿五色系，面积加权分布避免底部空洞）
- 随机散点内层 520 粒（补足体积感）
- 极小金粉 520 粒（强闪烁，制造亮片质感）

树体叠加 6 层金色雾光形成整体雾面光晕；树梢亮星带多层光晕与十字星芒。树上挂饰包含釉面彩色玻璃球（主体高光 + 副反光点 + 金属吊帽）、松果、小型礼物盒与三重螺旋垂挂灯串。

整个画面外圈叠加暗边压角以收束视线；左下 HUD 速度环与主题金色调统一。

全部效果均由代码以透视投影与画家算法逐层绘制，**不含任何图片素材**。

## 氮气

触发时相机抬头幅度更大并推近放大（`camY + 3.60`、`focal × 1.28`），雪橇与圣诞老人显现在画面上方偏左，避开顶部丝带遮挡带；5 寸屏额外收在左侧安全区（避开 x 642..844 / y 44..260）。

0.1.4 起**已彻底移除**从中心向外的风雪冲刺放射线，改为：

- 柔和金色雪晶（六角细雪晶 + 径向微光）自下向上缓慢飘移
- 水平拉长的速度模糊光斑（低透明度柔光椭圆），营造冲刺速度感

点火闪光的径向辉光仍保留。

## 读数层（0.1.4）

- 时速环 + 大号数字：保留原有圆环、刻度与速度数字。
- 功率条：位于时速环下方，读取 `ctx.s.vehiclePowerWatts`，冷蓝→暖金渐变条带 + 发光端头 + 流动高光；`hasPower` 为假时整条不显示，倒拖（负功率）走冷蓝并带负号。
- 档位礼物盒：红色礼盒外框 + 金色缎带与蝴蝶结，档位文字居中、字号加大并上移到环上方；无档位数据不显示。
- 底部状态栏：冷白雪雾胶囊底 + 金色描边，左侧时间（`snapshotClockText`）、里程（`displayedTripDistanceKm`）、电量（电池图标 + `percent/percentText`，无数据显示关闭）、电压，右侧前/后胎压（`tirePressure.hasSamples` 守卫）与温度（`weather.temperatureC`，带 °C）。
- 顶部圣诞丝带：白红相间斜纹丝带替换原避让条，带微光泽与金色滚边，下挂 4 个呼吸发光彩球。
- 所有读数绘制仍在 `clipOutKeepouts()` 内。

## 分档运镜

- 1 档：平视（`camY 1.72` / `focalK 1.52` / `horizonK 0.62`）
- 2 档：仰视放大（`camY 2.42` / `focalK 1.86` / `horizonK 0.72`）
- 3 档（含 D 档）：俯视收远（`camY 3.05` / `focalK 1.34` / `horizonK 0.54`）
- 切档按 `dt` 做指数平滑（`camEase = dt × 2.4`），并叠加持续轻微横向漂移作为运镜呼吸感，无突变。

## 启动动画

主题启动时按累计时间 `gSc.launchT` 播放约 1.5 秒的开盒序列：礼物盒合盖出现（轻微抖动）→ 盖子抬起翻转并向下掉落出屏 → 盒口爆出金色光粒与柔光 → 画面淡出进入正常场景。全程时间驱动，不依赖帧率。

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

或直接导入 `snowy_christmas_0.1.4.dash.zip` 离线包。

## 适配说明

- 支持多屏：所有尺寸基于 `ctx.screen`、`ctx.metrics`、`mPx/mSp/mLine` 换算，无写死像素。
- 读数层用 `clipOutKeepouts()` 避让系统浮窗（顶部 848×480 下 y 0..44；5 寸 x 642..844 / y 44..260）；氮气态圣诞老人同样避开该区域。
- 帧率自适应：动画以时间积分驱动，不依赖固定帧率。
- 零外部资源：`assets` 为空，任何光效均由绘制模拟。

## 许可

GPL-3.0-only
*（内容由AI生成，仅供参考）*
