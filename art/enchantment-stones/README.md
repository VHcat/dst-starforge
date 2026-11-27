# 附魔石外观接入

在现有词条配置中加入可选字段 `stone_style`，即可指定物品栏、锻造台、图鉴和掉落实体使用的外观。多个词条可以共用同一份样式表。词条 ID 继续用于存档。玩家选择其他皮肤时优先显示该皮肤，切回「经典」后恢复词条外观。

## 直接使用现有刻印

`stone_style = "common"` 使用浅刻，`"rare"` 使用亮金深刻，`"set"` 使用连接碎片的绿印。省略时，套装词条使用绿印，允许普通随机附魔的词条使用浅刻，其余使用深刻。显式指定外观只影响显示。

## 组合造型、品质与颜色

在 `AddSpecialEquipEffect` 的词条配置里设置以下字段，游戏会从内置图集中取图。物品栏、锻造台、图鉴和经典地面外观共用这个选择。

```lua
stone_style = { shape = "shear", tier = "rare", color = "frost" },
```

| 造型 | 辨识特征 |
| --- | --- |
| `hook` 折钩 | 斜挑石身，主刻痕在两侧折回 |
| `crosscut` 交刻 | 两段刻痕交错，从石桥下穿过 |
| `shear` 错层 | 一道断层把同一刻印分成两段 |
| `veiled-core` 藏芯 | 石壳遮住芯部，光从窄缝透出 |
| `echo` 回涡 | 两侧石肩内扣，中间凹口呼应内旋的刻印 |
| `keystone` 楔印 | 石肩一高一低，三道光槽向下汇在楔尖 |
| `tide` 叠潮 | 前高后低的两层石脊叠在一起，石面有两道潮纹 |

同一石形有三种刻印状态。普通 `common` 用短浅刻，极品 `rare` 用完整亮刻，套装 `set` 用裂隙与连光呼应成套关系。略去 `tier` 时按词条的 `is_suit`、`can_add` 选择。

颜色默认琥珀金 `amber`，还可选霜蓝 `frost`、翡翠绿 `jade`、余烬红 `ember`、暮紫 `violet`、蔷薇粉 `rose`、月白 `pearl` 和青柠 `lime`。颜色供作者标识附魔主题，外观字段只影响显示。

七种石形 × 三种刻印 × 八种色相共 168 个内置组合。选择内置组合无需自行打包图片。预览见 [外观总览](catalog-preview.png)。

## 用一个色号制作自己的刻印

准备 Python 3.9+、Pillow 和 Steam 的 **Don't Starve Mod Tools**。在本文件所在目录运行以下 PowerShell 命令，把两个路径替换为自己的安装目录和目标模组目录。

```powershell
python build.py "D:/Steam/steamapps/common/Don't Starve Mod Tools/mod_tools" --tier rare --color "#659FE8" --name mymod_frostseal --mod-dir "D:/my-mod"
```

上面的命令可增加 `--shape shear` 选择石形。每种石形在 `families/<shape>/` 有一条三格底图和同尺寸的符印遮罩。维护者更新源图后，运行 `python build.py "<mod_tools>" --catalog` 重建图集。

`--tier` 选择刻印状态，`--color` 接受六位十六进制颜色。工具使用独立的 `rune-mask.png` 给符印上色，保留石壳、墨线和透明边缘。输出为目标模组的 `images/inventoryimages/mymod_frostseal.xml` 和同名 `.tex`。为纹理名和词条 ID 加上自己的模组前缀。

已有自绘透明 PNG 时，使用 `--icon mymod_frostseal.png --mod-dir "D:/my-mod"` 代替品质、颜色和名称参数。已经有 DST 图集的作者可直接使用下面的注册方式。

## 在自己的 modmain.lua 中注册

把资源追加到现有的 `Assets` 中，然后在客户端和服务端都注册词条。示例通过 `AddGamePostInit` 等待两个模组加载。

```lua
Assets = Assets or {}
local atlas = "images/inventoryimages/mymod_frostseal.xml"
table.insert(Assets, Asset("ATLAS", atlas))
table.insert(Assets, Asset("IMAGE", "images/inventoryimages/mymod_frostseal.tex"))
table.insert(Assets, Asset("ATLAS_BUILD", atlas, 256))

AddGamePostInit(function()
    local register = GLOBAL.rawget(GLOBAL, "AddSpecialEquipEffect")
    if register then
        register("mymod_frost", {
            name = "霜刻",
            client_text = "霜",
            can_add = true,
            stone_style = { atlas = atlas, image = "mymod_frostseal" },
            -- 在这里添加自己词条的 start_fn、end_fn 等效果字段。
        })
    end
end)
```

`image` 是 XML 中元素名去掉 `.tex` 后的部分。默认使用这张图绘制地面石头，`ATLAS_BUILD` 提供地面符号。已有地面动画包时，把它加入本模组的 `Assets`，并在 `stone_style` 中同时提供 `build` 和 `symbol`。这时地面使用动画包中的符号，物品栏仍使用图集。

服务端可调用 `GLOBAL.HHSpawnStoneById("mymod_frost")` 创建测试石。完整词条字段示例见根目录的 `addNewEffect.lua`。
