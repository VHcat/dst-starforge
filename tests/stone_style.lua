local t = dofile("tests/support.lua")
local styles = require("utils/hh_stone_style")

t.test("default stone art follows existing affix flags", function()
    assert(styles.ForEffect(nil) == styles.presets.common)
    assert(styles.ForEffect({can_add=true}) == styles.presets.common)
    assert(styles.ForEffect({can_add=false}) == styles.presets.rare)
    assert(styles.ForEffect({is_suit=true, can_add=true}) == styles.presets.set)
    assert(styles.ForEffect({can_add=true, stone_style=styles.Parse("set")}) == styles.presets.set)
end)

t.test("external icon and optional ground symbol are validated as pairs", function()
    for _, spec in ipairs({"missing", {}, {atlas="a.xml", image="bad.tex"},
            {atlas="a.xml", image="test", build="incomplete"}}) do
        local style, err = styles.Parse(spec)
        assert(style == nil and err)
    end
    local spec = {atlas="mod/frost.xml", image="mod_frost", build="mod_build", symbol="crystal"}
    local style = styles.Parse(spec)
    spec.image = "changed"
    assert(style.image == "mod_frost" and style.symbol == "crystal")
end)

t.test("classic appearance uses the custom symbol and leaves selected skins intact", function()
    local inv = { ChangeImageName = function(self, name) self.name = name end }
    local symbol
    local item = { components={inventoryitem=inv}, AnimState={
        OverrideSymbol=function(_, target, build, name)
            assert(target == "hh_remove_stone")
            symbol = build .. "/" .. name
        end,
    } }
    local effect = {stone_style=styles.Parse({atlas="mod.xml", image="mod_ice", build="mod", symbol="ice"})}
    styles.Apply(item, effect)
    assert(inv.atlasname == "mod.xml" and inv.name == "mod_ice" and symbol == "mod/ice")
    item.g_item_skin = "hh_skin_stone_star"
    styles.Apply(item, nil)
    assert(inv.name == "mod_ice" and symbol == "mod/ice")
    item.g_item_skin = "hh_effect_stone"
    styles.Apply(item, nil)
    assert(inv.name == "hh_effect_stone" and inv.atlasname == styles.atlas)
end)

return t.count
