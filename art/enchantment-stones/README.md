# 附魔石外观接入

在现有词条配置中加入可选字段 `stone_style`，即可指定物品栏、锻造台、图鉴和掉落实体使用的外观。多个词条可以共用同一份样式表。词条 ID 继续用于存档。玩家选择其他皮肤时优先显示该皮肤，切回「经典」后恢复词条外观。

## 直接使用现有刻印

`stone_style = "common"` 使用浅刻，`"rare"` 使用亮金深刻，`"set"` 使用连接碎片的绿印。省略时，套装词条使用绿印，允许普通随机附魔的词条使用浅刻，其余使用深刻。显式指定外观只影响显示。

## 用一个色号制作自己的刻印

准备 Python 3.9+、Pillow 和 Steam 的 **Don't Starve Mod Tools**。在本文件所在目录运行以下 PowerShell 命令，把两个路径替换为自己的安装目录和目标模组目录。

```powershell
python build.py "D:/Steam/steamapps/common/Don't Starve Mod Tools/mod_tools" --tier rare --color "#659FE8" --name mymod_frostseal --mod-dir "D:/my-mod"
```

`--tier` 选择石形，`--color` 接受六位十六进制颜色。工具使用独立的 `rune-mask.png` 给符印上色，保留石壳、墨线和透明边缘。输出为目标模组的 `images/inventoryimages/mymod_frostseal.xml` 和同名 `.tex`。为纹理名和词条 ID 加上自己的模组前缀。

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
