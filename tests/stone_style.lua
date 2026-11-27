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

t.test("catalog styles resolve every combination to a shipped atlas element", function()
    local atlas = assert(io.open("images/hh_icon/hh_stone_catalog.xml", "rb"))
    local xml = atlas:read("*a")
    atlas:close()
    local seen = {}
    for _, shape in ipairs({"hook","crosscut","shear","veiled-core","echo","keystone","tide"}) do
        for _, tier in ipairs({"common","rare","set"}) do
            for _, color in ipairs({"amber","frost","jade","ember","violet","rose","pearl","lime"}) do
                local style = assert(styles.Parse({shape=shape, tier=tier, color=color}))
                assert(style.atlas == "images/hh_icon/hh_stone_catalog.xml")
                assert(not seen[style.image] and xml:find('name="' .. style.image .. '.tex"', 1, true))
                seen[style.image] = true
            end
        end
    end
    for _, effect in ipairs({{can_add=true}, {can_add=false}, {is_suit=true}}) do
        local style = styles.Parse({shape="hook"}, effect)
        local tier = effect.is_suit and "set" or (effect.can_add and "common" or "rare")
        assert(style.image == "hh_stone_hook_" .. tier .. "_amber")
    end
    for _, spec in ipairs({{shape="unknown"}, {shape="hook", color="unknown"},
            {shape="hook", tier="unknown"}, {shape="hook", atlas="custom.xml"}}) do
        local style, err = styles.Parse(spec)
        assert(not style and err)
    end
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
    local resolve = resolvefilepath
    resolvefilepath = function(path) return "resolved/" .. path end
    local catalog = assert(styles.Parse({shape="shear", color="frost"}, {can_add=false}))
    styles.Apply(item, {stone_style=catalog})
    resolvefilepath = resolve
    assert(inv.atlasname == catalog.atlas and inv.name == "hh_stone_shear_rare_frost")
    assert(symbol == "resolved/" .. catalog.atlas .. "/" .. inv.name .. ".tex")
end)

return t.count
