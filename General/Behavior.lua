--#region Dependencies



--#endregion

---@param functions (fun(...): any)[]
---@param ... unknown
---@return any ...
local function select_behavior(functions, ...)
    for i = 1, #functions, 1 do
        local results = table.pack(functions[i](...))
        if results[1] then
            return table.unpack(results, 1, results.n)
        end
    end
end

---@class Behavior
local Module = {}

--#region Module

Module.select_behavior = select_behavior

--#endregion

return Module