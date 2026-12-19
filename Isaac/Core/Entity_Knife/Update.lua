--#region Dependencies

local c = require("Isaac.Constants")
local g = require("Isaac.Global")
local e = require("Isaac.Enums")

local Math = require("General.Math")
local VectorUtils = require("General.Math.VectorUtils")
local Bitset128Utils = require("General.VanillaAPI.BitSet128")
local ColorUtils = require("General.VanillaAPI.Color")
local IHomingLaser = require("Isaac.Utils.HomingLaser")
local IsaacUtils = require("Isaac.Utils.Common")
local ISprite = require("Isaac.Interface.ANM2")
local IAnimationState = ISprite.AnimationState
local HitList = require("Isaac.Utils.HitList")
local IManager = require("Isaac.Interface.Manager")
local IGame = require("Isaac.Interface.Game")
local IRoom = require("Isaac.Interface.Room")
local IEntityList = require("Isaac.Interface.EntityList")
local IEntity = require("Isaac.Interface.Entity")
local IEntityPtr = IEntity.EntityPtr
local IEntityPlayer = require("Isaac.Interface.Entity_Player")
local IEntityTear = require("Isaac.Interface.Entity_Tear")
local IEntityLaser = require("Isaac.Interface.Entity_Laser")
local IEntityKnife = require("Isaac.Interface.Entity_Knife")
local IGridEntity = require("Isaac.Interface.GridEntity")
local LuaCallbacks = require("LuaEngine.Callbacks")

local eKnifeEntityFlags = e.eKnifeEntityFlags

--#endregion

--#region Local Components

---@class Knife.WeaponTraits
---@field requiredWeapon WeaponType | integer
---@field isBoneClub boolean
---@field isSword boolean

---@class Knife.Tip
---@field tip Vector

---@class Knife.PushAngle
---@field angle number

--#endregion

local VECTOR_ZERO = c.VECTOR_ZERO
local BITSET_ZERO = c.BITSET_ZERO

local SOUND_HOLD_KNIFE = SoundEffect.SOUND_SCAMPER
local SOUND_HYDRO_BOUNCE = SoundEffect.SOUND_TEARIMPACTS

local Misc = {}

local Knife = {}
local KnifeBase = {}
local HeldKnife = {}
local FlyingKnife = {}
local KnifeProjectile = {}
local KnifeYesMother = {}
local SwingHitbox = {}
local Sword = {}

local NotchedAxe = {}
local Orbit = {}
local Continuum = {}
local Homing = {}
local Wiggle = {}
local BigSpiral = {}
local Spiral = {}
local Square = {}
local Brimstone = {}
local Technology = {}
local TechX = {}
local MysteriousLiquidCreep = {}
local Pulse = {}
local Wait = {}
local Attractor = {}
local Ludovico = {}
local HydroBounce = {}

--#region Misc

---@param gridEntity Component.GridEntity
---@param direction Vector
function Misc.make_bridge_from_direction(gridEntity, direction)
    direction = VectorUtils.GetAxisAlignedUnitVector(direction)
    if VectorUtils.Equals(direction, VECTOR_ZERO) then
        return
    end

    local pitPosition = IGridEntity.GetPosition(gridEntity) + direction * 40.0
    local room = g.Game.m_level.m_room
    local gridIdx = IRoom.GetGridIndex(room, pitPosition)
    if gridIdx <= 0 then
        return
    end

    local pit = IRoom.GetGridEntity(room, gridIdx)
    IRoom.TryMakeBridge(room, pit, gridEntity)
end

--#endregion

--#region Knife

local KNIFE_TRAITS = {requiredWeapon = WeaponType.WEAPON_KNIFE, isBoneClub = false, isSword = false}
local BONE_TRAITS = {requiredWeapon = WeaponType.WEAPON_BONE, isBoneClub = true, isSword = false}
local SWORD_TRAITS = {requiredWeapon = WeaponType.WEAPON_SPIRIT_SWORD, isBoneClub = false, isSword = true}

local Knife_TRAITS = {
    [KnifeVariant.BONE_CLUB] = BONE_TRAITS,
    [KnifeVariant.BONE_SCYTHE] = BONE_TRAITS,
    [KnifeVariant.BERSERK_CLUB] = BONE_TRAITS,
    [KnifeVariant.BAG_OF_CRAFTING] = BONE_TRAITS,
    [KnifeVariant.SUMPTORIUM] = KNIFE_TRAITS,
    [8] = BONE_TRAITS,
    [KnifeVariant.NOTCHED_AXE] = BONE_TRAITS,
    [KnifeVariant.SPIRIT_SWORD] = SWORD_TRAITS,
    [KnifeVariant.TECH_SWORD] = SWORD_TRAITS,
}

local Knife_MULTIDIMENSIONAL_COLORS = {
    Color(-1, -1, -1, 1, 1, 1, 1),
    Color(-0.33, -0.33, -0.33, 1, 0.66, 0.66, 0.66),
    Color(0.33, 0.33, 0.33, 1, 0.33, 0.33, 0.33),
    Color(1, 1, 1, 1, 0, 0, 0),
    Color(0.33, 0.33, 0.33, 1, 0.33, 0.33, 0.33),
    Color(-0.33, -0.33, -0.33, 1, 0.66, 0.66, 0.66),
}

---@param entity Component.Entity.Knife
---@return Knife.WeaponTraits
function Knife.GetTraits(entity)
    local traits = Knife_TRAITS[entity.m_variant] or KNIFE_TRAITS
    return {
        requiredWeapon = traits.requiredWeapon,
        isBoneClub = traits.isBoneClub,
        isSword = traits.isSword
    }
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
---@return number
function Knife.GetHeldDistance(entity, traits)
    local heldDistance =  traits.isSword and 0.1
        or traits.isBoneClub and 4.0
        or 30.0

    local parent = entity.m_parent.ref
    ---@cast parent Component.Entity
    if parent.m_type == EntityType.ENTITY_TEAR and not traits.isBoneClub then
        ---@cast parent Component.Entity.Tear
        heldDistance = parent.m_fScale * 20.0
    end

    return heldDistance
end

---@param entity Component.Entity.Knife
---@return boolean
function Knife.NeedsWeapon(entity)
    local variant = entity.m_variant
    return variant ~= KnifeVariant.BAG_OF_CRAFTING
        and variant ~= 8
        and variant ~= KnifeVariant.NOTCHED_AXE
end

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@return boolean
function Knife.IsOneTimeUse(entity, primaryKnife)
    local variant = entity.m_variant
    return primaryKnife ~= entity
        or variant == KnifeVariant.BAG_OF_CRAFTING
        or variant == 8
end

---@param entity Component.Entity.Knife
function Knife.UpdateMultidimensional(entity)
    if not entity.m_multidimensional_applied then
        return
    end

    local idx = (IEntity.GetFrameCount(entity) // 2) % 6
    local color = ColorUtils.Multiply(entity.m_color, Knife_MULTIDIMENSIONAL_COLORS[idx + 1])
    ISprite.SetColor(entity.m_sprite, color)
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
function Knife.update_hit_list_refresh(entity, traits)
    local interval = nil
    if (not traits.isBoneClub and not traits.isSword) then
        interval = 3
    elseif entity.m_variant == KnifeVariant.BONE_SCYTHE then
        interval = (entity.m_tearFlags & TearFlags.TEAR_WAIT) ~= BITSET_ZERO and 10 or 5
    end

    if interval and IEntity.IsFrame(entity, interval, 0) then
        HitList.Clear(entity.m_hitList)
    end
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
---@return boolean
function Knife.CanDestroyGrids(entity, player)
    if IsaacUtils.RandomInt(4) ~= 0 then
        return false
    end

    local flags = entity.m_tearFlags
    if player ~= nil then
        local hitParams = IEntityPlayer.GetTearHitParams(player, WeaponType.WEAPON_KNIFE, 1.0, 0, entity.m_spawnerEntity.ref)
        flags = flags | hitParams.tearFlags
    end

    return (flags & (TearFlags.TEAR_ACID | TearFlags.TEAR_ROCK)) ~= BITSET_ZERO
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
---@param player Component.Entity.Player?
function Knife.update_grid_collision(entity, traits, player)
    local canDamageGrid = ((not traits.isBoneClub and not traits.isSword) or entity.m_isFlying) and entity.m_visible
    if not canDamageGrid then
        return
    end

    local room = g.Game.m_level.m_room
    local idx = IRoom.GetGridIndex(room, entity.m_position)
    if idx < 0 then
        return
    end

    local gridEntity = IRoom.GetGridEntity(room, idx)
    if gridEntity ~= nil then
        local eVar9 = gridEntity.m_collisionClass
        local canDestroy = (eVar9 ~= GridCollisionClass.COLLISION_PIT and eVar9 ~= GridCollisionClass.COLLISION_NONE)
            and Knife.CanDestroyGrids(entity, player)
            and gridEntity:CanTakeDamageFromTearFlags()
        if canDestroy then
            local destroyed = gridEntity:Destroy(false)
            if destroyed then
                Misc.make_bridge_from_direction(gridEntity, Vector.FromAngle(entity.m_sprite.m_rotation + 90.0))
                return
            end
        end
    end

    IRoom.DamageGrid(g.Game.m_level.m_room, idx, 1.0)
end

--#endregion

--#region HeldKnife

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@param player Component.Entity.Player?
---@param pivotRadius number
---@param tip Knife.Tip
---@param pushAngle Knife.PushAngle
function HeldKnife.Update(entity, primaryKnife, player, pivotRadius, tip, pushAngle)
    -- update held
    if primaryKnife == entity then
        local targetRotation = entity.m_rotationOffset + entity.m_rotation
        local shouldSnap = IEntity.GetFrameCount(entity) < 2 -- is early lifetime
            or math.abs(entity.m_effectiveRotation - entity.m_rotation) <= 0.1 -- is close enough

        if shouldSnap then
            entity.m_effectiveRotation = targetRotation
        else
            local t = player and IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_TRACTOR_BEAM, false) and 1.0 or 0.3
            local rotation = Math.InterpolateAngle(entity.m_effectiveRotation, targetRotation, t)
            entity.m_effectiveRotation = rotation
        end
    else
        entity.m_isFlying = false
    end

    entity.m_targetPosition = Vector(0, 0)
    IEntity.SetTarget(entity, nil)

    if (0.0 <= entity.m_split_distance) and (primaryKnife ~= entity) then
        entity:Remove()
    end
    entity.m_split_distance = -1.0

    if entity.m_showDistance >= 0.0 then
        entity.m_visible = true
    end
    entity.m_showDistance = -1.0

    local anchor = primaryKnife.m_parent.ref
    ---@cast anchor Component.Entity
    entity.m_position = anchor.m_position + Vector.FromAngle(entity.m_effectiveRotation) * pivotRadius
    entity.m_anchorPosition = VectorUtils.Copy(anchor.m_position)
    entity.m_basePositionOffsetY = entity.m_positionOffset.Y

    VectorUtils.Assign(tip.tip, entity.m_position)
    pushAngle.angle = (entity.m_position - anchor.m_position):GetAngleDegrees()
end

--#endregion

--#region FlyingKnife

---@param entity Component.Entity.Knife
---@return number
function FlyingKnife.GetSpeed(entity)
    local speed = entity.m_timeScale
    if (entity.m_tearFlags & TearFlags.TEAR_BIG_SPIRAL ~= BITSET_ZERO) then
        speed = speed * 0.5
    elseif (entity.m_tearFlags & TearFlags.TEAR_SPIRAL ~= BITSET_ZERO) then
        speed = speed * 0.75
    end

    return speed
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
---@return number
---@return number
function FlyingKnife.GetAcceleration(entity, traits)
    local outboundPull = -2.0
    local returnPull = -5.0

    if (entity.m_tearFlags & TearFlags.TEAR_ORBIT ~= BITSET_ZERO) then
        outboundPull = -0.5
        returnPull = -0.75
    end

    if traits.isBoneClub then
        outboundPull = outboundPull * 0.75
        returnPull = returnPull * 0.75
    end

    return outboundPull, returnPull
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Knife
---@param pivotRadius number
---@return Vector
function FlyingKnife.GetForkPoint(entity, other, pivotRadius)
    local pivotAngle, pivotDistance
    if (entity.m_tearFlags & TearFlags.TEAR_ORBIT) == BITSET_ZERO then
        pivotAngle = entity.m_effectiveRotation
        pivotDistance = other.m_split_distance + pivotRadius
    else
        pivotAngle = entity.m_effectiveRotation + (other.m_split_distance * 0.5 * math.pi)
        pivotDistance = other.m_split_distance * 0.7 + pivotRadius
    end

    return entity.m_anchorPosition + (Vector.FromAngle(pivotAngle) * pivotDistance)
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
function FlyingKnife.update_throw(entity, traits)
    local speed = FlyingKnife.GetSpeed(entity)
    local velocity = entity.m_knifeVelocity
    entity.m_distance = entity.m_distance + (velocity * speed * 0.5)
    local outboundPull, returnPull = FlyingKnife.GetAcceleration(entity, traits)

    if entity.m_interpolated then
        return
    end

    local accel = velocity <= 0 and returnPull or outboundPull
    entity.m_knifeVelocity = velocity + speed * accel
    local previousVelocity = velocity

    -- started boomerang effect
    if previousVelocity > 0.0 and entity.m_knifeVelocity <= 0.0 and traits.isBoneClub then
        HitList.Clear(entity.m_hitList)
    end
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
function FlyingKnife.try_end_flying(entity, traits)
    if entity.m_distance >= 0 then
        return
    end

    entity.m_targetPosition = Vector(0, 0)
    IEntity.SetTarget(entity, nil)
    entity.m_distance = 0.0
    entity.m_isFlying = false
    entity.m_prism_applied = false
    entity.m_multidimensional_applied = false
    entity.m_positionOffset.Y = entity.m_basePositionOffsetY

    if traits.isBoneClub or traits.isSword then
        if not traits.isSword then
            ISprite.Play_Name(entity.m_sprite, "Idle", false)
        end

        IManager.PlaySound(SOUND_HOLD_KNIFE, 1.0, 2, false, 1.0)
    end
end

---@param entity Component.Entity.Knife
---@param owner Component.Entity
function FlyingKnife.update_anchor_position(entity, owner)
    local share = Math.Clamp(entity.m_distance / entity.m_maxDistance, 0.0, 1.0)
    local t = 1.0 - entity.m_charge * share * 0.8
    entity.m_anchorPosition = VectorUtils.Lerp(entity.m_anchorPosition, owner.m_position, t)
end

---@param entity Component.Entity.Knife
---@param pivotRadius number
function FlyingKnife.update_position_behavior(entity, pivotRadius)
    local selected = Orbit.UpdatePosition(entity, pivotRadius)
    if selected then return end

    -- default
    FlyingKnife.UpdatePosition(entity, pivotRadius)
end

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@param traits Knife.WeaponTraits
function FlyingKnife.sync_events(entity, primaryKnife, traits)
    if not traits.isBoneClub and not traits.isSword then
        return
    end

    -- sync start throw
    if not entity.m_isFlying then
        if not traits.isSword then
            entity.m_sprite.m_rotation = 0.0
            ISprite.Play_Name(entity.m_sprite, "Spin", false)
            local frame = IsaacUtils.RandomInt(IAnimationState.GetLength(entity.m_sprite.m_animState))
            ISprite.SetFramePrecise_int(entity.m_sprite, frame)
        end

        HitList.Clear(entity.m_hitList)
    end

    -- sync turn around
    if entity.m_knifeVelocity > 0.0 and primaryKnife.m_knifeVelocity <= 0.0 then
        HitList.Clear(entity.m_hitList)
    end
end

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
function FlyingKnife.sync_throw(entity, primaryKnife)
    entity.m_distance = primaryKnife.m_distance
    entity.m_maxDistance = primaryKnife.m_maxDistance
    entity.m_charge = primaryKnife.m_charge
    entity.m_knifeVelocity = primaryKnife.m_knifeVelocity
end

---@param entity Component.Entity.Knife
---@param pivotRadius number
function FlyingKnife.UpdatePosition(entity, pivotRadius)
    local distance = entity.m_distance + pivotRadius
    entity.m_position = entity.m_anchorPosition + (Vector.FromAngle(entity.m_effectiveRotation) * distance)
end

---@param entity Component.Entity.Knife
---@param pushAngle Knife.PushAngle
---@param pivotRadius number
function FlyingKnife.update_split(entity, pushAngle, pivotRadius)
    if entity.m_distance <= entity.m_split_distance then
        return
    end

    ---@type Component.Entity.Knife
    local knife = entity
    while knife.m_split_distance >= 0.0 do
        local fork = FlyingKnife.GetForkPoint(entity, knife, pivotRadius)
        pushAngle.angle = pushAngle.angle + knife.m_split_angle
        local position = fork + (entity.m_position - fork):Rotated(knife.m_split_angle)
        entity.m_position = position + entity.m_split_offset:Rotated(pushAngle.angle)

        local parent = knife.m_parent.ref
        if not parent or parent.m_type ~= EntityType.ENTITY_KNIFE then
            break
        end

        ---@cast parent Component.Entity.Knife
        knife = parent
    end
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function FlyingKnife.update_spiral_effect_behavior(entity, angle)
    local selected = BigSpiral.UpdateEffect(entity, angle)
    if selected then return end

    Spiral.UpdateEffect(entity, angle)
end

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@param owner Component.Entity
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
---@param pivotRadius number
---@param tip Knife.Tip
---@param pushAngle Knife.PushAngle
---@return boolean
function FlyingKnife.Update(entity, primaryKnife, owner, player, traits, pivotRadius, tip, pushAngle)
    if primaryKnife == entity then
        entity.m_effectiveRotation = Math.InterpolateAngle(entity.m_effectiveRotation, entity.m_rotationOffset + entity.m_rotation, 0.8)
        FlyingKnife.update_throw(entity, traits)
        FlyingKnife.try_end_flying(entity, traits)
    end

    if primaryKnife ~= entity then
        FlyingKnife.sync_events(entity, primaryKnife, traits)
    end

    -- try init anchor position
    if VectorUtils.Equals(entity.m_anchorPosition, Vector(0, 0)) then
        VectorUtils.Assign(entity.m_anchorPosition, owner.m_position)
    end

    if primaryKnife ~= entity then
        entity.m_isFlying = true
        FlyingKnife.sync_throw(entity, primaryKnife)
    end

    FlyingKnife.update_anchor_position(entity, owner)
    FlyingKnife.update_position_behavior(entity, pivotRadius)
    Orbit.UpdateStretch(entity)

    pushAngle.angle = (entity.m_position - owner.m_position):GetAngleDegrees()
    if (entity.m_tearFlags & TearFlags.TEAR_ORBIT) ~= BITSET_ZERO then
        pushAngle.angle = pushAngle.angle + 90.0
    end

    VectorUtils.Assign(tip.tip, entity.m_position) -- this can be avoided as the later assign just overrides it

    if entity.m_split_distance >= 0.0 then
        if entity.m_distance < entity.m_split_distance and primaryKnife ~= entity then
            entity:Remove()
            return false
        end

        FlyingKnife.update_split(entity, pushAngle, pivotRadius)
    end

    VectorUtils.Assign(tip.tip, entity.m_position)
    -- update show distance
    if entity.m_showDistance >= 0.0 and entity.m_visible == false and entity.m_showDistance > entity.m_distance then
        entity.m_visible = true
    end

    Continuum.UpdateEffect(entity)
    Homing.UpdateEffect(entity, pushAngle)
    Wiggle.UpdateEffect(entity, pushAngle)
    FlyingKnife.update_spiral_effect_behavior(entity, pushAngle)
    Square.UpdateEffect(entity, pushAngle)

    if primaryKnife == entity then
        Brimstone.UpdateEffect(entity, player)
    end

    return true
end

--#endregion

--#region Sword

local SWORD_IDLE_ANIMATION = {"IdleLeft", "IdleUp", "IdleRight", "IdleDown"}
local SWORD_CHARGED_ANIMATION = {"ChargedLeft", "ChargedUp", "ChargedRight", "ChargedDown"}

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
function Sword.FireSwordBeam(entity, player)
    if IEntity.HasEntityFlags(entity, eKnifeEntityFlags.FLAG_SWORD_BEAM) or entity.m_spinAttack_isActive then
        return
    end

    IEntity.ClearEntityFlags(entity, eKnifeEntityFlags.FLAG_SWORD_BEAM)

    -- spawn sword beam
    local velocity = Vector.FromAngle(entity.m_effectiveRotation) * 10.0

    if player then
        local inherited = IEntityPlayer.get_tear_movement_inheritance(player, velocity, false)
        velocity = (velocity + inherited) * player.m_shotSpeed
    end

    if entity.m_spinAttack_isActive then
        velocity = velocity * 2
    end

    local type, subtype = EntityType.ENTITY_TEAR, 0
    local variant = entity.m_variant == KnifeVariant.TECH_SWORD and TearVariant.TECH_SWORD_BEAM or TearVariant.SWORD_BEAM
    local swordBeam = IGame.Spawn(g.Game, type, variant, entity.m_position, velocity, entity.m_spawnerEntity.ref, subtype, IsaacUtils.Random())

    -- init sword beam
    ---@cast swordBeam Component.Entity.Tear
    if player then
        swordBeam.m_fallingAcceleration = player.m_tearFallingAcceleration
        swordBeam.m_fallingSpeed = IsaacUtils.RandomFloat() * 0.2 - player.m_tearFallingSpeed
        IEntityTear.SetHeight(swordBeam, player.m_tearHeight)
    end

    IEntityPtr.SetReference(swordBeam.m_parent, entity.m_spawnerEntity.ref)
    IEntityTear.SetTearFlags(swordBeam, entity.m_tearFlags & ~TearFlags.TEAR_FETUS)
    swordBeam.m_isFireSoundMuted = true
    swordBeam:SetColor(entity.m_color, -1, -1, false, true)
    local collisionDamage = entity.m_spinAttack_isActive and entity.m_collisionDamage * 4.0 + 4.0
        or entity.m_collisionDamage + 2.0
    swordBeam:SetCollisionDamage(collisionDamage)
    IEntityTear.SetScale(swordBeam, math.max(IEntity.GetSpriteScale(entity).X, 0.01))

    swordBeam:Update()
end

--#endregion

--#region NotchedAxe

---@param entity Component.Entity.Knife
function NotchedAxe.UpdateColor(entity)
    if entity.m_variant ~= KnifeVariant.NOTCHED_AXE then
        return
    end

    local player = IEntityKnife.GetPlayer(entity)
    if player and IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_BOOK_OF_BELIAL_PASSIVE, false) then
        local t = g.Game.m_frameCount * 0.2
        local red = math.sin(t + 0.5) * 0.17 + 0.17
        local green = math.sin(t + 0.25) * 0.1 + 0.1
        local blue = math.sin(t) * 0.25 + 0.25

        local layer = ISprite.GetLayer_Idx(entity.m_sprite, 0)
        assert(layer)
        layer.m_color:SetOffset(red, green, blue)
    else
        local layer = ISprite.GetLayer_Idx(entity.m_sprite, 0)
        assert(layer)
        layer.m_color:SetOffset(0.0, 0.0, 0.0)
    end
end

--#endregion

--#region Effects

---@param entity Component.Entity.Knife
---@param pivotRadius number
---@return boolean
function Orbit.UpdatePosition(entity, pivotRadius)
    if (entity.m_tearFlags & TearFlags.TEAR_ORBIT) == BITSET_ZERO then
        return false
    end

    local skew = Math.NormalizeAngle(entity.m_rotationOffset)
    local rotation = entity.m_effectiveRotation + (skew * 0.002 + 1.0) * (entity.m_distance * 2 * math.pi)
    local radius = (1.0 - skew * 0.02) * entity.m_distance * 0.25 + pivotRadius
    entity.m_position = entity.m_anchorPosition + (Vector.FromAngle(rotation) * radius)
    return true
end

---@param entity Component.Entity.Knife
function Orbit.UpdateStretch(entity)
    local stretchVec = entity.m_distance * Vector(2.0e-4, 0.0014) * math.abs(entity.m_knifeVelocity) + 1.0
    local stretch = stretchVec.Y > stretchVec.X and stretchVec.Y or stretchVec.X
    IEntity.SetSize(entity, stretch * entity.m_config.collisionRadius, stretchVec / stretch, -1)
end

---@param entity Component.Entity.Knife
function Continuum.UpdateEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_CONTINUUM) == BITSET_ZERO then
        return
    end

    IEntityKnife.ScreenWrap(entity)
end

---@param entity Component.Entity.Knife
---@return boolean
function Continuum.UpdateProjectileEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_CONTINUUM) == BITSET_ZERO then
        return false
    end

    entity.m_position = IRoom.ScreenWrapPositionSquare(g.Game.m_level.m_room, entity.m_position, -200.0)
    entity.m_tearFlags = entity.m_tearFlags & ~TearFlags.TEAR_CONTINUUM & ~TearFlags.TEAR_ORBIT

    ---@bug this is extremely unsafe, as the function expects a valid source (but the paths taken seems to not ever cause a pointer dereference)
    local source = entity.m_parent.ref.m_parent.ref
    ---@cast source Component.Entity
    local direction = entity.m_velocity:Normalized()
    IEntityKnife.InitHomingPath(entity, direction, source, IsaacUtils.RandomFloat() * 50.0 - (50.0 / 2))
    return true
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function Homing.UpdateEffect(entity, angle)
    if (entity.m_tearFlags & TearFlags.TEAR_HOMING) == BITSET_ZERO then
        return
    end

    IEntityKnife.HomeIn(entity, angle.angle)
end

---@param entity Component.Entity.Knife
function Homing.UpdateLudovicoEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_HOMING) == BITSET_ZERO then
        return
    end

    local SEARCH_RADIUS = 150.0

    local target = entity.m_target.ref
    local position = entity.m_position
    if target ~= nil then
        entity.m_velocity = entity.m_velocity - (position - target.m_position):Normalized()
        if ((target.m_position - entity.m_position):LengthSquared() > SEARCH_RADIUS ^ 2) then
            IEntity.SetTarget(entity, nil)
        end

        return
    end

    -- find new target
    local lowestDistanceSquared = SEARCH_RADIUS ^ 2
    local newTarget = nil
    local candidates = IEntityList.QueryRadius(g.Game.m_level.m_room.m_entityList, position, SEARCH_RADIUS, EntityPartition.ENEMY)

    for i = 1, #candidates, 1 do
        local other = candidates[i]
        if IEntity.IsVulnerableEnemy(other, nil) and not IEntity.HasMortalDamage(other) then
            local distanceSquared = (other.m_position - entity.m_position):LengthSquared()
            if distanceSquared < lowestDistanceSquared then
                lowestDistanceSquared = distanceSquared
                newTarget = other
            end
        end
    end

    IEntity.SetTarget(entity, newTarget)
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function Wiggle.UpdateEffect(entity, angle)
    if (entity.m_tearFlags & TearFlags.TEAR_WIGGLE) == BITSET_ZERO then
    end

    IEntityKnife.Wiggle(entity, angle.angle)
end

---@param entity Component.Entity.Knife
function Wiggle.UpdateLudovicoEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_WIGGLE) == BITSET_ZERO then
        return
    end

    local across = Vector(entity.m_velocity.Y, -entity.m_velocity.X):Normalized()
    local sway = math.min((entity.m_velocity:Length()) * 0.5, 30.0)
    entity.m_position = entity.m_position + across * (math.sin(g.Game.m_frameCount * 0.4) * sway)
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function BigSpiral.UpdateEffect(entity, angle)
    if (entity.m_tearFlags & TearFlags.TEAR_BIG_SPIRAL) == BITSET_ZERO then
        return false
    end

    local phase = 0
    if IEntityKnife.GetPrimaryKnife(entity) ~= entity then
        phase = RNG(entity.m_initSeed, 35):RandomFloat() * 360.0
    end

    local turn = entity.m_distance * 2
    local reach = Math.Clamp(entity.m_distance * 0.5, 0.0, 180.0)
    entity.m_position = entity.m_position + Vector.FromAngle(turn + phase):Rotated(angle.angle) * reach
    angle.angle = angle.angle + turn + 90.0 + phase
    return true
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function Spiral.UpdateEffect(entity, angle)
    if (entity.m_tearFlags & TearFlags.TEAR_SPIRAL) == BITSET_ZERO then
        return false
    end

    local phase = 0
    if IEntityKnife.GetPrimaryKnife(entity) ~= entity then
        phase = RNG(entity.m_initSeed, 35):RandomFloat() * 360.0
    end

    local turn = entity.m_distance * 3
    local reach = Math.Clamp(entity.m_distance * 0.5, 0.0, 50.0)
    entity.m_position = entity.m_position + Vector.FromAngle(turn + phase):Rotated(angle.angle) * reach
    angle.angle = angle.angle + turn + 90.0 + phase
    return true
end

---@param entity Component.Entity.Knife
---@param angle Knife.PushAngle
function Square.UpdateEffect(entity, angle)
    if (entity.m_tearFlags & TearFlags.TEAR_SQUARE) == BITSET_ZERO then
        return
    end

    local phase = 0
    if IEntityKnife.GetPrimaryKnife(entity) ~= entity then
        phase = RNG(entity.m_initSeed, 35):RandomFloat() * 120.0
    end

    local ahead = Vector.FromAngle(angle.angle)
    local side = ahead:Rotated(90.0)
    local leg = math.fmod(phase + entity.m_distance, 120.0)

    local forward, across
    if leg < 40.0 then
        forward = leg * 20.0 / 40.0
        across = -15.0
    elseif leg < 60.0 then
        forward = (60.0 - leg) * 20.0 / 20.0
        across = -(15.0 - (leg - 40.0) * 30.0 / 20.0)
        angle.angle = angle.angle - 90.0
    elseif leg < 100.0 then
        forward = (leg - 60.0) * 20.0 / 40.0
        across = 15.0
    else
        forward = (120.0 - leg) * 20.0 / 20
        across = 15.0 - (leg - 100.0) * 30.0 / 20.0
        angle.angle = angle.angle + 90.0
    end

    entity.m_position = entity.m_position + (ahead * forward) + (side * across)
end

---@param entity Component.Entity.Knife
function Wait.UpdateSwingHitboxEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_WAIT) == BITSET_ZERO then
        return
    end

    local frame = ISprite.GetFrame(entity.m_sprite)
    if frame < 5 then
        entity.m_velocity = Vector(0, 0)
    else
        entity.m_velocity = Vector.FromAngle(entity.m_effectiveRotation) * 16.0
    end
end

---@param entity Component.Entity.Knife
function Attractor.UpdateEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_ATTRACTOR) == BITSET_ZERO then
        return
    end

    local force = 1.0
    if entity.m_subtype == KnifeSubType.CLUB_HITBOX then
        force = 20.0
    elseif entity.m_isFlying then
        force = Math.MapToRange(entity.m_distance, {0.0, 100.0}, {1.0, 30.0}, true)
    end

    IGame.UpdateStrangeAttractor(g.Game, entity.m_position, force, 250.0)
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
function Brimstone.UpdateEffect(entity, player)
    if not player or not IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_BRIMSTONE, false) then
        return
    end

    local shouldSpawn = entity.m_knifeVelocity < 0.0 and IEntity.IsFrame(entity, 2, 0) -- on return and at a rate of 15 ups
    if not shouldSpawn then
        return
    end

    local parent = entity.m_parent.ref
    ---@cast parent Component.Entity
    local position = parent.m_position + Vector.FromAngle(entity.m_rotation) * 30.0
    local knife = IGame.Spawn(g.Game, EntityType.ENTITY_KNIFE, 0, position, Vector(0, 0), player, 1, IsaacUtils.Random())
    if knife == nil then
        return
    end

    ---@cast knife Component.Entity.Knife
    knife.m_positionOffset = Vector(0.0, -10.0)
    knife:SetCollisionDamage(entity.m_collisionDamage * 0.4)
    knife:SetColor(entity.m_sprite.m_color, -1, -1, false, true)
    IHomingLaser.Assign(knife.m_bezierPath, entity.m_bezierPath)
    IEntity.SetParent(knife, entity)
    Bitset128Utils.Assign(knife.m_tearFlags, entity.m_tearFlags)
    local direction = Vector.FromAngle(entity.m_rotation)
    IEntityKnife.InitHomingPath(knife, direction, entity, IsaacUtils.RandomFloat() * 50.0 - (50.0 / 2))
    ISprite.SetScale(knife.m_sprite, entity.m_sprite.m_scale)

    knife:Update()
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
function Technology.UpdateLaser(entity, player)
    if not entity.m_isFlying or entity.m_isDead then
        local laser = entity.m_technologyLaser.ref
        if laser ~= nil then
            laser:Remove()
        end

        return
    end

    if (player == nil or not IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_TECHNOLOGY, false)) then
        return
    end

    local laser = entity.m_technologyLaser.ref
    ---@cast laser Component.Entity.Laser?
    local isNew = false

    if laser == nil then
        laser = IEntityLaser.ShootAngle(LaserVariant.THIN_RED, player.m_position, 0.0, -1, player.m_positionOffset + Vector(0.0, -8.0), player, false)
        ---@cast laser Component.Entity.Laser
        local bannedFlags = TearFlags.TEAR_WIGGLE | TearFlags.TEAR_SQUARE | TearFlags.TEAR_SPIRAL | TearFlags.TEAR_BIG_SPIRAL | TearFlags.TEAR_ORBIT
        laser.m_tearFlags = entity.m_tearFlags & ~bannedFlags
        laser:SetColor(player.m_laserColor, -1, -1, false, true)
        laser:SetCollisionDamage(entity.m_charge * entity.m_collisionDamage)
        laser.m_mass = 0.0
        IEntityPtr.SetReference(entity.m_technologyLaser, laser)
        isNew = true
    end

    if laser ~= nil then
        local laserToEntity = entity.m_position - laser.m_position
        IEntityLaser.SetAngle(laser, laserToEntity:GetAngleDegrees())
        laser.m_maxDistance = laserToEntity:Length()
        laser.m_depthOffset = (laserToEntity.Y >= -0.5) and 3000.0 or -10.0
    end

    if isNew then
        entity.m_technologyLaser.ref:Update()
    end
end

---@param entity Component.Entity.Knife
function TechX.UpdateLaser(entity)
    if not entity.m_isFlying or entity.m_isDead then
        local laser = entity.m_techXLaser.ref
        ---@cast laser Component.Entity.Laser?
        if laser ~= nil then
            local timeout = laser.m_timeout
            if timeout < 9 then
                laser.m_sprite.m_color.A =  entity.m_color.A * math.min(timeout, 8) / 8
                laser.m_radius = laser.m_radius + 4.0
            else
                laser.m_timeout = 8
            end
        end
    end
end

---@param entity Component.Entity.Knife
function MysteriousLiquidCreep.UpdateEffect(entity)
    if not entity.m_isFlying or not entity.m_visible then
        return
    end

    if (entity.m_tearFlags & TearFlags.TEAR_MYSTERIOUS_LIQUID_CREEP) == BITSET_ZERO then
        return
    end

    local trigger = IEntity.IsFrame(entity, 2, 0) and IsaacUtils.RandomInt(2) == 0
    if not trigger then
        return
    end

    local position = IRoom.GetClampedPositionSquare(g.Game.m_level.m_room, entity.m_position, 15.0)
    local creep = IGame.Spawn(g.Game, EntityType.ENTITY_EFFECT, EffectVariant.PLAYER_CREEP_GREEN, position, VECTOR_ZERO, entity.m_spawnerEntity.ref, 0, IsaacUtils.Random())
    ---@cast creep Component.Entity.Effect

    creep.m_timeout = 30
    creep.m_lifeSpan = 30
    ISprite.SetScale(creep.m_sprite, Vector(0.4, 0.4) * entity.m_sprite.m_scale.X)
    creep:Update()
end

---@param entity Component.Entity.Knife
---@param radius Ref<number>
---@param time number
function Pulse.LudovicoRingModifier(entity, radius, time)
    if (entity.m_tearFlags & TearFlags.TEAR_PULSE) == BITSET_ZERO then
        return
    end

    local t = math.sin(time * 0.3)
    radius.value = ((t + 1.0) * 0.5 * 0.5 + 1.0) * radius.value
end

---@param entity Component.Entity.Knife
---@return boolean
function Ludovico.CanGoTroughWalls(entity)
    return (entity.m_tearFlags & TearFlags.TEAR_CONTINUUM) ~= BITSET_ZERO
end

---@param entity Component.Entity.Knife
function Ludovico.update_ring(entity)
    ---@type Component.Entity.Knife[]
    local ring = {}
    local child = entity.m_child.ref
    while child ~= nil do
        table.insert(ring, child)
        child = child.m_child.ref
    end

    local time = g.Game.m_frameCount
    if entity.m_interpolated then
        time = time + 0.5
    end

    local ringRotation = time * 6.0
    for i = 1, #ring, 1 do
        local it = i - 1
        local entry = ring[i]
        entry.m_velocity = VectorUtils.Copy(entity.m_velocity)

        local rotation = (it / #ring * 360.0) + ringRotation
        local radius = {value = entity.m_size * 5.0}
        Pulse.LudovicoRingModifier(entity, radius, time)

        entry.m_position = entity.m_position + Vector.FromAngle(rotation) * radius.value
        entry.m_sprite.m_rotation = Math.NormalizeAngle(rotation - 90.0)
        entry:SetColor(entity.m_sprite.m_color, -1, -1, false, true)
        Bitset128Utils.Assign(entry.m_tearFlags, entity.m_tearFlags)
        entry:SetCollisionDamage(entity.m_collisionDamage)
    end
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
function Ludovico.Update(entity, traits)
    local player = entity.m_parent.ref
    ---@cast player Component.Entity
    if player.m_type ~= EntityType.ENTITY_PLAYER then
        return
    end

    ---@cast player Component.Entity.Player
    if not IEntityPlayer.HasWeaponType(player, traits.requiredWeapon) then
        entity:Remove()
    end

    entity.m_isFlying = false

    local velocity = entity.m_velocity
    if (0.1 < velocity:LengthSquared()) then
        local targetAngle = velocity:GetAngleDegrees() - 90.0
        entity.m_sprite.m_rotation = Math.InterpolateAngle(entity.m_sprite.m_rotation, targetAngle, 0.24)
    end
    ISprite.GetLayer_Idx(entity.m_sprite, 0).m_flipX = 0.0 < entity.m_sprite.m_rotation

    Continuum.UpdateEffect(entity)
    Homing.UpdateLudovicoEffect(entity)
    Wiggle.UpdateLudovicoEffect(entity)

    if not Ludovico.CanGoTroughWalls(entity) then
        entity.m_position = IRoom.GetClampedPositionSquare(g.Game.m_level.m_room, entity.m_position, 0.0)
    end

    Ludovico.update_ring(entity)
end

---@param entity Component.Entity.Knife
function HydroBounce.land(entity)
    entity.m_height = 0.0
    local fallingSpeed = entity.m_fallingSpeed
    local fallingSpeed = (entity.m_velocity <= 0.0 or fallingSpeed <= 0.5) and 0.0 or fallingSpeed * -0.8
    entity.m_fallingSpeed = fallingSpeed

    local position = entity.m_position
    local splash = IGame.Spawn(g.Game, EntityType.ENTITY_EFFECT, EffectVariant.RIPPLE_POOF, position, VECTOR_ZERO, nil, 0, IsaacUtils.Random())
    ISprite.SetScale(splash.m_sprite, Vector(0.75, 0.75))
    splash:SetColor(entity.m_sprite.m_color, -1, -1, false, true)
    splash:Update()

    IManager.PlaySound(SOUND_HYDRO_BOUNCE, 0.5, 2, false, 1.0)
    IEntityTear.TearSplashDamage(position, 30.0, entity.m_collisionDamage, entity, entity.m_tearFlags)
end

---@param entity Component.Entity.Knife
---@param traits Knife.WeaponTraits
function HydroBounce.UpdateEffect(entity, traits)
    if not entity.m_isFlying or (entity.m_tearFlags & TearFlags.TEAR_HYDROBOUNCE) == BITSET_ZERO then
        return
    end

    local height = entity.m_height
    local fallingSpeed = entity.m_fallingSpeed
    if height < 0.0 or fallingSpeed < 0.0 then
        height = height + fallingSpeed
        entity.m_height = height

        fallingSpeed = (entity.m_knifeVelocity <= 0.0) and math.max(height * -0.1 , entity.m_fallingSpeed) or fallingSpeed + 1.5
        entity.m_fallingSpeed = fallingSpeed

        if 0.0 <= height then
            HydroBounce.land(entity)
        end
    end

    entity.m_positionOffset.Y = height + entity.m_basePositionOffsetY

    if not traits.isBoneClub and not traits.isSword then
        local tilt = Vector(entity.m_knifeVelocity, -fallingSpeed):GetAngleDegrees()
        tilt = tilt * math.sin(Math.DegreesToRadians(entity.m_sprite.m_rotation)) -- adjust based on knife direction
        entity.m_sprite.m_rotation = entity.m_sprite.m_rotation + tilt

        if entity.m_knifeVelocity < 0.0 then
            local layer = ISprite.GetLayer_Idx(entity.m_sprite, 0)
            ---@cast layer Component.Sprite.LayerState
            layer.m_flipX = not layer.m_flipX
        end
    end
end

---@param entity Component.Entity.Knife
function HydroBounce.UpdateKnifeProjectileEffect(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_HYDROBOUNCE) == BITSET_ZERO then
        return
    end

    if IEntity.GetFrameCount(entity) == 1 then
        entity.m_fallingSpeed = -5.0 - IsaacUtils.RandomFloat() * 3.0
    end

    local height = entity.m_height
    if height < 0.0 or entity.m_fallingSpeed < 0.0 then
        local fallingSpeed = entity.m_fallingSpeed + 1.5
        height = height + entity.m_fallingSpeed
        entity.m_height = height + entity.m_fallingSpeed
        entity.m_fallingSpeed = fallingSpeed

        if height >= 0.0 then
            HydroBounce.land(entity)
        end
    end

    entity.m_positionOffset.Y = entity.m_basePositionOffsetY + height
end

--#endregion

---@param owner Component.Entity
---@param weapon WeaponType
---@return boolean
local function owner_is_armed(owner, weapon)
    if owner.m_type == EntityType.ENTITY_PLAYER then
        ---@cast owner Component.Entity.Player
        return IEntityPlayer.HasWeaponType(owner, weapon)
    end

    if owner.m_type == EntityType.ENTITY_FAMILIAR then
        ---@cast owner Component.Entity.Familiar
        local player = owner.m_player
        return player and IEntityPlayer.HasWeaponType(player, weapon)
    end

    return true
end

--#region KnifeBase

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@param traits Knife.WeaponTraits
function KnifeBase.pre_update_sync(entity, primaryKnife, traits)
    if traits.isBoneClub or traits.isSword and IEntity.GetFrameCount(entity) < 2 then
        local animation = ISprite.GetAnimation(primaryKnife.m_sprite)
        ISprite.Play_Name(entity.m_sprite, animation, false)
    end

    entity.m_rotation = primaryKnife.m_rotation
    entity.m_effectiveRotation = entity.m_rotationOffset + primaryKnife.m_effectiveRotation - primaryKnife.m_rotationOffset
    entity.m_charge = primaryKnife.m_charge

    if not entity.m_isFlying and primaryKnife.m_isFlying then
        entity.m_height = primaryKnife.m_height
        entity.m_fallingSpeed = primaryKnife.m_fallingSpeed
        entity.m_basePositionOffsetY = primaryKnife.m_basePositionOffsetY
        IEntityKnife.do_shoot_effects(entity)
    end
end

---@param entity Component.Entity.Knife
---@param primaryKnife Component.Entity.Knife
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
function KnifeBase.update_swing(entity, primaryKnife, player, traits)
    local swingHandled = false

    if traits.isSword then
        if ISprite.IsEventTriggered(entity.m_sprite, "SwingEnd") and not entity.m_interpolated then
            Sword.FireSwordBeam(entity, player)

            if entity.m_spinAttack_isActive and entity.m_spinAttack_remainingAttacks > 1 then
                if entity.m_swingEntity.ref then
                    entity.m_swingEntity.ref:Remove()
                end

                entity.m_spinAttack_remainingAttacks = entity.m_spinAttack_remainingAttacks - 1
                IEntityKnife.SpinAttack(entity, entity.m_spinAttack_remainingAttacks, 2)
                swingHandled = true
            end

        elseif primaryKnife ~= entity and primaryKnife.m_spinAttack_isActive and not entity.m_spinAttack_isActive then
            IEntityKnife.SpinAttack(entity, primaryKnife.m_spinAttack_remainingAttacks, 0)
            swingHandled = true
        end
    end

    if primaryKnife.m_isSwinging and not primaryKnife.m_isFlying and not swingHandled then
        IEntityKnife.update_bone_swing(entity)
        swingHandled = true
    end

    if traits.isSword and not primaryKnife.m_isSwinging then
        if primaryKnife.m_isAttacking then
            local direction = IEntity.get_movement_direction_vector(Vector.FromAngle(entity.m_effectiveRotation))
            local animation = primaryKnife.m_sword_isCharged and SWORD_CHARGED_ANIMATION[direction + 1] or SWORD_IDLE_ANIMATION[direction + 1]
            ISprite.Play_Name(entity.m_sprite, animation, false)
        end

        if not swingHandled then
            IEntityKnife.update_bone_swing(entity)
        end
    end
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
---@param pivotRadius number
---@return boolean active
function KnifeBase.update_base_knife(entity, player, traits, pivotRadius)
    local primaryKnife = IEntityKnife.GetPrimaryKnife(entity)
    local owner = primaryKnife.m_parent.ref
    ---@cast owner Component.Entity

    -- check has weapon
    if Knife.NeedsWeapon(entity) then
        if not owner or not owner_is_armed(owner, traits.requiredWeapon) then
            entity:Remove()
            return false
        end
    end

    if primaryKnife ~= entity then
        KnifeBase.pre_update_sync(entity, primaryKnife, traits)
    end

    KnifeBase.update_swing(entity, primaryKnife, player, traits)

    ---@type Knife.Tip
    local tip = {tip = Vector(0, 0)}
    ---@type Knife.PushAngle
    local pushAngle = {angle = 0.0}

    if not primaryKnife.m_isFlying then
        HeldKnife.Update(entity, primaryKnife, player, pivotRadius, tip, pushAngle)
    else
        local active = FlyingKnife.Update(entity, primaryKnife, owner, player, traits, pivotRadius, tip, pushAngle)
        if not active then return false end
    end

    if not traits.isSword and not traits.isBoneClub then
        local displayRotation = Math.NormalizeAngle(pushAngle.angle - 90.0)
        entity.m_sprite.m_rotation = displayRotation
        ISprite.GetLayer_Idx(entity.m_sprite, 0).m_flipX = 0.0 < displayRotation
    elseif not entity.m_isFlying then
        local angle = (tip.tip - owner.m_position):GetAngleDegrees()
        entity.m_sprite.m_rotation = Math.NormalizeAngle(angle - 90.0)
        local frame = ISprite.GetNullFrame(entity.m_sprite, 0)
        if frame ~= nil then
            entity.m_knifeDepthOffset = frame.m_pos:Dot(Vector.FromAngle(entity.m_sprite.m_rotation))
        end
    elseif not traits.isBoneClub then
        entity.m_sprite.m_rotation = Math.NormalizeAngle(pushAngle.angle - 90.0)
    end

    entity.m_pushAngle = pushAngle.angle

    MysteriousLiquidCreep.UpdateEffect(entity)

    if Knife.IsOneTimeUse(entity, primaryKnife) and not primaryKnife.m_isFlying and not primaryKnife.m_isAttacking and not primaryKnife.m_isSwinging then
        entity:Remove()
    end

    return true
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
---@param heldDistance number
---@return boolean
function KnifeBase.update_behavior(entity, player, traits, heldDistance)
    if (entity.m_tearFlags & TearFlags.TEAR_LUDOVICO) ~= BITSET_ZERO then
        Ludovico.Update(entity, traits)
        return true
    end

    return KnifeBase.update_base_knife(entity, player, traits, heldDistance)
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
---@return boolean
function KnifeBase.Update(entity, player, traits)
    local heldDistance = Knife.GetHeldDistance(entity, traits)
    NotchedAxe.UpdateColor(entity)

    local active = KnifeBase.update_behavior(entity, player, traits, heldDistance)
    if not active then return false end

    HydroBounce.UpdateEffect(entity, traits)

    if not entity.m_interpolated then
        TechX.UpdateLaser(entity)
        Technology.UpdateLaser(entity, player)
    end

    return true
end

--#endregion

--#region KnifeProjectile

---@param entity Component.Entity.Knife
function KnifeProjectile.out_of_bounds_behavior(entity)
    local selected = Continuum.UpdateProjectileEffect(entity)
    if selected then return end

    -- default
    entity:Remove()
end

---@param entity Component.Entity.Knife
function KnifeProjectile.Update(entity)
    local bestSegment = 0
    local bestT = -100.0
    local bestDistance = 1.0e7

    for i = entity.m_pathSegment + 1, #entity.m_bezierPath - 1, 1 do
        local idx = i - 1
        local distance, closestT = IHomingLaser.distance_from_bezier_sq(entity.m_position, entity.m_bezierPath.m_bezier[i], entity.m_bezierPath[i + 1])
        if ((distance < bestDistance) and ((idx ~= entity.m_pathSegment or entity.m_pathProgress < closestT))) then
            bestT = closestT
            bestSegment = idx
            bestDistance = distance
        end
    end

    HydroBounce.UpdateKnifeProjectileEffect(entity)

    if bestT <= -99.0 then -- path not found
        entity:Remove()
    else
        local bezier = entity.m_bezierPath.m_bezier
        local startPoint = bezier[bestSegment + 1]
        local endPoint = bezier[bestSegment + 2]

        local current = IHomingLaser.GetBezierPosition(bestT, startPoint.anchor, startPoint.outgoingHandle, endPoint.incomingHandle, endPoint.anchor)
        local next = IHomingLaser.GetBezierPosition(bestT + entity.m_pathFollowSpeed, endPoint.anchor, endPoint.incomingHandle, startPoint.outgoingHandle, startPoint.anchor)

        local direction = (next - current):Normalized()
        local goal = entity.m_pathOffset * Vector(direction.X, -direction.Y) + next - entity.m_position
        IEntity.AddVelocity(entity, goal:Resized(8.0), false)

        local rotation = (entity.m_velocity + Vector(0.0, entity.m_fallingSpeed)):GetAngleDegrees()
        local displayRotation = Math.NormalizeAngle(rotation - 90.0)
        entity.m_sprite.m_rotation = displayRotation
        ISprite.GetLayer_Idx(entity.m_sprite, 0).m_flipX = 0.0 < displayRotation

        entity.m_pathSegment = bestSegment
        entity.m_pathProgress = bestT
    end

    local clampedPosition = IRoom.GetClampedPositionSquare(g.Game.m_level.m_room, entity.m_position, -200.0)
    if (clampedPosition - entity.m_position):Length() > 1.0 then -- is out of bounds
        KnifeProjectile.out_of_bounds_behavior(entity)
    end

    if IEntity.GetFrameCount(entity) > 300 then
        entity:Remove()
        return
    end
end

--#endregion

--#region KnifeYesMother

---@param entity Component.Entity.Knife
---@param parent Component.Entity
function KnifeYesMother.Update(entity, parent)
    local targetPosition = parent.m_position
    local direction = targetPosition - entity.m_position

    if direction:LengthSquared() > 900.0 then
        entity.m_position = targetPosition - direction:Resized(30.0)
    end

    local displayRotation = Math.NormalizeAngle(direction:GetAngleDegrees() + 90.0)
    entity.m_sprite.m_rotation = displayRotation
    ISprite.GetLayer_Idx(entity.m_sprite, 0).m_flipX = 0.0 < displayRotation

    IEntity.MultiplyFriction(entity, 0.7)
end

--#endregion

--#region SwingHitbox

---@param entity Component.Entity.Knife
---@return boolean
function SwingHitbox.CanMoveTowardsTarget(entity)
    return ((entity.m_tearFlags & TearFlags.TEAR_WAIT) == BITSET_ZERO or IEntity.GetFrameCount(entity) < 5)
end

---@param entity Component.Entity.Knife
---@param parent Component.Entity
function SwingHitbox.move_towards_target(entity, parent)
    local velocity
    local source = entity.m_swingSource.ref
    ---@cast source Component.Entity.Knife?
    if source == nil then
        velocity = ((parent.m_position + Vector.FromAngle(entity.m_rotation) * entity.m_targetPosition) - entity.m_position) / entity.m_friction
    else
        velocity = (source.m_position + Vector.FromAngle(entity.m_rotation) * entity.m_targetPosition) - entity.m_position
    end

    entity.m_velocity = velocity
    entity.m_effectiveRotation = entity.m_rotation
    entity.m_sprite.m_rotation = entity.m_rotation - 90.0

    local frame = ISprite.GetNullFrame(entity.m_sprite, 0)
    if frame ~= nil then
        entity.m_knifeDepthOffset = frame.m_pos:Dot(Vector.FromAngle(entity.m_sprite.m_rotation))
    end
end

---@param entity Component.Entity.Knife
---@param parent Component.Entity
function SwingHitbox.move_behavior(entity, parent)
    if SwingHitbox.CanMoveTowardsTarget(entity) and not VectorUtils.Equals(entity.m_targetPosition, VECTOR_ZERO) then
        SwingHitbox.move_towards_target(entity, parent)
    else
        Wait.UpdateSwingHitboxEffect(entity)
    end
end

---@param entity Component.Entity.Knife
---@param parent Component.Entity
function SwingHitbox.Update(entity, parent)
    if entity.m_isSwinging then
        IEntityKnife.update_bone_swing(entity)

        parent = entity.m_parent.ref
        if parent == nil then
            entity:Remove()
            return
        end
    end

    SwingHitbox.move_behavior(entity, parent)

    if not entity.m_isSwinging then
        entity:Remove()

        local source = entity.m_swingSource.ref
        ---@cast source Component.Entity.Knife?
        if source ~= nil then
            HitList.Assign(source.m_hitList, entity.m_hitList)
        end
    end
end

--#endregion

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
---@param traits Knife.WeaponTraits
local function update_entity(entity, player, traits)
    local parent = entity.m_parent.ref

    if not parent then
        entity:Remove()
        return
    end

    local subtype = entity.m_subtype
    if subtype == 0 then
        local active = KnifeBase.Update(entity, player, traits)
        if not active then return false end
    elseif subtype == KnifeSubType.PROJECTILE then
        KnifeProjectile.Update(entity)
    elseif subtype == 3 then
        KnifeYesMother.Update(entity, parent)
    elseif subtype == KnifeSubType.CLUB_HITBOX then
        SwingHitbox.Update(entity, parent)
    end
end

---@param entity Component.Entity.Knife
local function Update(entity)
    if not entity.m_interpolated then
        IEntity.MultiplyFriction(entity, 0.7)
    end

    local traits = Knife.GetTraits(entity)
    local player = IEntityKnife.GetPlayer(entity)

    local active = update_entity(entity, player, traits)
    if not active then return end

    if not entity.m_interpolated then
        Knife.UpdateMultidimensional(entity)
        Attractor.UpdateEffect(entity)
    end

    -- update size
    if (traits.isBoneClub or traits.isSword) and entity.m_isFlying then
        entity.m_size = entity.m_config.collisionRadius * entity.m_sprite.m_scale.X
    end

    Knife.update_hit_list_refresh(entity, traits)

    LuaCallbacks.PostKnifeUpdate(entity)

    if not entity.m_interpolated then
        Knife.update_grid_collision(entity, traits, player)
        IEntity.Update(entity)
    end
end

---@class Knife.Update
local Module = {}

--#region Module

Module.Update = Update

--#endregion

return Module