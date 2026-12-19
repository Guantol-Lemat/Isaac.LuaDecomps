--#region Dependencies

local g = require("Isaac.Global")
local c = require("Isaac.Constants")

local IsaacUtils = require("Isaac.Utils.Common")
local Math = require("General.Math")
local IVector = require("General.Math.VectorUtils")
local ISprite = require("Isaac.Interface.ANM2")
local ICapsule = require("Isaac.Utils.Capsule")
local IHitList = require("Isaac.Utils.HitList")
local IDebugRenderer = require("Isaac.Utils.DebugRenderer")
local IBitset128 = require("General.VanillaAPI.BitSet128")
local IManager = require("Isaac.Interface.Manager")
local IGame = require("Isaac.Interface.Game")
local IRoom = require("Isaac.Interface.Room")
local IEntity = require("Isaac.Interface.Entity")
local IEntityRef = IEntity.EntityRef
local IEntityPtr = IEntity.EntityPtr
local IEntityPlayer = require("Isaac.Interface.Entity_Player")
local IEntityTear = require("Isaac.Interface.Entity_Tear")
local IEntityPickup = require("Isaac.Interface.Entity_Pickup")
local IEntityKnife = require("Isaac.Interface.Entity_Knife")
local IEntityProjectile = require("Isaac.Interface.Entity_Projectile")
local IEntityList = require("Isaac.Interface.EntityList")
local IGridEntity = require("Isaac.Interface.GridEntity")

--#endregion

local VECTOR_ZERO = c.VECTOR_ZERO
local VECTOR_ONE = c.VECTOR_ONE
local BITSET_ZERO = c.BITSET_ZERO

local UNINITIALIZED_FLOAT = 0.0
local UNINITIALIZED_VECTOR = Vector(0, 0)

--#region Components

---@class Knife.Component.SwingParams
---@field baseType KnifeVariant | integer
---@field tipDistance number
---@field tipRadius number
---@field tipScale number
---@field knockback number
---@field recoil number
---@field owner Component.Entity?
---@field player Component.Entity.Player?
---@field isIdleSword boolean
---@field isTemporaryEffect boolean

---@class Knife.Component.SwingCollision
---@field center Vector
---@field hitCapsule Component.Capsule
---@field hitCapsule2 Component.Capsule
---@field queryCenter Vector
---@field queryRadius number
---@field damage number
---@field tearFlags BitSet128
---@field knockbackOrigin Vector
---@field deadEyeHit boolean
---@field animFrame integer

--#endregion

--#region Namespaces

local Player = {}
local Knife = {}
local Sword = {}
local Collision = {}
local BerserkClub = {}
local BagOfCrafting = {}
local NotchedAxe = {}
local TechSword = {}
local Wait = {}
local Technology = {}
local EvilEye = {}
local DeadEye = {}

--endregion

--#region Effects

---@param entity Component.Entity.Knife
function Wait.UpdateAnimationFrame(entity)
    if (entity.m_tearFlags & TearFlags.TEAR_WAIT) == BITSET_ZERO then
        return
    end

    local shouldStop = ISprite.GetFrame(entity.m_sprite) >= 5
        and IEntity.GetFrameCount < 30
    if shouldStop then
        ISprite.SetFramePrecise_float(entity.m_sprite, 4.0)
    end
end

---@param entity Component.Entity.Knife
---@param hitBox Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
function Technology.OnSwingFired(entity, hitBox, swingParams)
    local player = swingParams.player
    if player == nil or not IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_TECHNOLOGY, false) then
        return
    end

    local rotation = Math.NormalizeAngle(entity.m_rotationOffset) / 180.0
    local laserReach = ((rotation * 60.0 + swingParams.tipRadius + swingParams.tipDistance) * swingParams.tipScale)
    local laser = IGame.Spawn(g.Game, EntityType.ENTITY_LASER, LaserVariant.THIN_RED, hitBox.m_position, VECTOR_ZERO, player, 3, IsaacUtils.Random())
    ---@cast laser Component.Entity.Laser
    laser:SetColor(player.m_laserColor, -1, -1, false, true)
    IVector.Assign(laser.m_positionOffset, entity.m_positionOffset)
    IEntity.SetParent(laser, hitBox)
    laser.m_depthOffset = 3000.0
    IBitset128.Assign(laser.m_tearFlags, entity.m_tearFlags)
    laser:SetCollisionDamage(entity.m_collisionDamage)
    laser.m_gridHit = true
    laser.m_timeout = 3
    laser.m_radius = laserReach
    IEntity.SetSpawnerEntity(laser, player)
    laser:Update()
end

---@param entity Component.Entity.Knife
---@param hitBox Component.Entity.Knife
---@param owner Component.Entity?
---@param swingParams Knife.Component.SwingParams
function EvilEye.OnSwingFired(entity, hitBox, owner, swingParams)
    local player = swingParams.player
    if player == nil or player ~= owner or swingParams.isTemporaryEffect or not IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_EVIL_EYE, false) then
        return
    end

    local chance = math.max((15 - player.m_luck), 5)
    if IsaacUtils.RandomInt(chance) ~= 0 then
        return
    end

    local velocity = Vector.FromAngle(hitBox.m_rotation) * 3.0
    local evilEye = IGame.Spawn(g.Game, EntityType.ENTITY_EFFECT, EffectVariant.EVIL_EYE, hitBox.m_position, velocity, entity, 10, IsaacUtils.Random())
    IEntity.SetParent(evilEye, player)
end

---@param entity Component.Entity.Knife
---@param player Component.Entity.Player?
function DeadEye.OnSwingUpdate(entity, player)
    if ISprite.IsPlaying(entity.m_sprite) or player == nil or not entity.m_mainBone then
        return
    end

    if not entity.m_deadEye_hit then
        IEntityPlayer.ClearDeadEyeCharge(player)
    end
    entity.m_deadEye_hit = false
end

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function DeadEye.PostSwingCollision(entity, swingParams, collision)
    local player = swingParams.player

    if not collision.deadEyeHit or player == nil or not IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_DEAD_EYE, false) then
        return
    end

    local source = entity.m_swingSource.ref
    ---@cast source Component.Entity.Knife?
    if source ~= nil then
        if not source.m_deadEye_hit then
            IEntityPlayer.AddDeadEyeCharge(player)
        end
        source.m_deadEye_hit = true
    end
end

--#endregion

--#region Player

---@param player Component.Entity.Player
---@return boolean
function Player.TrySwingSpawnFlyEffect(player)
    local effectTriggered = IEntityPlayer.HasPlayerForm(player, PlayerForm.PLAYERFORM_GUPPY)
        or (IEntityPlayer.HasCollectible(player, CollectibleType.COLLECTIBLE_MULLIGAN, false) and IsaacUtils.RandomInt(6) == 0)
    return effectTriggered and player.m_numBlueFlies < 30
end

--#endregion

--#region Knife

---This knife variant only appears as a temporary effect from another item
function Knife.IsTemporaryEffect(entity)
    local variant = entity.m_variant
    return variant == KnifeVariant.BAG_OF_CRAFTING
        or variant == KnifeVariant.SUMPTORIUM
        or variant == KnifeVariant.NOTCHED_AXE
        or variant == 8
end

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
---@return boolean
function Knife.CanDeflect(entity, swingParams, collision)
    local variant = entity.m_variant
    local canDeflect = (collision.tearFlags & TearFlags.TEAR_SHIELDED) ~= BITSET_ZERO
           or (variant == KnifeVariant.BAG_OF_CRAFTING or variant == KnifeVariant.BERSERK_CLUB)
          or (swingParams.baseType == KnifeVariant.SPIRIT_SWORD and entity.m_spinAttack_isActive)
    return canDeflect and collision.animFrame < 5
end

---@param entity Component.Entity.Knife
---@return number
function Knife.GetSwingDamageMulti(entity)
    local variant = entity.m_variant
    return (variant == KnifeVariant.NOTCHED_AXE or variant == KnifeVariant.BONE_SCYTHE) and 1.5 or 3.0
end

---@param entity Component.Entity.Knife
---@param other Component.Entity
---@param swingParams Knife.Component.SwingParams
---@return integer
function Knife.GetSwingDamageFlags(entity, other, swingParams)
    local damageFlags = 0
    if IEntity.IsVulnerableEnemy(other, nil) and swingParams.player ~= nil and Player.TrySwingSpawnFlyEffect(swingParams.player) then
        damageFlags = damageFlags | DamageFlag.DAMAGE_SPAWN_FLY
    end

    if entity.m_variant == KnifeVariant.NOTCHED_AXE then
        damageFlags = damageFlags | DamageFlag.DAMAGE_CRUSH
    end

    if (entity.m_flags & EntityFlag.FLAG_BLEED_OUT) ~= 0 then
        damageFlags = damageFlags | DamageFlag.DAMAGE_SPAWN_TEMP_HEART
    end

    if IEntityKnife.IsEnchantedNotchedAxe(entity) then
        damageFlags = damageFlags | (1 << 33)
    end

    return damageFlags
end

---@param entity Component.Entity.Knife
---@return integer
function Knife.GetSwingDamageFlags_Pickup(entity)
    local damageFlags = 0

    if entity.m_variant == KnifeVariant.NOTCHED_AXE then
        damageFlags = damageFlags | DamageFlag.DAMAGE_CRUSH
    end

    return damageFlags
end

--#endregion

--#region Sword

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Sword.ApplySwingCollisionModifiers(entity, swingParams, collision)
    if swingParams.baseType ~= KnifeVariant.SPIRIT_SWORD then
        return
    end

    collision.hitCapsule = IEntity.get_null_capsule(entity, "Hit")
    collision.hitCapsule2 = IEntity.get_null_capsule(entity, "Hit2")
    collision.damage = entity.m_collisionDamage

    local lengthScale = 0.8
    if not swingParams.isIdleSword then
        if not entity.m_spinAttack_isActive then
            collision.damage = collision.damage * 3.0 + 3.5
            -- implicit lengthScale = 1.0
            return
        end

        collision.damage = collision.damage * 8.0 + 10.0
        lengthScale = 1.8
    end

    ICapsule.ScaleLength(collision.hitCapsule, lengthScale)
    ICapsule.ScaleLength(collision.hitCapsule2, lengthScale)
end

--#endregion

--#region Variants

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
function BerserkClub.OnInflictDamage(entity, swingParams)
    if entity.m_variant ~= KnifeVariant.BERSERK_CLUB then
        return
    end

    local player = swingParams.player
    ---@bug nil player is not checked
    ---@cast player Component.Entity.Player
    if player.m_damageCooldown < 1 then
        player.m_flags = player.m_flags | EntityFlag.FLAG_NO_DAMAGE_BLINK
    end

    IEntityPlayer.SetMinDamageCooldown(player, 15)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Pickup
---@param player Component.Entity.Player
---@return boolean
function BagOfCrafting.Collect(entity, other, player)
    if entity.m_variant == KnifeVariant.BAG_OF_CRAFTING then
        return IEntityPlayer.TryAddToBagOfCrafting(player, other)
    end

    return false
end

---@param entity Component.Entity.Knife
---@param gridEntity Component.GridEntity
---@param collision Knife.Component.SwingCollision
---@return boolean active
function NotchedAxe.CollideWithGrid(entity, gridEntity, collision)
    local room = g.Game.m_level.m_room
    if gridEntity <= GridCollisionClass.COLLISION_NONE then
        return true
    end

    local destroyed = gridEntity:Destroy(false)
    if not destroyed then
        return true
    end

    local hitDirection = IVector.GetAxisAlignedUnitVector(Vector.FromAngle(entity.m_sprite.m_rotation + 90.0))

    if not IVector.Equals(hitDirection, VECTOR_ZERO) then
        local pitPosition = IGridEntity.GetPosition(gridEntity) + (hitDirection * 40.0)
        local pitIndex = IRoom.GetGridIndex(room, pitPosition)
        if (0 <= pitIndex and pitIndex < 0x1c0) then
            local pit = IRoom.GetGridEntity(room, pitIndex)
            IRoom.TryMakeBridge(room, pit, gridEntity)
        end
    end

    local discharged = IEntityKnife.trigger_notched_axe_hit(entity, 1)
    if discharged then
        return false
    end

    collision.deadEyeHit = true
    return true
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
---@param knockbackDirection Vector
function NotchedAxe.ApplyEnchantedKnockback(entity, other, swingParams, knockbackDirection)
    if not IEntityKnife.IsEnchantedNotchedAxe(entity) then
        return
    end

    local t = Math.Clamp((other.m_mass - 10.0) / 70.0, 0.0, 1.0)
    local duration = math.floor(20.0 - t * 19.0)
    local push = knockbackDirection * 16.0
    IEntity.AddKnockback(other, IEntityRef.New(swingParams.player), push, duration, true)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
function NotchedAxe.OnInflictDamage(entity, other, swingParams)
    if not IEntityKnife.IsEnchantedNotchedAxe(entity) then
        return
    end

    IEntity.AddBurn(other, IEntityRef.New(swingParams.player), 0x5a, 0.0)
end

---@param entity Component.Entity.Knife
---@param collision Knife.Component.SwingCollision
function TechSword.ApplySwingCollisionModifiers(entity, collision)
    if entity.m_variant == KnifeVariant.TECH_SWORD then
        collision.tearFlags = collision.tearFlags | TearFlags.TEAR_SHIELDED
    end
end

--#endregion

--#region Collision

---@param npc Component.Entity.Npc
function Collision.NPC_CanMultiHit(npc)
    local npcType = npc.m_type
    return npcType == EntityType.ENTITY_POOP
        or npcType == EntityType.ENTITY_MOVABLE_TNT
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param collision Knife.Component.SwingCollision
function Collision.NPC_FireplaceCollide(entity, other, collision)
    other:TakeDamage(1000.0, 0, IEntityRef.New(entity.m_parent.ref), 0x1e)
    collision.deadEyeHit = true
end

---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
function Collision.NPC_FrozenEnemyCollide(other, swingParams)
    ---@bug player is not checked for nil
    IEntity.ForceCollide(swingParams.player, other, true)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
function Collision.NPC_MotherBallCollide(entity, other)
    if other.m_velocity.Y <= 0.0 or other.m_position.Y >= entity.m_position.Y then
        return
    end

    local ballSource = other.m_parent.ref
    other.m_state = NpcState.STATE_SPECIAL

    local swingToBallSource
    if ballSource == nil then
        swingToBallSource = other.m_position - entity.m_position
    else
        swingToBallSource = ballSource - entity.m_position
    end

    other.m_velocity = swingToBallSource:Resized(18.0)
    local reach = other.m_targetPosition:Length()
    other.m_targetPosition = swingToBallSource:Resized(reach + 0.1)
    other.m_mass = other.m_mass + 1.0
end

function Collision.NPC_ShopkeeperCollide()
    -- nothing
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
---@return boolean
function Collision.NPC_collide(entity, other, swingParams, collision)
    if other.m_isDead then
        return true
    end

    local knockbackDirection = (other.m_position - collision.knockbackOrigin):Normalized()

    -- apply knockback
    if (other.m_flags & EntityFlag.FLAG_KNOCKED_BACK) == 0 then
        local knockbackSpeed = swingParams.knockback * 50.0 / (other.m_mass + 50.0)
        IEntity.AddVelocity(other, knockbackDirection * knockbackSpeed, false)

        NotchedAxe.ApplyEnchantedKnockback(entity, other, swingParams, knockbackDirection)
    end


    local damageFlags = Knife.GetSwingDamageFlags(entity, other, swingParams)

    local hit = other:TakeDamage(collision.damage, damageFlags, IEntityRef.New(entity.m_parent.ref), 30)
    if hit then
        -- handle hit
        if IEntity.IsVulnerableEnemy(other, nil) then
            IManager.PlaySound(SoundEffect.SOUND_MEATY_DEATHS, 1.0, 10, false, 1.5)
            IEntityTear.ApplyTearFlagEffects(other, entity.m_position, collision.tearFlags, entity, collision.damage)

            BerserkClub.OnInflictDamage(entity, swingParams)
            NotchedAxe.OnInflictDamage(entity, other, swingParams)
        end

        if entity.m_variant == KnifeVariant.NOTCHED_AXE then
            local discharged = IEntityKnife.trigger_notched_axe_hit(entity, 2)
            if discharged then return false end
        end

        IEntityKnife.trigger_collision(entity, collision.center, other, other.m_position, other.m_size, collision.damage, damageFlags, false)
    end

    -- apply recoil
    if not IEntity.HasMortalDamage(other) and not entity.m_swing_recoilApplied and not entity.m_isFlying and swingParams.owner ~= nil then
        IEntity.AddVelocity(swingParams.owner, -knockbackDirection * swingParams.recoil, true)
        entity.m_swing_recoilApplied = true
        if swingParams.isIdleSword and swingParams.owner.m_type ~= EntityType.ENTITY_TEAR then
            entity.m_isAttacking = false
        end
    end

    collision.deadEyeHit = true
    return true
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
---@return boolean
function Collision.NPC_CollideBehavior(entity, other, swingParams, collision)
    local active = true
    local npcType = other.m_type
    if npcType == EntityType.ENTITY_FIREPLACE and other.m_variant ~= 0xb then
        Collision.NPC_FireplaceCollide(entity, other, collision)
    elseif npcType == EntityType.ENTITY_FROZEN_ENEMY then
        Collision.NPC_FrozenEnemyCollide(other, swingParams)
    elseif npcType == EntityType.ENTITY_MOTHER and other.m_variant == 100 then
        Collision.NPC_MotherBallCollide(entity, other)
    elseif npcType == EntityType.ENTITY_SHOPKEEPER then
        Collision.NPC_ShopkeeperCollide()
    else
        active = Collision.NPC_collide(entity, other, swingParams, collision)
    end

    return active
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Npc
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
---@return boolean
function Collision.NPC_HandleCollision(entity, other, swingParams, collision)
    if (other.m_flags & EntityFlag.FLAG_FRIENDLY) ~= 0 then
        return true
    end

    if IHitList.IsInHitList(IEntityKnife.get_hit_entities(entity), other) then
        return true
    end

    if not Collision.NPC_CanMultiHit(other) then
        IHitList.AddEntity(IEntityKnife.get_hit_entities(entity), other)
    end

    return Collision.NPC_CollideBehavior(entity, other, swingParams, collision)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Bomb
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Collision.Bomb_HandleCollision(entity, other, swingParams, collision)
    if swingParams.isIdleSword then
        return
    end

    if other.m_parent.ref ~= swingParams.player or not other.m_isFetus or other.m_positionOffset.Y >= 0.0 then
        return
    end

    if IHitList.IsInHitList(IEntityKnife.get_hit_entities(entity), other) then
        return
    end

    IHitList.AddEntity(IEntityKnife.get_hit_entities(entity), other)
    local knockbackDirection = (other.m_position - collision.knockbackOrigin):Normalized()
    IEntity.AddVelocity(other, knockbackDirection * swingParams.knockback, true)
end

---@param entity Component.Entity.Knife
---@return boolean
function Collision.Pickup_CanPickupShopItems(entity)
    return entity.m_variant == KnifeVariant.BAG_OF_CRAFTING
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Pickup
---@param player Component.Entity.Player
function Collision.Pickup_CollectBehavior(entity, other, player)
    local collected = BagOfCrafting.Collect(entity, other, player)
    if collected then return end

    IEntity.ForceCollide(player, other, true)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Pickup
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Collision.Pickup_HandleCollision(entity, other, swingParams, collision)
    if swingParams.isIdleSword then
        return
    end

    local canCollide = other.m_variant ~= PickupVariant.PICKUP_COLLECTIBLE
        and (not IEntityPickup.IsShopItem(other) or Collision.Pickup_CanPickupShopItems(entity))
        and not other.m_isDead
        and other.m_entityCollisionClass ~= EntityCollisionClass.ENTCOLL_NONE
        and (other.m_flags & EntityFlag.FLAG_NO_KNOCKBACK) == 0
        and (swingParams.owner == nil or swingParams.owner.m_type ~= EntityType.ENTITY_TEAR)

    if not canCollide then
        return
    end

    if IHitList.IsInHitList(IEntityKnife.get_hit_entities(entity), other) then
        return
    end

    IHitList.AddEntity(IEntityKnife.get_hit_entities(entity), other)
    local knockbackDirection = (other.m_position - entity.m_position):Normalized()
    IEntity.AddVelocity(other, knockbackDirection * swingParams.knockback, true)

    if swingParams.player ~= nil then
        if IEntityPickup.CanBePickedUp(other, Collision.Pickup_CanPickupShopItems(entity)) or IEntityPickup.IsChest(other) then
            Collision.Pickup_CollectBehavior(entity, other, swingParams.player)
        end
    end

    if IEntityPickup.IsChest(other) then
        other:TakeDamage(collision.damage, Knife.GetSwingDamageFlags_Pickup(entity), IEntityRef.New(entity.m_parent.ref), 30)
    end
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Tear
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Collision.Tear_HandleCollision(entity, other, swingParams, collision)
    if swingParams.isIdleSword then
        return
    end

    -- is my ludovico tear
    if swingParams.player == nil or other.m_parent.ref ~= swingParams.player or (other.m_tearFlags & TearFlags.TEAR_LUDOVICO) == BITSET_ZERO then
        return
    end

    if IHitList.IsInHitList(IEntityKnife.get_hit_entities(entity), other) then
        return
    end

    IHitList.AddEntity(IEntityKnife.get_hit_entities(entity), other)
    local knockbackDirection = (other.m_position - entity.m_position):Normalized()
    IEntity.AddVelocity_NoFriction(other, knockbackDirection * swingParams.knockback * 1.25, true)
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Familiar
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Collision.Familiar_HandleCollision(entity, other, swingParams, collision)
    if swingParams.isIdleSword then
        return
    end

    -- cube baby only
    if other.m_variant ~= FamiliarVariant.CUBE_BABY then
        return
    end

    if IHitList.IsInHitList(IEntityKnife.get_hit_entities(entity), other) then
        return
    end

    IHitList.AddEntity(IEntityKnife.get_hit_entities(entity), other)
    local knockbackDirection = (other.m_position - collision.knockbackOrigin):Normalized()
    other.m_velocity = other.m_velocity * 0.25
    IEntity.AddVelocity(other, knockbackDirection * swingParams.knockback, true)
end

---@param entity Component.Entity.Knife
---@return boolean
function Collision.Projectile_CanReflect(entity)
    return entity.m_variant ~= KnifeVariant.BAG_OF_CRAFTING
end

---@param entity Component.Entity.Knife
---@param other Component.Entity.Projectile
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
function Collision.Projectile_HandleCollision(entity, other, swingParams, collision)
    if swingParams.isIdleSword then
        return
    end

    if swingParams.player == nil or other.m_isDead or other.m_height <= -50.0 then
        return
    end

    local knockbackDirection = (other.m_position - collision.knockbackOrigin):Normalized()
    if Collision.Projectile_CanReflect(entity) then
        IEntityProjectile.Reflect(other, knockbackDirection * swingParams.knockback)
    else
        other.m_projectileFlags = 0
        other.m_isDead = true
    end
end

--#endregion

---@param gridEntity Component.GridEntity
---@param collision Knife.Component.SwingCollision
local function collide_with_grid(gridEntity, collision)
    local destroyed = gridEntity:Hurt(1)
    if destroyed then
        collision.deadEyeHit = true
    end
end

---@param entity Component.Entity.Knife
---@param gridEntity Component.GridEntity
---@param collision Knife.Component.SwingCollision
---@return boolean active
local function collide_with_grid_behavior(entity, gridEntity, collision)
    if entity.m_variant == KnifeVariant.NOTCHED_AXE then
        return NotchedAxe.CollideWithGrid(entity, gridEntity, collision)
    else
        collide_with_grid(gridEntity, collision)
        return true
    end
end

---@param entity Component.Entity.Knife
---@param other Component.Entity
---@param collision Knife.Component.SwingCollision
---@return boolean active
local function entity_collision_behavior(entity, other, swingParams, collision)
    local entType = other.m_type
    local active = true
    if IEntity.IsEnemy(other) then
        ---@cast other Component.Entity.Npc
        active = Collision.NPC_HandleCollision(entity, other, swingParams, collision)
    elseif entType == EntityType.ENTITY_BOMB then
        ---@cast other Component.Entity.Bomb
        Collision.Bomb_HandleCollision(entity, other, swingParams, collision)
    elseif entType == EntityType.ENTITY_PICKUP then
        ---@cast other Component.Entity.Pickup
        Collision.Pickup_HandleCollision(entity, other, swingParams, collision)
    elseif entType == EntityType.ENTITY_TEAR then
        ---@cast other Component.Entity.Tear
        Collision.Tear_HandleCollision(entity, other, swingParams, collision)
    elseif entType == EntityType.ENTITY_FAMILIAR then
        ---@cast other Component.Entity.Familiar
        Collision.Familiar_HandleCollision(entity, other, swingParams, collision)
    elseif entType == EntityType.ENTITY_PROJECTILE then
        ---@cast other Component.Entity.Projectile
        Collision.Projectile_HandleCollision(entity, other, swingParams, collision)
    end

    return active
end

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
---@param collision Knife.Component.SwingCollision
local function collide(entity, swingParams, collision)
    -- grid collision
    local room = g.Game.m_level.m_room
    local centerGridIdx = IRoom.GetGridIndex(room, collision.queryCenter)
    if centerGridIdx >= 0 then
        local gridWidth = room.m_gridWidth
        local centerTileY = centerGridIdx / gridWidth
        local centerTileX = centerGridIdx % gridWidth
        local queryCells = math.ceil(collision.queryRadius / 40.0)
        local startTileX = math.max(centerTileX - queryCells, 0)
        local startTileY = math.max(centerTileY - queryCells, 0)
        local endTileX = math.min(queryCells + centerTileX, gridWidth)
        local endTileY = math.min(queryCells + centerTileY, room.m_gridHeight)


        for gridX = startTileX, endTileX, 1 do
            for gridY = startTileY, endTileY, 1 do
                local gridEntity = IRoom.GetGridEntityByXY(room, gridX, gridY)

                if gridEntity == nil then
                    goto continue
                end

                local gridCapsule = ICapsule.NewFromDimensions(IGridEntity.GetPosition(gridEntity), 20.0, VECTOR_ONE, 0.0)
                local collides, _ = ICapsule.collide(gridCapsule, collision.hitCapsule)
                if not collides then
                    if collision.hitCapsule2.radius > 0.0 then
                        collides, _ = ICapsule.collide(gridCapsule, collision.hitCapsule2)
                    end
                end

                if collides then
                    local active = collide_with_grid_behavior(entity, gridEntity, collision)
                    if not active then return false end
                end
                ::continue::
            end
        end
    end

    -- entity collision
    local partition = EntityPartition.PICKUP | EntityPartition.ENEMY | EntityPartition.TEAR | EntityPartition.FAMILIAR
    if Knife.CanDeflect(entity, swingParams, collision) then
        partition = partition | EntityPartition.BULLET
    end

    local entityList = IEntityList.QueryRadius(g.Game.m_level.m_room.m_entityList, collision.queryCenter, collision.queryRadius, partition)
    for i = 1, #entityList, 1 do
        local other = entityList[i]
        if entity.m_size == 0.0 or entity.m_entityCollisionClass == EntityCollisionClass.ENTCOLL_NONE then
            goto continue
        end

        local collides, _ = ICapsule.collide(IEntity.GetCollisionCapsule(other, VECTOR_ZERO), collision.hitCapsule)
        if not collides and collision.hitCapsule2.halfSegmentLength > 0.0 then
            collides, _ = ICapsule.collide(IEntity.GetCollisionCapsule(other, VECTOR_ZERO), collision.hitCapsule2)
        end

        if not collides then
            goto continue
        end

        local active = entity_collision_behavior(entity, other, swingParams, collision)
        if not active then return false end
        ::continue::
    end

    DeadEye.PostSwingCollision(entity, swingParams, collision)
end

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
---@param debugShape Component.DebugRenderer.Shape
local function hitbox_update(entity, swingParams, debugShape)
    Wait.UpdateAnimationFrame(entity)

    local animFrame = ISprite.GetFrame(entity.m_sprite)
    local hitboxActive = swingParams.baseType == KnifeVariant.SPIRIT_SWORD
        or (2 <= animFrame <= 7)

    if not hitboxActive then
        return
    end

    local player = swingParams.player
    if entity.m_variant == KnifeVariant.NOTCHED_AXE then
        IGridEntity.BeginNotchedAxeSwing(player)
    end

    local damage = entity.m_collisionDamage * Knife.GetSwingDamageMulti(entity)
    local deadEyeHit = false

    local tearFlags = IBitset128.Copy(entity.m_tearFlags)
    local knockbackOrigin = IVector.Copy(player and player.m_position or entity.m_position)
    local direction = Vector.FromAngle(entity.m_effectiveRotation)

    local collisionCenter = direction * swingParams.tipDistance * swingParams.tipScale + entity.m_position

    local hitCapsule = ICapsule.NewFromDimensions(collisionCenter, swingParams.tipRadius * swingParams.tipScale, Vector(1.0, 1.0), 0.0)
    local hitCapsule2 = ICapsule.NewFromDimensions(Vector(0, 0), 0.0, Vector(0, 0), 0.0)

    ---@type Knife.Component.SwingCollision
    local collision = {
        center = collisionCenter,
        hitCapsule = hitCapsule,
        hitCapsule2 = hitCapsule2,
        damage = damage,
        tearFlags = tearFlags,
        knockbackOrigin = knockbackOrigin,
        deadEyeHit = deadEyeHit,
        queryRadius = UNINITIALIZED_FLOAT,
        queryCenter = UNINITIALIZED_VECTOR,
        animFrame = animFrame,
    }

    TechSword.ApplySwingCollisionModifiers(entity, collision)
    Sword.ApplySwingCollisionModifiers(entity, swingParams, collision)

    -- debug capsules
    if g.Game.m_debugFlags & DebugFlag.HITSPHERES ~= 0 then
        if hitCapsule.radius > 0.0 then
            IDebugRenderer.Shape.Capsule(debugShape, hitCapsule)
        end

        if hitCapsule2.radius > 0.0 then
            IDebugRenderer.Shape.Capsule(debugShape, hitCapsule2)
        end
    end

    local queryRadius
    local queryCenter
    if hitCapsule2.radius <= 0.0 then
        queryRadius = hitCapsule.radius + hitCapsule.halfSegmentLength
        queryCenter = IVector.Copy(hitCapsule.center)
    else
        local displacement = hitCapsule2.center - hitCapsule.center
        local distance = displacement:Length()
        queryCenter = IVector.Copy(hitCapsule.center)
        queryRadius = (distance + hitCapsule.radius + hitCapsule.halfSegmentLength + hitCapsule2.radius + hitCapsule2.halfSegmentLength) * 0.5

        if distance > 0.0 then
            local offset = queryRadius - (hitCapsule.radius + hitCapsule.halfSegmentLength)
            queryCenter = hitCapsule.center + offset * displacement / distance
        end
    end

    collision.queryCenter = queryCenter
    collision.queryRadius = queryRadius

    if g.Game.m_debugFlags & DebugFlag.HITSPHERES ~= 0 then
        IDebugRenderer.Shape.Circle(debugShape, queryCenter, queryRadius)
    end

    collide(entity, swingParams, collision)

    if entity.m_variant == KnifeVariant.NOTCHED_AXE then
        IGridEntity.EndNotchedAxeSwing()
    end
end

---@param entity Component.Entity.Knife
---@param swingParams Knife.Component.SwingParams
local function update_swing(entity, swingParams)
    local frameCount = entity.m_swing_frameCount
    local shouldUpdate = frameCount % 2 == 0
    if not shouldUpdate then
        return
    end

    local owner = entity.m_parent.ref
    if owner ~= nil and owner.m_type == EntityType.ENTITY_KNIFE then
        owner = owner.m_parent.ref
    end

    local useSwing1 = ((frameCount // 2) & 1) ~= 0
    if swingParams.baseType == KnifeVariant.BONE_CLUB and ISprite.GetAnimation(entity.m_sprite) == "Swing2" then
        useSwing1 = not useSwing1
    end

    if owner ~= nil then
        -- spawn hit box
        local offset = 4.0
        if owner.m_type == EntityType.ENTITY_PLAYER then
            ---@cast owner Component.Entity.Player
            offset = math.max((owner.m_range - 260.0) * 0.15, 0.0) + 4.0
        end

        if entity.m_variant == KnifeVariant.BERSERK_CLUB then
            offset = math.max(offset, 20.0)
        end

        local scale = entity.m_sprite.m_scale.X
        local hitBox = IGame.Spawn(g.Game, EntityType.ENTITY_KNIFE, entity.m_variant, owner.m_position, VECTOR_ZERO, entity.m_spawnerEntity.ref, KnifeSubType.CLUB_HITBOX, IsaacUtils.Random())
        ---@cast hitBox Component.Entity.Knife

        IEntity.SetParent(hitBox, owner)
        hitBox.m_targetPosition.Y = 0.0
        if frameCount == 0 then -- is first swing
            hitBox.m_targetPosition.X = offset
            hitBox.m_rotation = entity.m_rotationOffset + entity.m_rotation
        else
            hitBox.m_targetPosition.X = scale * 5.0 * frameCount + offset
            hitBox.m_rotation = (IsaacUtils.RandomFloat() * 30.0 - (30.0 / 2)) + entity.m_rotationOffset + entity.m_rotation
            IManager.PlaySound(SoundEffect.SOUND_SHELLGAME, 1.0, 1, false, IsaacUtils.RandomFloat() * 0.2 + 0.9)
        end

        hitBox.m_mass = entity.m_mass
        hitBox.m_positionOffset = IVector.Copy(entity.m_positionOffset)
        hitBox:SetColor(entity.m_sprite.m_color, -1, -1, false, true)
        ISprite.SetScale(hitBox.m_sprite, entity.m_sprite.m_scale)
        IBitset128.Assign(hitBox.m_tearFlags, entity.m_tearFlags)
        hitBox:SetCollisionDamage(entity.m_collisionDamage)
        IEntityPtr.SetReference(hitBox.m_swingSource, entity)
        IEntityPtr.SetReference(entity.m_swingEntity, hitBox)

        if swingParams.baseType == KnifeVariant.BONE_CLUB then
            local animation = useSwing1 and "Swing" or "Swing2"
            ISprite.Play_Name(hitBox.m_sprite, animation, true)
            IEntityKnife.Swing(hitBox)
        elseif swingParams.baseType == KnifeVariant.SPIRIT_SWORD then
            if entity.m_isFlying then
                IVector.Assign(hitBox.m_position, entity.m_position)
            end

            if not entity.m_spinAttack_isActive then
                IEntityKnife.Swing(hitBox)
            else
                IEntityKnife.SpinAttack(hitBox, 1, ISprite.GetFrame(entity.m_sprite))
            end

            hitBox.m_sprite.m_rotation = entity.m_sprite.m_rotation
        end

        hitBox:Update()

        Technology.OnSwingFired(entity, hitBox, swingParams)
        EvilEye.OnSwingFired(entity, hitBox, owner, swingParams)
    end

    entity.m_swing_remaining = entity.m_swing_remaining - 1
    frameCount = entity.m_swing_frameCount
end

---@param entity Component.Entity.Knife
local function UpdateBoneSwing(entity)
    if entity.m_interpolated then
        return
    end

    if entity.m_isDead then
        return
    end

    local player = IEntityKnife.GetPlayer(entity)
    local owner = entity.m_parent.ref
    if owner and owner.m_type ~= EntityType.ENTITY_KNIFE then
        owner = owner.m_parent.ref
    end
    if owner and owner.m_type ~= EntityType.ENTITY_PLAYER and owner.m_type ~= EntityType.ENTITY_FAMILIAR and owner.m_type ~= EntityType.ENTITY_TEAR then
        owner = nil
    end

    local baseType = IEntityKnife.GetBaseType(entity)
    local mass = entity.m_mass
    local isScythe = entity.m_variant == KnifeVariant.BONE_SCYTHE

    local tipDistance = isScythe and 40.0 or 28.0
    local tipRadius = isScythe and 45.0 or 30.0
    local knockbackMass = isScythe and 9.0 or 18.0

    local knockback = mass * knockbackMass / 3.0
    local tipScale = entity.m_sprite.m_scale.Y
    local recoil = mass * 4.0 / 3.0

    local debugHandle = IDebugRenderer.Get(g.Game.m_debugRenderer, entity.m_index, true)
    local isIdleSword = baseType == KnifeVariant.SPIRIT_SWORD and not entity.m_isSwinging

    local isTemporaryEffect = Knife.IsTemporaryEffect(entity)
    if entity.m_variant == KnifeVariant.BAG_OF_CRAFTING then
        knockback = 36.0
    end

    if player ~= nil and player.m_playerType == PlayerType.PLAYER_THEFORGOTTEN_B then
        recoil = 0.0
    end

    ---@type Knife.Component.SwingParams
    local params = {
        baseType = baseType,
        tipDistance = tipDistance,
        tipRadius = tipRadius,
        tipScale = tipScale,
        knockback = knockback,
        recoil = recoil,
        owner = owner,
        isIdleSword = isIdleSword,
        isTemporaryEffect = isTemporaryEffect,
    }

    if entity.m_subtype == KnifeSubType.CLUB_HITBOX or isIdleSword then
        hitbox_update(entity, params, debugHandle)
    end

    if entity.m_subtype ~= KnifeSubType.CLUB_HITBOX then
        if entity.m_swing_remaining > 0 then
            update_swing(entity, params)
            entity.m_swing_frameCount = entity.m_swing_frameCount + 1
        end

        DeadEye.OnSwingUpdate(entity)
    end

    -- try end swing
    local endSwing = not ISprite.IsPlaying(entity.m_sprite)
        or (baseType == KnifeVariant.SPIRIT_SWORD
        and entity.m_isAttacking
        and ISprite.WasEventTriggered(entity.m_sprite, "SwingEnd"))

    if endSwing then
        entity.m_isSwinging = false
    end
end

---@class Knife.Swing
local Module = {}

--#region Module

Module.UpdateBoneSwing = UpdateBoneSwing

--#endregion

return Module