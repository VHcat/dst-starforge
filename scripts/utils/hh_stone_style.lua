local M = { atlas = "images/hh_icon/hh_enchantment_stones.xml", build = "hh_enchantment_stones" }

local function builtin(image)
    return { atlas = M.atlas, image = image, build = M.build, symbol = image }
end

M.presets = {
    common = builtin("hh_effect_stone"),
    rare = builtin("hh_effect_stone_rare"),
    set = builtin("hh_effect_stone_set"),
}

local catalog_shapes = { hook=true, crosscut=true, shear=true, ["veiled-core"]=true,
    echo=true, keystone=true, tide=true }
local catalog_colors = { amber=true, frost=true, jade=true, ember=true, violet=true,
    rose=true, pearl=true, lime=true }
local function effect_tier(effect)
    if effect and effect.is_suit then return "set" end
    if effect and not effect.can_add then return "rare" end
    return "common"
end

-- External styles are copied once, so a mod can reuse or edit its input table.
function M.Parse(spec, effect)
    if spec == nil then return nil end
    if type(spec) == "string" and M.presets[spec] then return M.presets[spec] end
    if type(spec) == "table" and spec.shape ~= nil then
        local tier = spec.tier or effect_tier(effect)
        local color = spec.color or "amber"
        if not catalog_shapes[spec.shape] or not M.presets[tier] or not catalog_colors[color] then
            return nil, "unknown stone_style shape, tier or color"
        end
        if spec.atlas or spec.image or spec.build or spec.symbol then
            return nil, "choose either a stone_style shape or a custom atlas"
        end
        local shape = spec.shape:gsub("-", "_")
        return { atlas="images/hh_icon/hh_stone_catalog.xml",
                 image="hh_stone_" .. shape .. "_" .. tier .. "_" .. color }
    end
    if type(spec) ~= "table" or type(spec.atlas) ~= "string" or not spec.atlas:match("%.xml$")
        or type(spec.image) ~= "string" or not spec.image:match("^[%w_%-]+$") then
        return nil, "stone_style requires a preset or {atlas='path.xml', image='texture_name'}"
    end
    if spec.build ~= nil or spec.symbol ~= nil then
        if type(spec.build) ~= "string" or spec.build == "" or type(spec.symbol) ~= "string" or spec.symbol == "" then
            return nil, "stone_style.build and stone_style.symbol must both be non-empty strings"
        end
    end
    return { atlas = spec.atlas, image = spec.image, build = spec.build, symbol = spec.symbol }
end

function M.ForEffect(effect)
    if not effect then return M.presets.common end
    if effect.stone_style then return effect.stone_style end
    return M.presets[effect_tier(effect)]
end

function M.Apply(inst, effect)
    if inst.g_item_skin and inst.g_item_skin ~= "hh_effect_stone" then return end
    local style = M.ForEffect(effect)
    local inv = inst.components.inventoryitem
    inv.atlasname = style.atlas
    inv:ChangeImageName(style.image)
    if style.build then
        inst.AnimState:OverrideSymbol("hh_remove_stone", style.build, style.symbol)
    else
        -- DST exposes ATLAS_BUILD elements as symbols (also used by mini signs).
        inst.AnimState:OverrideSymbol("hh_remove_stone", resolvefilepath(style.atlas), style.image .. ".tex")
    end
end

return M
