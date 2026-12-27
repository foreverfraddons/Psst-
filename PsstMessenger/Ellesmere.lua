-- Psst! Ellesmere look: with EllesmereUI installed, the Messenger's windows take EllesmereUI's
-- accent colour, panel colour and font, with square corners, repainted live when you change
-- EllesmereUI's look (the same idea as Questicus' Ellesmere mode). Uses EllesmereUI's documented
-- Skinning API (EllesmereUI\SKINNING_API.md: RegisterSkin, GetAccentColor, GetPanelColor, GetFont,
-- OnLooksChanged). Only the Messenger's own windows change - inside Command Center the rest of
-- Command Center keeps its theme.
-- Off: Messenger settings ("EllesmereUI look"), /psstmsg ellesmere on its own, or EllesmereUI's own
-- per-addon skinning switch (then its skin callback never runs here).
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerEllesmere", 3) end
local UI = own.UI
local EM = {}
own.EM = EM
local NAME = own.ADDON or "PsstMessenger"   -- the folder (was CCMessenger before 2.1.0)

local function EUI()
  if rawget(_G, "EUI_CLIENT_BLOCKED") then return nil end
  local e = rawget(_G, "EllesmereUI")
  return type(e) == "table" and e or nil
end
function EM.Present() return EUI() ~= nil end
-- the setting: EllesmereUI is there and it isn't turned off here
function EM.On()
  local g = S.db and S.db.global
  return EUI() ~= nil and g ~= nil and g.msgEllesmere ~= false
end
-- the look: on, and EllesmereUI skins us (its skin callback ran)
function EM.Look()
  if not (EM.On() and EM.skin) then return false end
  -- EllesmereUI's per-addon switch, if it was turned off after login
  local fn = EM.isEnabled
  if not fn then return true end
  local ok, on = pcall(fn)
  return not ok or on ~= false
end
-- EllesmereUI is there but its skinning is off for us (the setting here then does nothing)
function EM.Blocked() return EM.Present() and not EM.Look() and EM.On() end
EM.BLOCKED_TEXT = "EllesmereUI's skinning is off for Psst! - turn it on in EllesmereUI's options (third-party addons)."

local function get(name)
  local sk = EM.skin
  if not sk then return end
  -- (EllesmereUI's per-addon facade: getters come through its metatable, so a plain index)
  local okf, fn = pcall(function() return sk[name] end)
  if not okf or type(fn) ~= "function" then return end
  local ok, a, b, c, d = pcall(fn)
  if ok then return a, b, c, d end
end
function EM.Accent()
  local r, g, b = get("GetAccentColor")
  if type(r) ~= "number" then
    local e = EUI()
    local fn = e and rawget(e, "GetAccentColor")
    if type(fn) == "function" then
      local ok, a1, a2, a3 = pcall(fn)
      if ok then r, g, b = a1, a2, a3 end
    end
  end
  if type(r) == "number" and type(g) == "number" and type(b) == "number" then return r, g, b end
  return 12 / 255, 210 / 255, 157 / 255             -- EllesmereUI's default teal
end
function EM.Font()
  local path = get("GetFont")
  if type(path) == "string" and path ~= "" then return path end
end

-- the Messenger's theme (the same keys as Command Center's themes) in EllesmereUI's colours:
-- its neutral dark panel fill, darker title bar and fields, grey edges, its accent for highlights,
-- white text. Built once per change of look.
local cache
function EM.Colors()
  if cache then return cache end
  local r, g, b = EM.Accent()
  local pr, pg, pb = get("GetPanelColor")
  if type(pr) ~= "number" or type(pg) ~= "number" or type(pb) ~= "number" then pr, pg, pb = 0.08, 0.08, 0.08 end
  local function k(x, f) return math.max(0, math.min(1, x * f)) end
  local function m(f) return { k(pr, f), k(pg, f), k(pb, f) } end
  cache = {
    key = "ellesmere", name = "EllesmereUI",
    bg = { pr, pg, pb }, panel = m(1.4), panel2 = m(2.0), field = m(0.6),
    edge = { 0.2, 0.2, 0.2 }, line = { 0.2, 0.2, 0.2 },
    gold = { r, g, b }, ribbon = { k(r, 0.45), k(g, 0.45), k(b, 0.45) },
    text = { 1, 1, 1 }, muted = { 0.6, 0.6, 0.6 }, live = { 0.251, 1, 0.349 },
    head1 = m(0.6), head2 = m(0.5),
  }
  return cache
end

-- repaint every Messenger window (colours, font, corners)
function EM.Apply()
  cache = nil
  if S.db and UI and UI.ApplyTheme then pcall(UI.ApplyTheme, UI) end
  if S.Fire then pcall(S.Fire, S, "MSGR_STYLE") end
end
function EM.Set(on)
  if not S.db then return end
  S.db.global.msgEllesmere = on and true or false
  EM.Apply()
end

local function onSkin(sk)
  EM.skin = sk
  local okf, fn = pcall(function() return sk.IsEnabled end)
  EM.isEnabled = (okf and type(fn) == "function") and fn or nil
  if type(sk) == "table" and type(sk.OnLooksChanged) == "function" then
    pcall(sk.OnLooksChanged, function() C_Timer.After(0, EM.Apply) end)
  end
  if S.db then EM.Apply() end
end

-- registering is free (nothing runs while EllesmereUI's skinning is off for us). EllesmereUI loads
-- first (OptionalDeps); if it somehow didn't, try again at login.
local registered = false
local function register()
  if registered then return end
  local e = EUI()
  if e and type(e.RegisterSkin) == "function" then
    registered = pcall(e.RegisterSkin, NAME, onSkin)
  end
end
register()
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
  register()
  C_Timer.After(1.5, function() if EM.Present() then EM.Apply() end end)
end)

---------------------------------------------------------------------------
-- (2.3.0) EllesmereUI's Unlock Mode moves Psst!'s parts too: the Messages tab, the chat bubbles,
-- where chat windows open and the message pop-up (as EverArrow does: only EllesmereUI's documented
-- API - MakeUnlockElement, :RegisterUnlockElements(list, folder), :RegisterUnlockModeListener).
-- The spots are the ones Psst!'s own layout mode keeps (Dock.lua, own.L). Called at login.
---------------------------------------------------------------------------
local unlockDone
function EM.RegisterUnlock()
  local e = EUI()
  local L = own.L
  if unlockDone or not (e and type(e.RegisterUnlockElements) == "function" and type(e.MakeUnlockElement) == "function" and L and L.PIECES) then return end
  unlockDone = true
  local list = {}
  for i, p in ipairs(L.PIECES) do
    local opts = {
      key = "PsstMessenger_" .. p.key,
      label = "Psst!: " .. p.label,
      group = "Psst!",
      order = i,
      noInitHook = true,               -- (Psst! places its frames itself)
      getFrame = function() local ok, f = pcall(p.frame); return ok and f or nil end,
      getSize = function() local _, _, w, h = L.Spot(p.frame()); return w or 120, h or 30 end,
      isHidden = function() return (p.on and not p.on()) or false end,
      loadPos = function()
        local x, y = L.GetPos(p)
        if not x then return nil end
        return { point = "CENTER", relPoint = "CENTER", x = x, y = y }
      end,
      savePos = function(_, point, relPoint, x, y)
        if not point then return end
        local f = p.frame()
        if not f then return end
        -- put it where Unlock Mode says, then keep its middle the way Psst! keeps every spot
        pcall(function() f:ClearAllPoints(); f:SetPoint(point, UIParent, relPoint or point, x or 0, y or 0) end)
        local cx, cy = L.Spot(f)
        if cx then L.SetPos(p, cx, cy); pcall(p.apply) end
      end,
      clearPos = function() L.ClearPos(p); pcall(p.apply) end,
      applyPos = function() pcall(p.apply) end,
    }
    local ok, made = pcall(e.MakeUnlockElement, opts)
    list[#list + 1] = (ok and type(made) == "table") and made or opts
  end
  pcall(e.RegisterUnlockElements, e, list, NAME)
  -- while Unlock Mode is open: the pop-up and the window spot show, so there is something to move
  if type(e.RegisterUnlockModeListener) == "function" then
    pcall(e.RegisterUnlockModeListener, e, NAME, function(active)
      if active and L.Active() then L.Leave() end
      L.Examples(active)
      if not active then for _, p in ipairs(L.PIECES) do pcall(p.apply) end end
    end)
  end
end
