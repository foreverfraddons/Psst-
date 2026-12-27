-- Psst! in the chat box: finds your chat box (EllesmereUI's chat panel, or the game's
-- own ChatFrame1), puts a Messages tab and a Messenger button above it, and keeps the pop-up
-- chats and the full view lined up with it as it moves or resizes.
-- EllesmereUI's chat has no add-on hooks: we only READ where its panel is (its own per-frame
-- table, EllesmereUI._chatCFD) and follow it with a frame of our own, placed by numbers.
-- Nothing of ours is anchored to the game's chat frames and nothing calls their dock or tab
-- functions (EllesmereUI's notes: that breaks whisper tabs in combat).
-- Also routes every "open the Messenger" (whisper from chat, /r, the bell, pop-ups, slash
-- commands, Command Center's tile) to the new windows.
local _, own = ...
local S = own.S
if not S then return end
if S.ModuleRev then S:ModuleRev("MessengerDock", 12) end
local UI, K, A, P = own.UI, own.K, own.A, own.P
local D = {}
own.D = D

local function G() return S.db and S.db.global or {} end
local function PU() return own.PU end
local function FV() return own.FV end

---------------------------------------------------------------------------
-- where the chat box is
---------------------------------------------------------------------------
local proxy = CreateFrame("Frame", "CCMsgr_ChatAnchor", UIParent)
proxy:SetSize(430, 190)
proxy:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 32, 40)
D.proxy = proxy
local function chatPanel()
  local cf = _G.ChatFrame1
  if not cf then return nil end
  local E = rawget(_G, "EllesmereUI")
  if E and not rawget(_G, "EUI_CLIENT_BLOCKED") and type(E._chatCFD) == "function" then
    local ok, d = pcall(E._chatCFD, cf)
    if ok and type(d) == "table" and d.bg and d.bg.GetRect then return d.bg, "ellesmere", d.sidebar end
  end
  return cf, "game"
end
D.ChatPanel = chatPanel
local last = {}
local function follow()
  local t, kind = chatPanel()
  if not t then return end
  D.panel, D.kind = t, kind
  local l, b, w, h = t:GetRect()
  if not l or not w or w <= 0 then return end
  local s = (t:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
  l, b, w, h = math.floor(l * s + 0.5), math.floor(b * s + 0.5), math.floor(w * s + 0.5), math.floor(h * s + 0.5)
  if kind == "game" then
    -- the game's chat box: take its edit box in too when it sits right under the frame
    local eb = _G.ChatFrame1EditBox
    local el, eb_b, ew, eh
    if eb and eb.GetRect then el, eb_b, ew, eh = eb:GetRect() end
    if el and eb_b and eb_b < b and b - (eb_b + (eh or 0)) < 12 then
      local es = (eb:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
      local nb = math.floor(eb_b * es + 0.5)
      h = h + (b - nb); b = nb
    end
  end
  if last.l == l and last.b == b and last.w == w and last.h == h and last.kind == kind then return end
  last.l, last.b, last.w, last.h, last.kind = l, b, w, h, kind
  proxy:ClearAllPoints()
  proxy:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, b)
  proxy:SetSize(w, h)
  D.kind = kind
  if PU() then PU().Layout() end
  D.PlaceTab()
  if D.RememberRects and own.ROOT and not own.ROOT:IsShown() then D.RememberRects() end   -- moved while faded out
end
D.Follow = follow

-- (2.1.1) the Messages tab and the chat heads column (with the magnifying-glass bubble) sit on the
-- LOW layer, under normal windows (MEDIUM and up): another addon's window opened over them covers
-- them. They sit beside the chat box, not on it, so they don't need its layer (matching it wasn't
-- enough: EllesmereUI's chat can sit on MEDIUM with other addons' windows). Pop-up chat windows and
-- the full view stay HIGH, Find / inbox DIALOG. Re-checked with follow().
local layerOf = {}
D.LAYER, D.LAYER_LEVEL = "LOW", 20
function D.SyncLayer()
  local changed
  for _, fr in ipairs({ D.bar, PU() and PU().headsBox }) do
    if fr and fr.SetFrameStrata and layerOf[fr] ~= true then
      layerOf[fr] = true
      fr:SetFrameStrata(D.LAYER)
      fr:SetFrameLevel(D.LAYER_LEVEL)
      changed = true
    end
  end
  -- (2.1.3) re-levelling the bar re-levels its children: put the unread badges back above the tab
  -- and the envelope (the envelope's badge was half under the Messages tab)
  if changed and D.tab and D.inboxBtn then
    local top = math.max(D.tab:GetFrameLevel() or 0, D.inboxBtn:GetFrameLevel() or 0)
    D.tab.badge:SetFrameLevel(top + 4)
    D.inboxBtn.badge:SetFrameLevel(top + 5)
  end
end
local acc = 0
proxy:SetScript("OnUpdate", function(_, e)
  acc = acc + e
  if acc < 0.25 then return end
  acc = 0
  follow()
  if D.bar then D.SyncLayer() end
end)
function D.Anchor() return proxy end

---------------------------------------------------------------------------
-- the Messages tab and the Messenger button, above the chat box's right end
---------------------------------------------------------------------------
local bar = CreateFrame("Frame", "CCMsgr_ChatBar", own.ROOT)
bar:SetSize(150, 22)
bar:SetFrameStrata("LOW")
D.bar = bar
local tab = CreateFrame("Button", "CCMsgr_MessagesTab", bar)
tab:SetHeight(22)
tab:RegisterForClicks("LeftButtonUp", "RightButtonUp")
tab.bg = K.RFill(tab, K.C().head, 5, "top")
tab.line = tab:CreateTexture(nil, "OVERLAY"); tab.line:SetHeight(2); tab.line:SetPoint("TOPLEFT"); tab.line:SetPoint("TOPRIGHT")
tab.fs = K.Text(tab, 12); tab.fs:SetPoint("LEFT", 10, 0); tab.fs:SetText("Messages")
tab.badge = CreateFrame("Frame", nil, tab); tab.badge:SetSize(16, 16); tab.badge:SetPoint("LEFT", tab.fs, "RIGHT", 6, 0)
tab.badge.bg = tab.badge:CreateTexture(nil, "ARTWORK"); tab.badge.bg:SetAllPoints(); K.Tex(tab.badge.bg, UI.MEDIA .. "UI\\disc")
tab.badge.fs = K.Text(tab.badge, 10); tab.badge.fs:SetPoint("CENTER", 0, 0)
tab.badge:Hide()
D.tab = tab
local inboxBtn = K.IconButton(bar, "i_messages", 22, function(self) if PU() then PU().ToggleInbox(nil, bar) end end, "Psst!: your chats (pop-up windows)")
inboxBtn:SetPoint("RIGHT", tab, "LEFT", -3, 0)
D.inboxBtn = inboxBtn
-- (2.1.5) inside the bar's height: poking above it, the chat window's top border covered half of it
inboxBtn.badge = CreateFrame("Frame", nil, inboxBtn); inboxBtn.badge:SetSize(14, 14); inboxBtn.badge:SetPoint("TOPRIGHT", 3, -3)
inboxBtn.badge:SetFrameLevel(inboxBtn:GetFrameLevel() + 3)
inboxBtn.badge.bg = inboxBtn.badge:CreateTexture(nil, "ARTWORK"); inboxBtn.badge.bg:SetAllPoints(); K.Tex(inboxBtn.badge.bg, UI.MEDIA .. "UI\\disc")
inboxBtn.badge.fs = K.Text(inboxBtn.badge, 9); inboxBtn.badge.fs:SetPoint("CENTER", 0, 0)
inboxBtn.badge:Hide()

local function paintTab()
  local C = K.C()
  local on = tab.active
  tab.bg:SetColorTexture(on and C.sel[1] or C.head[1], on and C.sel[2] or C.head[2], on and C.sel[3] or C.head[3], 0.92)
  tab.line:SetColorTexture(C.accent[1], C.accent[2], C.accent[3], on and 1 or 0)
  K.Color(tab.fs, (on or tab:IsMouseOver()) and C.text or C.muted)
  local n = (S.db and S.UnreadWhispers) and S:UnreadWhispers() or 0
  for _, b in ipairs({ tab.badge, inboxBtn.badge }) do
    b.bg:SetVertexColor(C.red[1], C.red[2], C.red[3], 1)
    b.fs:SetText(n > 99 and "99" or tostring(n))
    b:SetShown(n > 0)
  end
  local w = math.ceil(tab.fs:GetStringWidth() or 60) + 20 + (n > 0 and 22 or 0)
  tab:SetWidth(w)
  bar:SetWidth(w + 25)
end
D.PaintTab = paintTab
tab:SetScript("OnEnter", function(self)
  paintTab()
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:AddLine("Messages", 1, 0.82, 0)
  GameTooltip:AddLine("Click: your chats in the chat box. Right-click: the pop-up inbox.", 1, 1, 1, true)
  GameTooltip:Show()
end)
tab:SetScript("OnLeave", function() paintTab(); GameTooltip:Hide() end)
tab:SetScript("OnClick", function(_, btn)
  if btn == "RightButton" then if PU() then PU().ToggleInbox(nil, bar) end return end
  if FV() then FV().Toggle_() end
end)
function D.SetTab(on) tab.active = on and true or false; paintTab() end
function D.PlaceTab()
  -- (2.3.0) moved in the layout mode: its own spot; else above the chat box's right end
  local L = own.L
  local x, y
  if L and L.Get then x, y = L.Get("tab") end
  if x then L.PutAt(bar, x, y) else bar:ClearAllPoints(); bar:SetPoint("BOTTOMRIGHT", proxy, "TOPRIGHT", 0, 2) end
  tab:ClearAllPoints(); tab:SetPoint("RIGHT", bar, "RIGHT", 0, 0)
  if L and L.Fit then L.Fit() end
  if L and L.Follow and not x then L.Follow("tab") end   -- (parts of The Collective tied to the tab come along)
end
function D.Apply()
  local on = G().msgTab ~= false
  tab:SetShown(on)
  inboxBtn:ClearAllPoints()
  if on then inboxBtn:SetPoint("RIGHT", tab, "LEFT", -3, 0) else inboxBtn:SetPoint("RIGHT", bar, "RIGHT", 0, 0) end
  if not on and FV() and FV().IsOpen() then FV().Close() end
  paintTab()
end
K.Skin(tab, function() paintTab() end)

---------------------------------------------------------------------------
-- all settings
---------------------------------------------------------------------------
function D.ShowAllSettings()
  if S.ShowMessengerSettings then S:ShowMessengerSettings() end
end

---------------------------------------------------------------------------
-- routing: every way of opening the Messenger lands in the new windows
---------------------------------------------------------------------------
S.MsgClassicShow = S.ShowMessenger          -- the old big window (kept for the guided tour)
local function wantFull() return G().msgView == "full" and G().msgTab ~= false end
function S:ShowMessenger(who, about)
  D.Wake()
  if S.demoConvos and S.MsgClassicShow then return S.MsgClassicShow(S, who, about) end
  if who and S.MsgName then
    if S.MsgResolve and not (S.HasWhisperThread and S:HasWhisperThread(who)) then who = S.MsgResolve(who) end
    if S.MsgName(who) == (S.MsgName and S.MsgName(S.me)) then S:Print("You can't whisper yourself.") return end
  end
  -- with a name: open that chat. Without one (Command Center's tile, /psstmsg, the Messages tool): open or close
  if wantFull() then
    if not FV() then return end
    if who then FV().Open(who, { focus = true }) else FV().Toggle_() end
  elseif who then
    if PU() then PU().Open(who, { focus = true }) end
  else
    if PU() then PU().ToggleInbox(nil, bar) end
  end
end
function S:ComposeMail(to) S:ShowMessenger(to) end
function S:ShowMailbox() S:ShowMessenger() end
-- you whispered someone from game chat: show the chat without taking the keyboard away
function S.MsgOpenQuiet(who)
  if not who then return end
  if wantFull() then if FV() then FV().Open(who, {}) end
  elseif PU() then PU().Open(who, {}) end
end
-- Mail.lua asks these when a whisper comes in
function S.MsgIsViewing(who)
  return (PU() and PU().IsViewing(who)) or (FV() and FV().IsViewing(who)) or false
end
-- returns true when the new windows showed it (so the old pop-up box stays away)
function S.MsgOnWhisper(who)
  if S.MsgMuted and S.MsgMuted(who) then return true end
  paintTab()
  if wantFull() then return false end
  if not PU() then return false end
  local w = PU().wins[P.Main(who)]
  local keepHead = w and w.shown and w.mini          -- you minimised it: it stays a head with the count
  if keepHead then PU().Pulse(who); return G().msgHeads ~= false end
  if S.MsgAutoWin and S.MsgAutoWin(who) then
    -- straight into the message box, unless you're typing somewhere else or fighting
    -- (not while fighting, moving, in a dungeon / battleground, or typing somewhere else: your keys stay yours)
    local busy = (InCombatLockdown and InCombatLockdown()) or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus())
      or (GetUnitSpeed and (GetUnitSpeed("player") or 0) > 0) or (IsInInstance and select(2, IsInInstance()) ~= "none" and select(2, IsInInstance()) ~= nil)
    PU().Open(who, { focus = not busy })
    return true
  end
  PU().Open(who, { minimized = true })
  return G().msgHeads ~= false      -- no heads: the pop-up box still tells you
end

---------------------------------------------------------------------------
-- whispering from the game's chat box (/r, /w name, Tab through recent names, clicking a
-- name -> Whisper): as soon as the box switches to whispering someone, their chat opens
-- here with the cursor in it, and the game's box closes. Not in combat (leave the game's
-- box alone there). Setting: msgCatchWhispers.
---------------------------------------------------------------------------
local catching
local function grab(eb)
  if catching or G().msgCatchWhispers == false or S.demoConvos then return end
  if InCombatLockdown and InCombatLockdown() then return end
  catching = true
  C_Timer.After(0, function()
    catching = false
    if (InCombatLockdown and InCombatLockdown()) or not eb:IsShown() then return end
    local ok, ct = pcall(eb.GetAttribute, eb, "chatType")
    if not ok or (ct ~= "WHISPER" and ct ~= "BN_WHISPER") then return end
    local ok2, who = pcall(eb.GetAttribute, eb, "tellTarget")
    if not ok2 or type(who) ~= "string" or who == "" or (issecretvalue and issecretvalue(who)) then return end
    -- (2.2.0) replying to a Battle.net friend: the box holds their account name; Psst! keys them by BattleTag
    if ct == "BN_WHISPER" then
      local okid, id = pcall(function()
        if BNet_GetBNetIDAccount then return BNet_GetBNetIDAccount(who) end
        if GetAutoCompletePresenceID then return GetAutoCompletePresenceID(who) end
      end)
      local tag = okid and id and S.BNTagOf and S.BNTagOf(id)
      if not tag then return end
      who = tag
    end
    -- (nothing is written to the game's box: its chat type stays Blizzard's own. Our box simply
    -- takes the keyboard and the game's box closes the way it always does when it loses focus.)
    local text = eb:GetText() or ""
    if issecretvalue and issecretvalue(text) then text = "" end
    S:ShowMessenger(who)
    if text ~= "" and GetCurrentKeyBoardFocus then
      local box = GetCurrentKeyBoardFocus()
      if box and box ~= eb and box.Insert then box:Insert(text) end
    end
  end)
end
D.GrabWhisper = grab   -- (tests)
local hooked = {}
local function hookBoxes()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local eb = _G["ChatFrame" .. i .. "EditBox"]
    if eb and not hooked[eb] and eb.HookScript then
      hooked[eb] = true
      eb:HookScript("OnAttributeChanged", function(self, name)
        if type(name) == "string" and not (issecretvalue and issecretvalue(name)) then
          local n = name:lower()
          if n == "chattype" or n == "telltarget" then grab(self) end
        end
      end)
      -- typing in the game's box (party, guild...) while the Messages view covers it: step aside
      eb:HookScript("OnEditFocusGained", function()
        if FV() and FV().IsOpen() and G().msgCatchWhispers ~= false then FV().Close() end
      end)
    end
  end
end
D.HookBoxes = hookBoxes
-- whisper pop-out windows (and EllesmereUI boxes) are made later: hook those as they come
if hooksecurefunc and _G.FCF_OpenTemporaryWindow then hooksecurefunc("FCF_OpenTemporaryWindow", function() C_Timer.After(0, hookBoxes) end) end

---------------------------------------------------------------------------
-- fade and hide with EllesmereUI's chat (setting msgMatchChat): the Messenger reads what the
-- chat box is doing - its idle fade (how faint, how fast) and its show/hide rules (hidden in
-- combat, only in groups...) - and does the same. It stays fully there while you use it:
-- the mouse over a Messenger window, typing in one, or a whisper in the last few seconds
-- (EllesmereUI's own fade delay). Without EllesmereUI's chat nothing changes.
---------------------------------------------------------------------------
local ROOT = own.ROOT
local lastActive = GetTime and GetTime() or 0
function D.Wake() lastActive = GetTime() end
local function euiCfg()
  local db = rawget(_G, "_ECHAT_DB")
  return type(db) == "table" and type(db.profile) == "table" and type(db.profile.chat) == "table" and db.profile.chat or nil
end
D.EuiCfg = euiCfg
local function ours(fr)
  local n = 0
  while fr and n < 30 do if fr == ROOT then return true end; fr = fr.GetParent and fr:GetParent(); n = n + 1 end
  return false
end
local function overOurs()
  if bar:IsVisible() and bar:IsMouseOver() then return true end
  local PUm = PU()
  if PUm then
    if PUm.headsBox and PUm.headsBox:IsVisible() and PUm.headsBox:IsMouseOver() then return true end
    for _, w in pairs(PUm.wins) do
      if w.frame:IsVisible() and w.frame:IsMouseOver() then return true end
      if w.sideOpen and w.sideClip:IsVisible() and w.sideClip:IsMouseOver() then return true end
    end
    if PUm.inbox and PUm.inbox:IsVisible() and PUm.inbox:IsMouseOver() then return true end
  end
  for _, n in ipairs({ "CCMsgr_FullView", "CCMsgr_Find" }) do
    local fr = _G[n]
    if fr and fr:IsVisible() and fr:IsMouseOver() then return true end
  end
  return false
end
-- faded all the way out (hidden): remember where our things were, and a mouse over that spot
-- brings them back - like hovering EllesmereUI's faded chat
local rects = {}
local function rememberRects()
  wipe(rects)
  local function add(fr)
    if fr and fr:IsShown() then          -- (its own shown flag: works while ROOT is hidden too)
      local l, b, w, h = fr:GetRect()
      if l and w then
        local sc = (fr:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
        rects[#rects + 1] = { l * sc, b * sc, w * sc, h * sc }
      end
    end
  end
  if not D.tab:IsShown() and not D.inboxBtn:IsShown() then else add(bar) end
  local PUm = PU()
  if PUm then
    add(PUm.headsBox)
    for _, w in pairs(PUm.wins) do if w.shown and not w.mini then add(w.frame); if w.sideOpen then add(w.sideClip) end end end
  end
  if FV() and FV().IsOpen() then add(_G.CCMsgr_FullView) end
end
D.RememberRects = rememberRects
function D.OverHidden()
  if ROOT:IsShown() or #rects == 0 or not GetCursorPosition then return false end
  local x, y = GetCursorPosition()
  local s = UIParent:GetEffectiveScale() or 1
  x, y = x / s, y / s
  for _, r in ipairs(rects) do
    if x >= r[1] and x <= r[1] + r[3] and y >= r[2] and y <= r[2] + r[4] then return true end
  end
  return false
end
-- what the Messenger should be right now: alpha 0..1, and how fast to get there
function D.MatchTarget()
  if own.L and own.L.Active and own.L.Active() then return 1, 0.35 end   -- (2.3.0) not faded while you move things
  if D.kind ~= "ellesmere" or G().msgMatchChat == false or not D.panel then return 1 end
  local t = D.panel
  local cfg = euiCfg()
  local vis = true
  local E = rawget(_G, "EllesmereUI")
  if cfg and E and type(E.EvalVisibility) == "function" then
    local ok, v = pcall(E.EvalVisibility, cfg)
    if ok then vis = v end
  end
  if vis == false then return 0, 1.0 end                     -- the chat's rules hide it (combat, groups...)
  local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  if (focus and ours(focus)) or overOurs() or D.OverHidden() then lastActive = GetTime(); return 1, 0.35 end
  local delay = tonumber(cfg and cfg.idleFadeDelay) or 15
  if GetTime() - lastActive < delay then return 1, 0.35 end
  local a = t:IsShown() and (t:GetAlpha() or 1) or 0           -- the chat box's own fade, as it is now
  if issecretvalue and issecretvalue(a) then a = 1 end
  return a, 2.0
end
local cur, acc2 = 1, 0
local syncF = CreateFrame("Frame")
syncF:SetScript("OnUpdate", function(_, e)
  acc2 = acc2 + e
  if acc2 < 0.1 then return end
  local dt = acc2; acc2 = 0
  local target, dur = D.MatchTarget()
  if cur ~= target then
    local step = dt / ((target > cur) and 0.35 or (dur or 1))
    if target > cur then cur = math.min(target, cur + step) else cur = math.max(target, cur - step) end
    ROOT:SetAlpha(cur)
  end
  local show = cur > 0.01 or target > 0
  if show and cur > 0.05 and cur < 0.999 then rememberRects() end   -- (only while fading: cheap)
  if not show and ROOT:IsShown() and cur <= 0.01 then rememberRects() end
  if ROOT:IsShown() ~= show then ROOT:SetShown(show) end
end)
D.MatchAlpha = function() return cur end

---------------------------------------------------------------------------
-- keep things current
---------------------------------------------------------------------------
S:Listen("MSGR_DATA", function() paintTab(); D.Wake() end)
S:Listen("MSGR_STYLE", function() D.Apply() end)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:SetScript("OnEvent", function(_, e)
  if e == "PLAYER_ENTERING_WORLD" then C_Timer.After(1, hookBoxes) return end
  C_Timer.After(1, function() follow(); D.PlaceTab(); D.Apply(); hookBoxes() end)
  C_Timer.After(4, function() last = {}; follow() end)   -- EllesmereUI places its panel a moment later
end)
D.PlaceTab()

---------------------------------------------------------------------------
-- (2.3.0) Layout mode: every part of Psst! as a box you can drag (settings > Layout and look >
-- Move things around, /psstmsg layout, right-click the magnifying glass). Like EverArrow's layout
-- mode, in Psst!'s look. Parts: the Messages tab, the chat bubbles (with the magnifying glass),
-- where chat windows open, and the message pop-up. Drag = move (snaps to the middle and edges of the
-- screen and to the other boxes; Shift = no snapping), right-click = back beside the chat box, mouse
-- wheel on the bubbles = their size. The full view stays inside the chat box (it is the chat box).
-- Spots: g.msgLayout = { tab = {x, y}, windows = {x, y}, toast = {x, y} } - each part's middle,
-- counted from the middle of the screen in UIParent units (the way The Collective counts) - and the
-- bubbles in g.msgDockPos (their bottom-left, as dragging a bubble always kept them).
-- The Collective (TheCollectiveHub, foreverfraddons/TheCollective kit/Arrange.lua): our parts go in
-- its shared mover list, so its "move everything" shows them, snaps to them, keeps them in its saved
-- layouts and can tie its own parts to ours. EllesmereUI's Unlock Mode: Ellesmere.lua.
---------------------------------------------------------------------------
local L = {}
own.L = L
do
  local K = own.K
  local function store()
    local g = G()
    if type(g.msgLayout) ~= "table" then g.msgLayout = {} end
    return g.msgLayout
  end
  local function valid(p) return type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" end
  local function scaleOf(f)
    local s = (f:GetEffectiveScale() or 1) / (UIParent:GetEffectiveScale() or 1)
    return (s and s > 0) and s or 1
  end
  -- a frame's middle from the middle of the screen, and its size, in UIParent units
  local function spot(f)
    if not (f and f.GetCenter) then return end
    local x, y = f:GetCenter()
    if not x then return end
    local s = scaleOf(f)
    local cx, cy = UIParent:GetCenter()
    return x * s - (cx or 0), y * s - (cy or 0), (f:GetWidth() or 0) * s, (f:GetHeight() or 0) * s
  end
  L.Spot = spot
  local function putAt(f, x, y)
    local s = scaleOf(f)
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
  end
  L.PutAt = putAt
  function L.Get(key)
    local p = G().msgLayout
    p = type(p) == "table" and p[key]
    if valid(p) then return p[1], p[2] end
  end

  -- where the first chat window opens (an empty frame: Popups.lua puts it there; while it has no
  -- spot of its own it sits where a window would open beside the chat box / the bubbles)
  local winSpot = CreateFrame("Frame", "CCMsgr_WindowSpot", UIParent)
  winSpot:SetSize(324, 446)
  winSpot:Hide()
  L.winSpot = winSpot

  local function PU() return own.PU end
  local function relayout() if PU() then PU().Layout() end end
  local PIECES = {
    { key = "tab", label = "Messages tab", tip = "The Messages tab and the envelope (your chats list).",
      frame = function() return D.bar end, apply = function() D.PlaceTab() end },
    { key = "heads", label = "Chat bubbles", tip = "Minimised chats and the magnifying glass. Chat windows open beside them unless they have a spot of their own. Mouse wheel: bigger or smaller.",
      frame = function() return PU() and PU().headsBox end, apply = relayout, wheel = true },
    { key = "windows", label = "Chat windows", tip = "Where pop-up chat windows open. With more than one they line up away from the middle of the screen.",
      frame = function() return winSpot end, apply = relayout, on = function() return G().msgView ~= "full" end },
    { key = "toast", label = "Message pop-up", tip = "The box with a preview of a new message.",
      frame = function() return S.MsgToastFrame and S:MsgToastFrame(true) end, apply = function() if S.PlaceMsgToast then S:PlaceMsgToast() end end },
  }
  L.PIECES = PIECES
  local byKey = {}
  for _, p in ipairs(PIECES) do byKey[p.key] = p end
  L.byKey = byKey

  -- a part's spot: its middle (nil = beside the chat box, where it started)
  function L.GetPos(p)
    if p.key == "heads" then
      local dp = PU() and PU().DockPos()
      if not dp then return end
      local f = PU().headsBox
      local s = scaleOf(f)
      local cx, cy = UIParent:GetCenter()
      return dp[1] + (f:GetWidth() or 0) * s / 2 - (cx or 0), dp[2] + (f:GetHeight() or 0) * s / 2 - (cy or 0)
    end
    return L.Get(p.key)
  end
  function L.SetPos(p, x, y)
    x, y = math.floor(x + 0.5), math.floor(y + 0.5)
    if p.key == "heads" then
      if not PU() then return end
      local f = PU().headsBox
      local s = scaleOf(f)
      local cx, cy = UIParent:GetCenter()
      PU().SetDockAt(x + (cx or 0) - (f:GetWidth() or 0) * s / 2, y + (cy or 0) - (f:GetHeight() or 0) * s / 2, true)
      return
    end
    store()[p.key] = { x, y }
  end
  function L.ClearPos(p)
    if p.key == "heads" then G().msgDockPos = nil return end
    store()[p.key] = nil
  end
  function L.AnyMoved()
    for _, p in ipairs(PIECES) do if L.GetPos(p) then return true end end
    return type(G().msgWinAt) == "table" and next(G().msgWinAt) ~= nil   -- (2.3.1) windows moved by their title bar
  end

  -- The Collective's shared table (only when it is installed)
  local function hub()
    local h = rawget(_G, "TheCollectiveHub")
    return (type(h) == "table" and type(h.movers) == "table") and h or nil
  end
  function L.Collective() return hub() ~= nil end
  -- parts of other addons that are tied to one of ours come along when ours moves
  local function follow(p)
    local h = hub()
    if not h then return end
    local id = "psst:" .. p.key
    for _, q in pairs(h.movers) do
      local a = type(q) == "table" and q.addon
      if a and a ~= L.adapter and type(a.db) == "table" and type(a.db.ties) == "table" then
        local t = a.db.ties[q.key]
        if type(t) == "table" and t.to == id and a.Place then pcall(a.Place, a, q.key) end
      end
    end
  end
  local function moved(p) p.apply(); follow(p); L.Fit() end
  -- (things moved without a drag: the chat box moved the tab, bubbles came or went)
  function L.Follow(key) local p = byKey[key]; if p then follow(p) end end
  -- The Collective's "one step back": tell it a part moved, when it offers a way (hub.Moved)
  local function told(p) local h = hub(); if h and type(h.Moved) == "function" then pcall(h.Moved, "psst:" .. p.key) end end
  function L.Move(p, x, y) L.SetPos(p, x, y); moved(p) end
  function L.Reset(p) L.ClearPos(p); moved(p) end
  function L.ResetAll()
    G().msgWinAt = nil   -- (2.3.1) and every chat window back in line
    for _, p in ipairs(PIECES) do L.ClearPos(p) end
    for _, p in ipairs(PIECES) do moved(p) end
  end

  -- snapping: the middle and the edges of the screen, and the edges and middles of the other boxes
  -- (ours and The Collective's)
  local SNAP = 8
  local function snapTo(p, x, y)
    local _, _, w, h = spot(p.frame())
    w, h = w or 0, h or 0
    local sw, sh = (UIParent:GetWidth() or 1920) / 2, (UIParent:GetHeight() or 1080) / 2
    local bx, by, dx, dy, lx, ly = nil, nil, SNAP, SNAP, nil, nil
    local function tryX(v, line) local d = math.abs(v - x); if d < dx then dx, bx, lx = d, v, line end end
    local function tryY(v, line) local d = math.abs(v - y); if d < dy then dy, by, ly = d, v, line end end
    tryX(0, 0); tryY(0, 0)
    tryX(-sw + w / 2, -sw); tryX(sw - w / 2, sw); tryY(-sh + h / 2, -sh); tryY(sh - h / 2, sh)
    local function near(f)
      if not (f and f:IsShown()) then return end
      local qx, qy, qw, qh = spot(f)
      if not qx then return end
      local l, r, b, t = qx - qw / 2, qx + qw / 2, qy - qh / 2, qy + qh / 2
      if math.abs(qy - y) < 260 then tryX(qx, qx); tryX(l + w / 2, l); tryX(r - w / 2, r); tryX(l - w / 2, l); tryX(r + w / 2, r) end
      if math.abs(qx - x) < 400 then tryY(qy, qy); tryY(b + h / 2, b); tryY(t - h / 2, t); tryY(b - h / 2, b); tryY(t + h / 2, t) end
    end
    for _, q in ipairs(PIECES) do if q ~= p and (not q.on or q.on()) then near(q.frame()) end end
    local hh = hub()
    if hh then for id, q in pairs(hh.movers) do if type(q) == "table" and q.addon ~= L.adapter and q.frame then near(q.frame) end end end
    return bx or x, by or y, bx and lx, by and ly
  end

  -- ---------------------------------------------------------------- the boxes
  local boxes, active, guest = {}, false, false
  local guides
  local function showGuides(lx, ly)
    if not guides then
      guides = CreateFrame("Frame", nil, UIParent)
      guides:SetAllPoints(UIParent); guides:SetFrameStrata("TOOLTIP")
      guides.v = guides:CreateTexture(nil, "OVERLAY"); guides.v:SetWidth(1)
      guides.h = guides:CreateTexture(nil, "OVERLAY"); guides.h:SetHeight(1)
    end
    local c = K.C().gold
    guides.v:SetColorTexture(c[1], c[2], c[3], 0.85); guides.h:SetColorTexture(c[1], c[2], c[3], 0.85)
    guides.v:SetShown(lx ~= nil); guides.h:SetShown(ly ~= nil)
    if lx then guides.v:ClearAllPoints(); guides.v:SetPoint("TOP", guides, "TOP", lx, 0); guides.v:SetPoint("BOTTOM", guides, "BOTTOM", lx, 0) end
    if ly then guides.h:ClearAllPoints(); guides.h:SetPoint("LEFT", guides, "LEFT", 0, ly); guides.h:SetPoint("RIGHT", guides, "RIGHT", 0, ly) end
  end
  local picked
  local function paintBox(b)
    local C = K.C()
    local on = picked == b
    local e = on and C.gold or C.accent
    b.fill:SetColorTexture(e[1], e[2], e[3], b:IsMouseOver() and 0.24 or 0.14)
    b.edge:Color(e)
    b.tag.bg:SetColorTexture(C.head[1], C.head[2], C.head[3], 0.94)
    b.tag.edge:Color(e)
    K.Color(b.tag.fs, e); K.Color(b.tag.at, C.muted)
  end
  local function fit(b)
    local p = b.p
    local x, y, w, h = spot(p.frame())
    if not x or (p.on and not p.on()) then b:Hide() return end
    local m = L.movers and L.movers[p.key]
    if m then m.nowx, m.nowy = x, y end
    b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", x, y)
    b:SetSize(math.max(w, 30), math.max(h, 18))
    b.tag.at:SetText(L.GetPos(p) and "your spot" or "beside the chat box")
    b.tag:SetWidth(math.max(b.tag.fs:GetStringWidth() or 60, b.tag.at:GetStringWidth() or 60) + 18)
    -- the name above the box, or under it when there's no room above
    b.tag:ClearAllPoints()
    if y + h / 2 + 40 > (UIParent:GetHeight() or 1080) / 2 then b.tag:SetPoint("TOPLEFT", b, "BOTTOMLEFT", 0, -4)
    else b.tag:SetPoint("BOTTOMLEFT", b, "TOPLEFT", 0, 4) end
    b:Show()
  end
  function L.Fit() if not active then return end for _, b in pairs(boxes) do fit(b) end end
  local function pick(b)
    picked = b
    for _, o in pairs(boxes) do paintBox(o) end
  end
  local function box(p)
    local b = CreateFrame("Button", "CCMsgr_Mover_" .. p.key, UIParent)
    b.p = p
    b:SetFrameStrata("FULLSCREEN")
    b:SetClampedToScreen(true)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:EnableMouseWheel(true)
    b.fill = K.RFill(b, K.C().accent, 6)
    b.edge = K.REdge(b, K.C().accent, 6)
    -- The Collective re-colours the box it picks through edge:Key("good" / "accent")
    function b.edge:Key(k) self:Color(k == "good" and K.C().gold or K.C().accent) end
    b.tag = CreateFrame("Frame", nil, b)
    b.tag:SetHeight(34)
    b.tag.bg = K.RFill(b.tag, K.C().head, 5)
    b.tag.edge = K.REdge(b.tag, K.C().accent, 5)
    b.tag.fs = K.Text(b.tag, 12, K.C().accent); b.tag.fs:SetPoint("TOPLEFT", 9, -4); b.tag.fs:SetText("Psst!: " .. p.label)
    b.tag.at = K.Text(b.tag, 10, K.C().muted); b.tag.at:SetPoint("TOPLEFT", b.tag.fs, "BOTTOMLEFT", 0, -2)
    b.Fit = fit
    b:SetScript("OnMouseDown", function(self, btn)
      if btn ~= "LeftButton" then return end
      local h = hub()
      if h and h.tying then return end
      local cx, cy = GetCursorPosition()
      local us = UIParent:GetEffectiveScale()
      local x, y = spot(p.frame())
      if not x then return end
      self.grab, self.moved = { cx / us - x, cy / us - y }, nil
      self:SetScript("OnUpdate", function(me)
        local mx, my = GetCursorPosition()
        local nx, ny = mx / us - me.grab[1], my / us - me.grab[2]
        if not me.moved and math.abs(nx - x) < 3 and math.abs(ny - y) < 3 then return end
        me.moved = true
        local lx, ly
        if not IsShiftKeyDown() then nx, ny, lx, ly = snapTo(p, nx, ny) end
        showGuides(lx, ly)
        L.Move(p, nx, ny)
      end)
    end)
    local function drop(self)
      if self.grab and self.moved then told(p) end
      self:SetScript("OnUpdate", nil); self.grab = nil; showGuides()
    end
    b:SetScript("OnMouseUp", drop)
    b:SetScript("OnHide", drop)
    b:SetScript("OnClick", function(self, btn)
      local h = hub()
      local t = h and h.tying
      if t then
        -- The Collective: "Tie to..." on one of its parts, then a click on ours = it follows ours
        h.tying = nil
        if type(t) == "table" and t.addon and t.addon.Tie then pcall(t.addon.Tie, t.addon, t.key, "psst:" .. p.key) end
        if t.addon and t.addon.FitBoxes then pcall(t.addon.FitBoxes, t.addon) end
        return
      end
      if self.moved then self.moved = nil; return end
      if btn == "RightButton" then L.Reset(p); told(p) return end
      pick(self)
      -- in The Collective's move mode its side panel (x / y, To the middle, Put back) follows our box too
      local m = guest and h and L.movers and L.movers[p.key]
      if m then
        h.picked = m
        for _, q in pairs(h.movers) do if type(q) == "table" and q.box and q.box.edge and q.box.edge.Key and q.addon ~= L.adapter then pcall(q.box.edge.Key, q.box.edge, "accent") end end
        if type(h.onPick) == "function" then pcall(h.onPick, m) end
      end
    end)
    b:SetScript("OnMouseWheel", function(self, d)
      if not p.wheel then return end
      G().msgHeadSize = math.max(28, math.min(72, ((PU() and PU().HeadSize()) or 46) + (d > 0 and 4 or -4)))
      relayout()
    end)
    b:SetScript("OnEnter", function(self)
      paintBox(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine("Psst!: " .. p.label, 1, 0.82, 0)
      GameTooltip:AddLine(p.tip, 1, 1, 1, true)
      GameTooltip:AddLine("Drag: move it (Shift: no snapping). Right-click: back beside the chat box.", 0.65, 0.65, 0.65, true)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function(self) paintBox(self); GameTooltip:Hide() end)
    K.Skin(b, function(self) paintBox(self) end)
    boxes[p.key] = b
    if L.movers and L.movers[p.key] then L.movers[p.key].box = b end
    return b
  end

  -- ---------------------------------------------------------------- the grid and the panel
  local grid, panel
  local function drawGrid(on)
    if not grid then
      grid = CreateFrame("Frame", nil, UIParent)
      grid:SetAllPoints(UIParent); grid:SetFrameStrata("BACKGROUND")
      grid.lines = {}
      local w, h = UIParent:GetWidth() or 1920, UIParent:GetHeight() or 1080
      local function line(vertical, off, strong)
        local t = grid:CreateTexture(nil, "BACKGROUND")
        t.strong = strong
        if vertical then t:SetSize(1, h); t:SetPoint("TOP", grid, "TOP", off, 0) else t:SetSize(w, 1); t:SetPoint("LEFT", grid, "LEFT", 0, off) end
        grid.lines[#grid.lines + 1] = t
      end
      for off = 0, w / 2, 32 do line(true, off, off == 0); if off > 0 then line(true, -off) end end
      for off = 0, h / 2, 32 do line(false, off, off == 0); if off > 0 then line(false, -off) end end
    end
    local c = K.C().accent
    for _, t in ipairs(grid.lines) do
      if t.strong then t:SetColorTexture(c[1], c[2], c[3], 0.5) else t:SetColorTexture(1, 1, 1, 0.07) end
    end
    grid:SetShown(on and true or false)
  end
  local function buildPanel()
    local C = K.C()
    panel = K.Panel(UIParent, "CCMsgr_LayoutPanel", true)
    panel:SetSize(560, 74)
    panel:SetPoint("TOP", 0, -80)
    panel:SetFrameStrata("TOOLTIP")
    panel:EnableMouse(true); panel:SetMovable(true); panel:SetClampedToScreen(true)
    panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart", panel.StartMoving)
    panel:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); if self.SetUserPlaced then pcall(self.SetUserPlaced, self, false) end end)
    panel.icon = panel:CreateTexture(nil, "ARTWORK"); panel.icon:SetSize(30, 30); panel.icon:SetPoint("LEFT", 14, 0)
    K.Tex(panel.icon, "Interface\\AddOns\\" .. (own.ADDON or "PsstMessenger") .. "\\icon")
    panel.title = K.Text(panel, 14, C.accent); panel.title:SetPoint("TOPLEFT", panel.icon, "TOPRIGHT", 10, 2); panel.title:SetText("Move Psst!")
    panel.hint = K.Text(panel, 11, C.muted); panel.hint:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -4)
    panel.hint:SetText("Drag a box. Shift: no snapping. Right-click: back beside the chat box.")
    panel.done = K.Button(panel, "Done", 70, 26, function() L.Leave() end, "primary")
    panel.done:SetPoint("BOTTOMRIGHT", -12, 10)
    panel.reset = K.Button(panel, "Put everything back", 150, 26, function()
      UI:Confirm("Put every part of Psst! back beside your chat box?", function() L.ResetAll() end)
    end)
    panel.reset:SetPoint("RIGHT", panel.done, "LEFT", -6, 0)
    panel.grid = K.Button(panel, "Grid", 60, 26, function(self)
      G().msgLayoutGrid = not G().msgLayoutGrid
      self.style = G().msgLayoutGrid and "primary" or "normal"; self:Paint()
      drawGrid(G().msgLayoutGrid)
    end)
    panel.grid:SetPoint("RIGHT", panel.reset, "LEFT", -6, 0)
    -- The Collective installed: one click moves everything of it, Psst! included
    panel.all = K.Button(panel, "Move everything (The Collective)", 210, 22, function()
      local h = hub()
      if h and type(h.startArrange) == "function" then pcall(h.startArrange) end
    end)
    panel.all:SetPoint("TOPRIGHT", -12, -8)
    K.Skin(panel, function(self, c) K.Color(self.title, c.accent); K.Color(self.hint, c.muted) end)
    if UISpecialFrames then table.insert(UISpecialFrames, "CCMsgr_LayoutPanel") end
    panel:Hide()
    panel:SetScript("OnHide", function() if active and not guest and not L.leaving then L.Leave() end end)
  end

  -- examples while moving: the message pop-up stays up, the window spot shows its box
  local examples
  function L.Examples(on)
    on = on and true or false
    if examples == on then return end
    examples = on
    winSpot:SetShown(on)
    local t = S.MsgToastFrame and S:MsgToastFrame(on)
    if on then
      if S.MsgToast and S.me then S:MsgToast(S.me, "This is where a new message pops up.", nil, true) end
      t = S:MsgToastFrame()
      if t then t.hold = true; t:SetAlpha(1) end
    elseif t then
      t.hold = nil
      if t.preview then t:Hide() end
    end
  end

  -- ---------------------------------------------------------------- in and out
  function L.Active() return active end
  -- asGuest: The Collective's "move everything" is on - its own bar and grid, our boxes
  function L.Enter(asGuest)
    if InCombatLockdown and InCombatLockdown() then
      if not asGuest then S:Print("Not in combat - try the layout mode again after the fight.") end
      return
    end
    if active then
      if asGuest and not guest then guest = true; if panel then panel:Hide() end; drawGrid(false) end
      return
    end
    active, guest, L.leaving = true, asGuest and true or false, nil
    local sw = S.MessengerSettingsWindow and S:MessengerSettingsWindow()
    L.reopen = (not asGuest) and sw and sw:IsShown() and true or nil
    if sw then sw:Hide() end
    if own.F and own.F.Toggle then own.F.Toggle(false) end
    if PU() and PU().ToggleInbox then PU().ToggleInbox(false) end
    L.Examples(true)
    relayout(); D.PlaceTab()
    for _, p in ipairs(PIECES) do local b = boxes[p.key] or box(p); b.moved = nil end
    picked = nil
    L.Fit()
    if not guest then
      if not panel then buildPanel() end
      panel.all:SetShown(hub() ~= nil and type(hub().startArrange) == "function")
      panel.grid.style = G().msgLayoutGrid and "primary" or "normal"; panel.grid:Paint()
      panel:Show()
      drawGrid(G().msgLayoutGrid)
    end
    if D.Wake then D.Wake() end
  end
  function L.Leave()
    if not active then return end
    L.leaving = true
    active = false
    for _, b in pairs(boxes) do b:Hide() end
    showGuides()
    drawGrid(false)
    if panel then panel:Hide() end
    L.Examples(false)
    for _, p in ipairs(PIECES) do pcall(p.apply) end
    if L.reopen and not guest and S.ShowMessengerSettings then S:ShowMessengerSettings("layout") end
    guest, L.reopen, L.leaving = false, nil, nil
  end
  -- (the boxes follow the things under them: the chat box can move, bubbles come and go)
  local tick = CreateFrame("Frame")
  local acc = 0
  tick:SetScript("OnUpdate", function(_, e)
    acc = acc + e
    if acc < 0.3 then return end
    acc = 0
    local h = hub()
    if h then
      L.Register()
      -- The Collective's "move everything" on / off: ours come along
      local on = type(h.endArrange) == "function"
      if on and not guest then L.Enter(true) elseif not on and active and guest then L.Leave() end
    end
    if active then L.Fit() end
  end)
  local ev2 = CreateFrame("Frame")
  ev2:RegisterEvent("PLAYER_REGEN_DISABLED")
  ev2:SetScript("OnEvent", function() if active and not guest then L.Leave(); S:Print("A fight started: moving stopped, everything stays where you put it.") end end)

  -- ---------------------------------------------------------------- The Collective
  -- our parts in its shared mover list, shaped like its own (kit/Arrange.lua): it reads
  -- addon.db.pos[key] / addon.db.ties[key] and calls addon:Place / :Tie / :FitBoxes, box:Fit and
  -- box.edge:Key. db.pos reads and writes our real spots, so its undo and its saved layouts carry
  -- Psst!'s spots too. Our parts are never tied to others (its parts can be tied to ours).
  function L.Register()
    local h = hub()
    if not h or L.adapter then return end
    local ties = store().ties
    if type(ties) ~= "table" then ties = {}; store().ties = ties end
    local pos = setmetatable({}, {
      __index = function(_, k) local p = byKey[k]; if p then local x, y = L.GetPos(p); if x then return { x, y } end end end,
      __newindex = function(_, k, v) local p = byKey[k]; if not p then return end; if valid(v) then L.SetPos(p, v[1], v[2]) else L.ClearPos(p) end; moved(p) end,
    })
    local a = { cfg = { slug = "psst", name = "Psst!" }, db = { pos = pos, ties = ties } }
    function a:Place(key) local p = byKey[key]; if p then pcall(p.apply) end end
    function a:PlaceAll() for _, p in ipairs(PIECES) do pcall(p.apply) end end
    function a:FitBoxes() L.Fit() end
    function a:MoveTo(key, x, y) local p = byKey[key]; if p then L.Move(p, x, y) end end
    function a:ResetPlace(key) local p = byKey[key]; if p then L.Reset(p) end end
    function a:Tie(key, id)
      -- (Psst!'s parts don't follow others; tie the other part to Psst!'s instead)
      if id then S:Print("Psst!'s parts stay where you put them - pick the other part, then Tie to..., then click Psst!'s box.") end
      return true
    end
    function a:PiecePanel() end
    function a:Live() return true end
    L.adapter = a
    L.movers = {}
    for _, p in ipairs(PIECES) do
      local f = p.frame()
      if f then
        local m = { key = p.key, id = "psst:" .. p.key, frame = f, label = "Psst!: " .. p.label, o = {}, addon = a, box = boxes[p.key] }
        L.movers[p.key] = m
        h.movers[m.id] = m
      end
    end
  end

  -- at login: put everything on its spot; EllesmereUI's Unlock Mode (Ellesmere.lua)
  local ev3 = CreateFrame("Frame")
  ev3:RegisterEvent("PLAYER_LOGIN")
  ev3:RegisterEvent("ADDON_LOADED")
  ev3:SetScript("OnEvent", function(_, e, name)
    if e == "PLAYER_LOGIN" then
      C_Timer.After(1.5, function() if S.PlaceMsgToast then S:PlaceMsgToast() end; if hub() then L.Register() end end)
      C_Timer.After(2, function() if own.EM and own.EM.RegisterUnlock then pcall(own.EM.RegisterUnlock) end end)
    elseif name == "EllesmereUI" then
      C_Timer.After(1, function() if own.EM and own.EM.RegisterUnlock then pcall(own.EM.RegisterUnlock) end end)
    end
  end)
end
