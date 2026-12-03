--#region Dependencies

local ILevel = require("Isaac.Interface.Level")

--#endregion

---@param level Component.Level
---@return LevelStage | integer
local function GetEffectiveStage(level)
    return ILevel.IsAltPath(level) and level.m_stage + 1 or level.m_stage
end

---@class Level.Misc
local Module = {}

--#region Module

Module.GetEffectiveStage = GetEffectiveStage

--#endregion

return Module