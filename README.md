<img src="BattleCat.png" alt="抱着剑的银渐层猫" width="104" align="right" />

# BattleCat

《魔兽世界：无限》的手柄选目标插件。**金色实心倒三角**标出锁定的敌人，**蓝色空心倒三角**标出候选敌人。用右摇杆或方向键选择友方时，**薄荷绿实线框和金色指针**标出治疗对象，不用放开敌人。

**v1.3.13** · 客户端 `1.60.1` / Interface `16001` · [安装与更新](#安装与更新) · [聊天命令](#聊天命令) · [English quick start](#english-quick-start)

![BattleCat 姓名板标记动效示意](Preview.gif)

## 安装与更新

BattleCat 独立运行，不需要 Controller Forever、ChatCat 或其他插件。

1. 退出游戏，下载并解压 [main 分支 ZIP](https://github.com/Cat-Forever/BattleCat-Forever/archive/refs/heads/main.zip)。
2. 只把里面的 **`BattleCat` 文件夹**复制到 `_forever_/Interface/AddOns/`，不要复制外层 `BattleCat-Forever-main`。确认安装路径为 `_forever_/Interface/AddOns/BattleCat/BattleCat.toc`。
3. 启动游戏并启用 BattleCat。切换到原生手柄界面，开启敌方姓名板。

更新时替换 `AddOns/BattleCat` 即可，不需要删除 `WTF` 中的设置。

## 使用

锁定一只敌人后，将准星移向另一只。默认情况下蓝色标记跟随游戏原生的 `softenemy`，标记本身不改变施法。两个目标重合时只显示金色标记。目标死亡、离开姓名板范围或姓名板不可访问时不显示标记。

打开 **游戏菜单 → 选项 → 插件**，用十字键在左侧选中 **BattleCat**，按 **A** 进入右侧设置。上下选行，A 切换开关，左右调整标记大小和垂直偏移。面板上方同步预览标记并显示软目标和施法状态。也可输入 `/bcat` 或 `/battlecat` 打开同一页。

设置按账号保存。键鼠界面保留锁定提示，不修改该界面的软目标。

## 双击扳机动作条（预览）

默认开启。使用原生手柄界面的**第 1 页**，轻按一下 LT 或 RT，松开后在约 0.32 秒内再按住同一扳机。LT + LT 对应**第 3 页左栏**，RT + RT 对应**第 3 页右栏**，每侧 8 格。松开恢复原生动作。单按和 LT + RT 保持原样。

- **完整布局**：LT + LT 在 LT 左上方，RT + RT 在 RT 右上方。双击后只有对应扩展栏放大，日常使用时显示底光，不显示金边；普通栏保持收起尺寸，仍显示第 1 页技能。**简洁布局**：只在双击按住时原位显示。战斗中用高亮提示，不动态缩放受保护按钮。
- **绑定**：在原生法术书选中技能进入绑定，或进入原生动作条编辑界面。在第 1 页双击并按住扳机，确认扩展栏出现亮金边后按方向键或 ABXY。编辑器显示完整布局，扩展栏只绘制图标，不接管原生焦点。松开扳机或关闭编辑器时恢复原生编辑槽位。无需另建配置；编辑的是第 3 页原来的槽位，在任一处修改都会影响另一处。
- **限制**：只处理原生标准左右栏的手柄点击，不接管宠物、姿态替换栏。第 1 页对应格或扩展格为弹出菜单或蓄力动作时，请翻到原页使用。战斗中通过共享安全状态驱动约每 50 毫秒读取一次手柄，过快的轻触可能漏判。进出战斗或切界面时请松开扳机再操作。
- 在 `/bcat` 设置中关闭「双击扳机动作条（预览）」，或用 `/bcat double off` 恢复原生操作。战斗中修改在脱战后生效。检测到 Gamepad UI Plus 或 Controller Forever 已加载时暂停此功能，不修改其他插件设置。

## 友方软目标

**仅限小队、团队或正在显示单人测试框体时**。按住 **RB** 再按左或右切换模式；再按相同组合键关闭。普通单人状态不覆盖 RB、方向键或右摇杆。战斗中重载插件后，需要先脱战一次。

入队时只显示指向自己的金色箭头，不选中队员、不改变锁定、不指定施法对象。手动开启模式后才显示绿色选中框，动作条十字键正上方同时显示旧铜镶边的暗铁标识：十字键代表方向键选人，**R** 代表治疗摇杆。队内关闭模式只保留位置提示；离队、结束单人测试或重载界面后清除模式和位置。单人测试与真实队伍之间不继承选择。

| 组合键 | 功能 |
| --- | --- |
| RB + ← | **队伍方向键**：松开 RB，用无修饰十字键选人。LT、RT、LT + RT 层仍是原动作。 |
| RB + → | **治疗摇杆**：直接拨右摇杆选人。轻拨走一格，持续推动连续移动，到边缘停下，松手保留选择。左摇杆照常走路。使用祝福、光环等技能轮盘前，先关闭治疗摇杆或切换到方向键模式。 |
| LB 及其方向键组合、RB + ↑ / ↓ | 暴雪原生操作。团队使用硬锁定还是悬停，取决于游戏的手柄团队选人设置。 |

- **治疗优先级**：手动锁定的存活友方优先。用方向键或摇杆成功软选队员时，清除友方锁定，保留敌方锁定，治疗改为跟随游标。仅开关模式不会清除锁定。关闭后不再指定施法对象，同队内再次开启时沿用之前的位置。方向键选人时，即使对应的原生格子绑定了祝福、光环等技能轮盘，方向键也只用于选人。选人期间隐藏这四格的原技能图标、数量和轮盘小三角，关闭或切换到治疗摇杆后恢复显示。
- **小队 2+2**：竖排时 ↑ ↓ 循环、← 焦点、→ 自己；横排时 ← → 循环、↑ 焦点、↓ 自己。自己键和焦点键分别显示对应的方形头像；没有友方焦点时，焦点键显示准星。再按焦点可回到之前的队员。没有友方焦点时优先跳到坦克，其次为首位其他队员。多列团队中上下在列内移动、左右换列。以原生框体布局为准，无法读取位置时按队伍顺序或团队小组排列；战斗中的布局变动脱战后更新。
- **选中提示与施法**：选中框和指针跟随当前治疗对象，团队和紧凑小队框住整个成员格，带头像的框体只框住名字、生命条和资源条，不含圆形头像。目标或焦点没有资源时仍框到原生信息栏底部。测试框体、选中框和游标使用 `MEDIUM` 层级，游标位于测试框体上方。金色导航箭头旁显示十字键或右摇杆图标，图标上下各有一个方向提示。使用原生团队导航时，插件暂时隐藏自己的选中框和指针。按下原生动作条上的直接治疗、增益、驱散或复活法术时才临时传入该单位。不会自动施法。明确的单位、自我或焦点施法键优先；不接管宏、物品或蓄力技能。纯敌对技能不使用友方选择，友方软选也不依赖「独立软目标」或敌对施法开关。
- **右摇杆恢复**：治疗摇杆开启时独占右摇杆。若需启用摇杆方向按键，插件会保存 `GamePadStickAxisButtons` 的原值。退出时解除方向绑定和镜头拦截，写回原值并核对；若战斗中恢复失败，脱战后重试。原本已开启的设置不改动。
- **速度**：`/bcat` →「治疗摇杆速度」，普通、快（Fast，默认）、最快，持续推动时约 5、10、15 步/秒。首次升级到 1.2.6 时，旧版保存的普通档会切换为快，之后手动改回普通会保留。战斗中修改速度或重置设置会等到脱战再应用。加速档会缩短客户端共享安全状态驱动的刷新间隔，退出或切回普通时归还。

### 单人测试团队框体

用手柄打开 **游戏菜单 → 选项 → 插件 → BattleCat**，按 **A** 进入右侧设置。在预览下方勾选「单人测试团队框体」，下一行「测试人数」用十字键左右切换，或按 **A** 展开选择 **5、10、20 或 40 人**（默认 10 人）。人数会保存，战斗中修改将在脱战后生效。插件在屏幕正中央显示相应数量的暴雪原生团队成员框体，使用 `CompactRaidGroupTemplate` / `CompactRaidGroupUnitFrameTemplate` 和 `DefaultCompactUnitFrameSetup`，每个成员的单位都是 `player`。布局跟随游戏的分组、排列方向、每行人数和框体尺寸设置；超出屏幕时只缩小测试框体。游戏的团队容器在单人时会自动隐藏，所以测试框体使用独立的显示父框架，不占用真实团队的成员池，也不改写编辑模式设置。

**5 人测试**模拟小队，第一格代表自己，第二格代表焦点。方向键模式下竖排左键跳到第二格（再按返回）、右键回到第一格；横排改为上、下。没有友方焦点时用准星代替焦点头像。10、20 和 40 人仍按团队网格导航。

按 **RB + ←** 开启方向键选人，或按 **RB + →** 开启治疗摇杆。测试时成功软选也会清除真实的友方锁定，保留敌方锁定。方向键可循环，摇杆在边缘停下。光标指向当前成员，软目标始终是自己。入队或进入编辑模式时自动隐藏，单人时恢复。默认关闭，战斗中更改开关会等到脱战生效。

单人测试使用原生模板和布局，但不调用真实团队的整套刷新逻辑。客户端不允许插件判断 `UnitInRange` 返回的受限布尔值。测试框体将生命值和资源值直接传给原生进度条，不判断距离、不计算治疗预测。真实队伍的显示和更新仍由游戏处理。

## 软目标施法（仅敌对技能，默认关闭）

在游戏原生手柄界面输入 `/bcat`，打开「独立软目标」，再勾选「软目标施法（仅敌对技能）」。如在战斗中切换，原有状态会一直保持到脱战，输入 `/bcat status` 可查看当前实际状态。设置保存在 BattleCatSettings 中，恢复默认也会关闭施法功能。

- 按下原生手柄动作条上的纯敌对技能时，优先使用准星下的存活敌人（`mouseover`），其次是存活的 `softenemy`，两者都没有时使用游戏原来的施法逻辑。**不会因超出射程、视线受阻等施法失败而换目标重试。**
- 不自动施法，不额外切换目标或绑定按键，不改动动作条内容或宏。`SecureHandlerWrapScript` 仅在玩家按键时临时给当前按钮传入施法单位，原始点击结束后清理。没有锁定敌人时，游戏自身的自动选敌仍可能锁定目标。
- 只支持原生手柄可翻页动作条上的直接法术。不接管治疗、友方/敌方两用技能、物品、宏、常见自动攻击、蓄力松开类技能、辅助战斗和宠物条。明确指定的单位、自我或焦点施法修饰键优先。地面技能仍由游戏处理，不自动落地。其他插件重绑到自己按钮的技能不会经过原生动作条。
- 蓝色只表示候选目标，不代表一定在射程内。关闭预览或看不到姓名板时，已启用的施法功能依旧生效。若只想看候选目标，保持施法选项关闭即可。

## 标记外观

两个标记均为圆角倒三角，金色实心、蓝色镂空，无装饰、无扫光。姓名板标记显示在原生地图和背包窗口下方，不影响设置页中的预览。绕竖轴匀速转动（60°/秒），每 0.95 秒上下轻跳一次。每次换目标从正面开始。设置中的「标记动画」可同时切换到静态。1.0.0 的默认大小 32 自动升级为 46，其他自定义大小保留。

## 聊天命令

| 命令 | 作用 |
| --- | --- |
| `/bcat double on` / `off` | 开关第 1 页双击扳机扩展栏（预览）。 |
| `/bcat status` | 查看软目标实际状态及各项设置；战斗中也可用。 |
| `/bcat free on` / `off` | 启用或释放独立软目标。关闭时也隐藏蓝色提示。战斗中的更改在脱战后应用。 |
| `/bcat preview on` / `off` | 单独显示或隐藏蓝色提示，不改变软目标行为。 |
| `/bcat lock on` / `off` | 显示或隐藏金色锁定标记。 |
| `/bcat spin on` / `off` | 开关两枚箭头的动画。 |
| `/bcat harmful on` / `off` | 开关敌对技能软目标施法。默认关闭。 |
| `/bcat speed normal` / `fast` / `fastest` | 调整治疗摇杆连续移动速度，默认 `fast`。 |
| `/bcat solo on` / `off` | 开关单人测试团队框体，保留上次人数；结束测试时清除测试模式和游标位置。 |
| `/bcat solo 5` / `10` / `20` / `40` | 设置测试人数并开启单人测试。 |
| `/bcat size 46` | 锁定标记大小（16–64）；蓝色提示约为其 83%。 |
| `/bcat offset 22` | 从血条顶边向上偏移（-12–80），可避开其他姓名板图标。 |
| `/bcat reset` | 恢复 BattleCat 默认设置。 |

## 工作原理与兼容性

- 原生手柄模式在 `Blizzard_Gamepad/Core.lua` 中启用了敌方软目标，并令其跟随锁定对象。BattleCat 只在手柄界面、脱战时临时将 `SoftTargetMatchLocked` 设为 `0`；不改永久 CVar，也不强制打开已关闭的姓名板或 `SoftTargetEnemy`。这是客户端的共享开关，若其他插件启用了友方软目标，也可能影响它们。
- 关闭独立软目标时，只在当前值仍归本插件管理时恢复之前的值。若原本就是 `0`，不擅自改回 `1`。切换输入界面时由客户端管理自己的临时层。若其他插件随后改写了该项，BattleCat 不会循环抢写。可先确认手柄模式、`/bcat status` 和其他插件的软目标设置，再用 `/bcat free on` 重新应用。
- 切勿让两个插件同时接管 RB、方向键、右摇杆或同一动作条的施法单位。BattleCat 不读取或更改 CF 的设置。如果 CF 已启用 Free Soft Target 或其某个功能需要独立软目标，关闭 BattleCat 的对应功能不一定会让游戏重新绑定目标。
- 使用 `PLAYER_TARGET_CHANGED`、`PLAYER_SOFT_ENEMY_CHANGED` 和姓名板事件驱动两个独立的不可点击标记，不按怪物名字匹配，也不改姓名板本身。动画只在标记可见且开启动画时更新。位移和旋转共享同一时钟，最高点不切换播放方向或重置贴图。

## English quick start

BattleCat is a standalone gamepad targeting addon for WoW: Forever. It marks your locked enemy with a solid gold triangle and the candidate with a hollow blue triangle. When they match, only gold appears.

1. Exit the game and extract the [main branch ZIP](https://github.com/Cat-Forever/BattleCat-Forever/archive/refs/heads/main.zip). Copy only the inner `BattleCat` folder to `_forever_/Interface/AddOns/`.
2. Enable BattleCat, the native gamepad interface and enemy nameplates. Under **Game Menu → Options → AddOns**, select **BattleCat** with the D-pad and press **A** to focus the right pane. Use A for toggles and left/right for sliders. `/bcat` opens the same page.
3. **Harmful-only soft casting is off by default.** If enabled, pressing an eligible hostile spell on the native gamepad bars prioritizes a living hostile under the reticle, then the soft enemy, then normal targeting. It does not cast automatically, retry a failed cast, or change heals or macros. Use `/bcat status` to check the active settings. Combat-restricted changes take effect after combat.
4. **Friendly soft targeting:** In a group or the solo raid test, RB + Left toggles Party D-Pad and RB + Right toggles Healing Stick. LB and RB + Up / Down remain native. A living friendly target takes priority until you make a new pick. A successful pick clears a friendly lock but preserves an enemy lock, including in the solo test. Joining a group shows only an arrow at your own frame. The picker starts off. When active, a bronze-trimmed iron badge above the D-pad shows a directional pad or **R** for Healing Stick. Turning it off keeps the position but stops spell routing. Leaving the group, ending a solo test or reloading the UI resets both mode and position. Outside a group and the test, controls revert to normal. `/bcat speed normal|fast|fastest` adjusts stick repeat speed (default: Fast).

5. Enable **Solo raid test** under the preview. On **Test raid size**, press left/right or A to select 5, 10, 20 or 40 native raid frames bound to `player` (default 10). They use your raid layout settings and hide in groups or Edit Mode.

6. **Double-tap bars (preview, on by default):** on page 1, double-tap and hold LT or RT to use or edit the corresponding eight slots on page 3. The slots are shared, not copied. Use the native spellbook or action editor to bind. `/bcat double off` disables it. Flyout and hold-release actions are not supported. The feature pauses when Gamepad UI Plus or Controller Forever is loaded.

## 美术与开发

- 运行插件无需 Python。仓库已包含完整贴图。银渐层抱剑图标由 [ChatCat](https://github.com/Cat-Forever/ChatCat-Forever) 系列图标改绘，两个三角标记及动画由几何公式生成，不包含 Controller Forever 的代码或素材。
- 如需重新生成素材，请安装 Pillow、NumPy。`python tools/paint_icon.py <ChatCat.png路径>` 重绘图标；`python tools/markers.py` 生成两套 128 帧动画贴图；`python tools/party_mode.py` 生成选人标识（需要 Times New Roman 粗体）；`python tools/preview.py` 生成示意图（需要 Windows 微软雅黑）。
- 在仓库根目录执行 `python tools/package.py`，生成可直接解压到 `AddOns` 的 `dist/BattleCat-1.3.13.zip`。打包只使用 Python 标准库。
- 离线测试使用 Lua 5.1：`lua tests/battlecat.lua`、`lua tests/casting.lua` 和 `lua tests/friends.lua`。可选：将 `FOREVER_UI` 指向本地解出的客户端 UI 目录 `Interface/AddOns`，让施法和友方测试加载原生 `SecureTemplates.lua`，友方测试还会加载 `SecureHandlers.lua` 和 `SecureStateDriver.lua`。离线模拟不能替代游戏实测。
