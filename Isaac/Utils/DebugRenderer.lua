--#region Dependencies



--#endregion

---@class Component.DebugRenderer.Shape

---@param debugRenderer Component.DebugRenderer
---@param index integer
---@param isReset boolean
---@return Component.DebugRenderer.Shape
local function Get(debugRenderer, index, isReset)
end

---@param shape Component.DebugRenderer.Shape
---@param position Vector
---@param radius number
local function Circle(shape, position, radius)
end

---@param shape Component.DebugRenderer.Shape
---@param capsule Component.Capsule
local function Capsule(shape, capsule)
end

---@class Utils.DebugRenderer.Shape
Shape = {}

---@class Utils.DebugRenderer
local Module = {
    Shape = Shape
}

--#region Module

Module.Get = Get
Shape.Circle = Circle
Shape.Capsule = Capsule

--#endregion

return Module