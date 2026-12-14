--#region Dependencies



--#endregion

---@param homingLaser Component.Laser.HomingLaser
---@param source Component.Laser.HomingLaser
local function Assign(homingLaser, source)
end

---@param t number
---@param startPos Vector
---@param control1Pos Vector
---@param control2 Vector
---@param endPos Vector
---@return Vector
local function GetBezierPosition(t, startPos, control1Pos, control2, endPos)
    local u = 1.0 - t

    local startWeight = u ^ 3
    local control1Weight = 3.0 * (t * (u ^ 2))
    local control2Weight = 3.0 * (u * (t ^ 2))
    local endWeight = t ^ 3

    return startPos * startWeight + control1Pos * control1Weight + control2 * control2Weight + endPos * endWeight
end

---@param point Vector
---@param begin Component.BezierPoint
---@param last Component.BezierPoint
---@return number distanceSquared
---@return number closestT
local function distance_from_bezier_sq(point, begin, last)
end

---@class Utils.HomingLaser
local Module = {}

--#region Module

Module.Assign = Assign
Module.GetBezierPosition = GetBezierPosition
Module.distance_from_bezier_sq = distance_from_bezier_sq

--#endregion

return Module