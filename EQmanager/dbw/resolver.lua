-- resolver.lua : works out who a name in the log is: a player, a pet (and whose), a merc, or a monster. Copied from dpsparser;
-- its optional name lists are borrowed from the dpsparser folder when that is installed (it works without them too).
-- It asks the game first (live spawn data), then falls back to your pet / merc / NPC name lists.
-- The game is reached only through the small "api" table, so this file can be tested without the game.
local R = {}
R.__index = R

local function try(mod)
  local ok, v = pcall(require, mod)
  if ok then return v end
  return {}
end

function R.new(api, cfg, data)
  local self = setmetatable({}, R)
  self.api, self.cfg = api, cfg
  data = data or {}
  self.pets = data.pets or try('dpsparser.data.petnames')
  self.mercs = data.mercs or try('dpsparser.data.mercs')
  self.procs = data.procs
  self.npcLoader = data.npcs
  self.npcs = nil
  self.cache, self.ttl = {}, 90
  self.group, self.groupAt = {}, -100
  self.cacheCount = 0
  self.petNames, self.petCache = {}, {}      -- owner -> pet name, seen in the log or asked of the game
  return self
end

function R:procSet()
  if not self.procs then self.procs = try('dpsparser.data.procs') end
  return self.procs
end
function R:npcSet()
  if self.npcs == nil then
    if self.npcLoader then self.npcs = self.npcLoader() or false else self.npcs = try('dpsparser.data.npcs') end
  end
  return self.npcs or {}
end
function R:isProc(name) return self:procSet()[name:lower()] == true end

function R:meName() return self.api.me() or 'You' end

local function selfName(name) return name == 'You' or name == 'YOU' or name == 'YOUR' or name == 'you' or name == 'Your' end

function R:resolve(name)
  local me = self:meName()
  if selfName(name) then return { name = me, owner = me, kind = 'pc', me = true, class = self.api.myClass and self.api.myClass() or nil } end
  if name == me then return { name = me, owner = me, kind = 'pc', me = true, class = self.api.myClass and self.api.myClass() or nil } end
  -- "Tankard`s pet" / "Tankard's warder"
  local own = name:match("^(.+)[`']s pet$") or name:match("^(.+)[`']s warder$") or name:match("^(.+)[`']s ward$") or name:match("^(.+)[`']s companion$")
  if own then self.petNames[own] = self.petNames[own] or name; return { name = name, owner = own, kind = 'pet' } end
  -- any other "Bardly`s doppelganger", "Healy`s familiar": a player's name, then `s, then a thing = something that player owns
  local owner2 = name:match("^(%u[%a]+)[`']s .+$")
  if owner2 and not owner2:find(' ', 1, true) then
    local o = self:resolve(owner2)
    if o.kind == 'pc' then self.petNames[owner2] = self.petNames[owner2] or name; return { name = name, owner = owner2, kind = 'pet', possessive = true } end
  end
  -- ask the game
  local sp = self.api.spawn and self.api.spawn(name)
  if sp then
    local ty = (sp.type or ''):lower()
    if ty == 'pc' then return { name = name, owner = name, kind = 'pc', class = sp.class } end
    if ty == 'pet' or ty == 'mercenary' then
      if sp.master and sp.master ~= '' then
        local mt = self.api.spawn and self.api.spawn(sp.master)
        if mt and (mt.type or ''):lower() == 'npc' then return { name = name, owner = name, kind = 'npc' } end
        if ty == 'pet' then self.petNames[sp.master] = name end
        return { name = name, owner = sp.master, kind = (ty == 'pet') and 'pet' or 'merc' }
      end
      return { name = name, owner = name, kind = (ty == 'pet') and 'pet' or 'merc', orphan = true }
    end
    if ty == 'npc' then return { name = name, owner = name, kind = 'npc' } end
  end
  -- name lists
  local low = name:lower()
  if self.mercs[low] then return { name = name, owner = name, kind = 'merc', orphan = true } end
  if self.pets[name:lower()] then return { name = name, owner = name, kind = 'pet', orphan = true } end
  if name:find(' ', 1, true) or low:match('^an? ') or low:match('^the ') then return { name = name, owner = name, kind = 'npc' } end
  if self:npcSet()[low] then return { name = name, owner = name, kind = 'npc' } end
  return { name = name, owner = name, kind = 'pc' }
end

function R:classify(name)
  local c = self.cache[name]
  local now = self.api.clock()
  if c and now - c.at < self.ttl then return c.v end
  local v = self:resolve(name)
  if self.cacheCount > 4000 then self.cache, self.cacheCount = {}, 0 end   -- keep memory bounded
  if not c then self.cacheCount = self.cacheCount + 1 end
  self.cache[name] = { v = v, at = now }
  return v
end

-- the pet this player has right now (asked of the game, then remembered from the log)
function R:petFor(owner)
  local now = self.api.clock()
  local c = self.petCache[owner]
  if c and now - c.at < 15 then return c.v end
  local v
  if self.api.petOf then v = self.api.petOf(owner) end
  if v == nil or v == '' or v == 'NULL' then v = self.petNames[owner] end
  self.petCache[owner] = { v = v, at = now }
  return v
end

function R:refreshGroup()
  local now = self.api.clock()
  if now - self.groupAt < 4 then return end
  self.groupAt = now
  self.group = self.api.groupSet and self.api.groupSet() or {}
end

-- is this actor's damage wanted under the current "whose damage" setting?
function R:inScope(actor)
  local scope = self.cfg.scope
  if scope == 'all' or not self.api.groupSet then return true end
  if actor.me then return true end
  if actor.orphan then return self.cfg.orphanPets end
  self:refreshGroup()
  local o = actor.owner
  if self.group[o] then return true end
  if scope == 'raid' and self.api.raidSet then
    local r = self.api.raidSet()
    if r and r[o] then return true end
  end
  return false
end

return R

