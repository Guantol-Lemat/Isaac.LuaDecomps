--#region Dependencies

local IEntityPlayer = require("Isaac.Interface.Entity_Player")
local IEntityKnife = require("Isaac.Interface.Entity_Knife")

--#endregion

---@param entity Component.Entity.Knife
---@return boolean
local function IsEnchantedNotchedAxe(entity)
    if entity.m_variant ~= KnifeVariant.NOTCHED_AXE then
        return false
    end

    local player = IEntityKnife.GetPlayer(entity)
    return player and IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_BOOK_OF_BELIAL, false)
end

---@class Knife.Misc
local Module = {}

--#region Module

Module.IsEnchantedNotchedAxe = IsEnchantedNotchedAxe

--#endregion

return Module