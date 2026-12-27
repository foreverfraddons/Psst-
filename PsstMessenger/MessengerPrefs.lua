-- Messenger: colors, notification style (count only / count + pop-up),
-- notification sounds, per-person overrides, and the pop-up toast.
-- Saved per account in CommandCenterDB.global.msgr (inside Command Center) or PsstMessengerDB.global.msgr (on its own; CCMessengerDB before 2.1.0).
local _, own = ...
local S = own.S          -- Command Center's S when it is installed, the Messenger's own otherwise
if not S then return end  -- an older Command Center with the Messenger built in is running it (see Host.lua)
if S.ModuleRev then S:ModuleRev("MessengerPrefs", 14) end
local UI = own.UI          -- the Messenger's own UI kit (UI.lua), also inside Command Center

S.MSG_PRESETS = {
  { name = "Messenger Blue", mine = { 0.00, 0.44, 0.95 }, mineText = { 1, 1, 1 }, theirs = { 0.20, 0.20, 0.23 }, theirsText = { 1, 1, 1 }, bg = { 0.06, 0.06, 0.07 } },
  { name = "Horde Red",      mine = { 0.62, 0.08, 0.06 }, mineText = { 1, 0.93, 0.82 }, theirs = { 0.22, 0.17, 0.14 }, theirsText = { 1, 0.9, 0.75 }, bg = { 0.08, 0.05, 0.04 } },
  { name = "Fel Green",   mine = { 0.20, 0.55, 0.12 }, mineText = { 1, 1, 1 }, theirs = { 0.18, 0.22, 0.16 }, theirsText = { 0.85, 1, 0.8 }, bg = { 0.04, 0.07, 0.04 } },
  { name = "Royal Purple",   mine = { 0.45, 0.22, 0.78 }, mineText = { 1, 1, 1 }, theirs = { 0.21, 0.19, 0.27 }, theirsText = { 0.95, 0.92, 1 }, bg = { 0.06, 0.05, 0.09 } },
  { name = "Goblin Gold",    mine = { 0.78, 0.60, 0.10 }, mineText = { 0.10, 0.07, 0.02 }, theirs = { 0.25, 0.22, 0.16 }, theirsText = { 1, 0.92, 0.7 }, bg = { 0.07, 0.06, 0.03 } },
  { name = "Light",          mine = { 0.00, 0.52, 1.00 }, mineText = { 1, 1, 1 }, theirs = { 0.86, 0.87, 0.90 }, theirsText = { 0.08, 0.08, 0.10 }, bg = { 0.96, 0.96, 0.97 } },
}

-- sound choices: SOUNDKIT names, picked up if the client has them
S.MSG_SOUNDS = {
  { key = "whisper", text = "Whisper chime",  kit = "TELL_MESSAGE" },
  { key = "ping",    text = "Map ping",       kit = "MAP_PING" },
  { key = "quest",   text = "Quest complete", kit = "IG_QUEST_LIST_COMPLETE" },
  { key = "coin",    text = "Coins",          kit = "LOOT_WINDOW_COIN_SOUND" },
  { key = "ready",   text = "Ready check",    kit = "READY_CHECK" },
  { key = "warning", text = "Raid warning",   kit = "RAID_WARNING" },
}

local function copy3(c) return { c[1], c[2], c[3] } end
function S:MsgCfg()
  local g = S.db.global
  if not g.msgr then
    local p = S.MSG_PRESETS[1]
    g.msgr = { preset = p.name, mine = copy3(p.mine), mineText = copy3(p.mineText), theirs = copy3(p.theirs), theirsText = copy3(p.theirsText),
      bg = copy3(p.bg), notify = "popup", popupTime = 6, sound = true, soundKey = "whisper", people = {} }
  end
  g.msgr.people = g.msgr.people or {}
  return g.msgr
end

function S:ApplyMsgPreset(name)
  local c = S:MsgCfg()
  for _, p in ipairs(S.MSG_PRESETS) do
    if p.name == name then
      c.preset = p.name
      c.mine, c.mineText, c.theirs, c.theirsText, c.bg = copy3(p.mine), copy3(p.mineText), copy3(p.theirs), copy3(p.theirsText), copy3(p.bg)
    end
  end
  S:Fire("MSGR_STYLE")
end

-- per person: notify = "default"|"popup"|"badge"|"off", sound = "default"|"none"|<sound key>
function S:MsgPerson(who) return S:MsgCfg().people[who] end
function S:SetMsgPerson(who, field, value)
  local ppl = S:MsgCfg().people
  local p = ppl[who] or {}
  if value == "default" then p[field] = nil else p[field] = value end   -- (false is a real setting: "don't pop up")
  ppl[who] = next(p) and p or nil
  S:Fire("MSGR_STYLE")
end
function S:MsgNotifyMode(who)
  local p = S:MsgPerson(who)
  if p and p.notify then return p.notify end
  return S:MsgCfg().notify
end
function S:MsgSoundKey(who)
  local p = S:MsgPerson(who)
  if p and p.sound then return p.sound end
  local c = S:MsgCfg()
  return c.sound and c.soundKey or "none"
end

local lastSound = 0
function S:PlayMsgSound(key, force)
  if not key or key == "none" then return end
  if not force and GetTime() - lastSound < 2 then return end     -- don't machine-gun at login
  lastSound = GetTime()
  for _, s in ipairs(S.MSG_SOUNDS) do
    if s.key == key and PlaySound and SOUNDKIT and SOUNDKIT[s.kit] then PlaySound(SOUNDKIT[s.kit], "Master") return end
  end
end

local MODE_TEXT = { popup = "Count + pop-up box", badge = "Count only (minimap & bell)", off = "Off (no alerts)" }
S.MSG_MODE_TEXT = MODE_TEXT
local function soundText(key)
  if key == "none" then return "No sound" end
  for _, s in ipairs(S.MSG_SOUNDS) do if s.key == key then return s.text end end
  return key
end

function S:MsgPersonSummary(who)
  local p = S:MsgPerson(who)
  if not p then return nil end
  local parts = {}
  if p.notify then parts[#parts + 1] = MODE_TEXT[p.notify] end
  if p.sound then parts[#parts + 1] = soundText(p.sound) end
  return table.concat(parts, ", ")
end

-- the per-person menu (from the chat header bell or right-clicking a chat)
function S:MsgPersonMenu(who, anchor)
  local p = S:MsgPerson(who) or {}
  local items = { { text = "Alerts for " .. (S.DisplayName and S.DisplayName(who) or S.Short(who)), title = true },
    { text = "Use my default (" .. MODE_TEXT[S:MsgCfg().notify] .. ")", checked = p.notify == nil, func = function() S:SetMsgPerson(who, "notify", "default") end } }
  for _, k in ipairs({ "popup", "badge", "off" }) do
    items[#items + 1] = { text = MODE_TEXT[k], checked = p.notify == k, func = function() S:SetMsgPerson(who, "notify", k) end }
  end
  items[#items + 1] = { text = "Sound", title = true }
  items[#items + 1] = { text = "Use my default (" .. soundText(S:MsgCfg().sound and S:MsgCfg().soundKey or "none") .. ")", checked = p.sound == nil,
    func = function() S:SetMsgPerson(who, "sound", "default") end }
  items[#items + 1] = { text = "No sound", checked = p.sound == "none", func = function() S:SetMsgPerson(who, "sound", "none") end }
  for _, s in ipairs(S.MSG_SOUNDS) do
    items[#items + 1] = { text = s.text, checked = p.sound == s.key, func = function() S:SetMsgPerson(who, "sound", s.key); S:PlayMsgSound(s.key, true) end }
  end
  UI:Menu(anchor, items)
end

---------------------------------------------------------------------------
-- Color picker (works with both the old and new game color picker)
---------------------------------------------------------------------------
local function pickColor(c, onChange)
  if not ColorPickerFrame then return end
  local r, g, b = c[1], c[2], c[3]
  local function apply(prev)
    local nr, ng, nb
    if type(prev) == "table" and prev.r then nr, ng, nb = prev.r, prev.g, prev.b
    else nr, ng, nb = ColorPickerFrame:GetColorRGB() end
    c[1], c[2], c[3] = nr, ng, nb
    onChange()
  end
  if ColorPickerFrame.SetupColorPickerAndShow then
    ColorPickerFrame:SetupColorPickerAndShow({ r = r, g = g, b = b, hasOpacity = false,
      swatchFunc = function() apply() end, cancelFunc = function(prev) apply(prev) end })
  else
    -- old clients only (no SetupColorPickerAndShow): the picker is set up through its fields
    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame.previousValues = { r = r, g = g, b = b }
    ColorPickerFrame.func = function() apply() end
    ColorPickerFrame.cancelFunc = function(prev) apply(prev) end
    if ColorPickerFrame.SetColorRGB then ColorPickerFrame:SetColorRGB(r, g, b) end
    if ShowUIPanel then ShowUIPanel(ColorPickerFrame) else ColorPickerFrame:Show() end
  end
  -- Don't change the game's picker unless it would open behind our windows (DIALOG):
  -- writing to Blizzard frames from addon code can taint them.
  local st = ColorPickerFrame.GetFrameStrata and ColorPickerFrame:GetFrameStrata()
  if st ~= "FULLSCREEN_DIALOG" and st ~= "TOOLTIP" and not InCombatLockdown() then
    ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
  end
  if ColorPickerFrame.Raise then ColorPickerFrame:Raise() end
end

UI.PickColor = pickColor
-- Command Center's Settings and BOAB use UI.PickColor too (it lived on Command Center's kit when the
-- Messenger was built in): keep giving it to Command Center's kit if it has none of its own
if own.withCC and type(S.UI) == "table" and S.UI ~= UI and not S.UI.PickColor then S.UI.PickColor = pickColor end

local function bubble(parent, w, text, K)
  K = K or UI
  local b = K:Panel(parent, w, 26)
  b.fs = K:Text(b, text, "small"); b.fs:SetPoint("LEFT", 9, 0)
  return b
end
-- Bubble colours on the rounded panel. (It used to put a plain white backdrop on top,
-- which the new rounded look never recoloured - every bubble came out white.)
local function look(b, c, tc, K)
  K = K or b.__kit or UI
  local edge = { math.min(1, c[1] + 0.15), math.min(1, c[2] + 0.15), math.min(1, c[3] + 0.15) }
  b.__bubble = { c = { c[1], c[2], c[3] }, e = edge }
  -- own skin so a theme change doesn't repaint it in the panel colour
  K:Skin(b, function(self) local d = self.__bubble; if d then K.Flat(self, d.c, 0.95, d.e, 1) end end)
  if b.fs then b.fs:SetTextColor(tc[1], tc[2], tc[3]) end
end
S.MsgBubbleLook = look

---------------------------------------------------------------------------
-- (2.3.0) The settings window in Psst!'s own look: the rounded panel, dark head, tabs, and the rows
-- and switches of a chat's own settings (Panels.lua P.ChatSettings). Three tabs: Chats, Alerts,
-- Layout and look. Command Center's Settings page gets the same rows without tabs, one page after
-- the other (S:BuildMessengerSettings). Same settings as before - only the window changed.
---------------------------------------------------------------------------
local ROWH = 30
local function KK() return own.K end
local function G() return S.db.global end

-- a window of ours: rounded panel, dark head with the icon, title and close button; dragged by the
-- head; Escape closes it
local function kWindow(name, title, w, h)
  local K = KK()
  local C = K.C()
  local f = K.Panel(UIParent, name, true)
  f:SetSize(w, h); f:SetPoint("CENTER", 0, 40)
  f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
  f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
  f:Hide()
  local head = CreateFrame("Frame", nil, f)
  head:SetPoint("TOPLEFT", 1, -1); head:SetPoint("TOPRIGHT", -1, -1); head:SetHeight(34)
  head.bg = K.RFill(head, C.head, 7, "top")
  head.line = K.Line(head, C.line); head.line:SetPoint("BOTTOMLEFT"); head.line:SetPoint("BOTTOMRIGHT")
  head.icon = head:CreateTexture(nil, "ARTWORK"); head.icon:SetSize(18, 18); head.icon:SetPoint("LEFT", 10, 0)
  K.Tex(head.icon, "Interface\\AddOns\\" .. (own.ADDON or "PsstMessenger") .. "\\icon")
  head.title = K.Text(head, 14, C.accent); head.title:SetPoint("LEFT", head.icon, "RIGHT", 8, 0); head.title:SetText(title)
  head.close = K.IconButton(head, "i_close", 24, function() f:Hide() end, "Close"); head.close:SetPoint("RIGHT", -6, 0)
  head:EnableMouse(true); head:RegisterForDrag("LeftButton")
  head:SetScript("OnDragStart", function() f:StartMoving() end)
  head:SetScript("OnDragStop", function() f:StopMovingOrSizing(); if f.SetUserPlaced then pcall(f.SetUserPlaced, f, false) end end)
  K.Skin(head, function(self, c)
    self.bg:SetColorTexture(c.head[1], c.head[2], c.head[3], 1)
    self.line:SetColorTexture(c.line[1], c.line[2], c.line[3], 1)
    K.Color(self.title, c.accent)
  end)
  f.head = head
  if UISpecialFrames then table.insert(UISpecialFrames, name) end
  return f
end
own.KWindow = kWindow

-- a column of rows: section titles, switches, choices (a menu), buttons and notes
local function newForm(parent, width)
  local K = KK()
  local form = CreateFrame("Frame", nil, parent)
  form:SetWidth(width)
  form.rows, form.y = {}, 0
  local function add(r, h)
    h = h or ROWH
    r:SetPoint("TOPLEFT", form, "TOPLEFT", 0, -form.y); r:SetPoint("RIGHT", form, "RIGHT", 0, 0); r:SetHeight(h)
    form.y = form.y + h
    form.rows[#form.rows + 1] = r
    form:SetHeight(form.y)
    return r
  end
  local function tipOn(r, label, tip)
    if not tip then return end
    r:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(label, 1, 0.82, 0)
      GameTooltip:AddLine(type(tip) == "function" and tip() or tip, 1, 1, 1, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  end
  local function lined(r, label)
    r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
    r.fs = K.Text(r, 12); r.fs:SetPoint("LEFT", 2, 0); r.fs:SetText(label)
    K.Skin(r, function(s, c) s.line:SetColorTexture(c.line[1], c.line[2], c.line[3], 1); K.Color(s.fs, s.off and c.dim or c.text) end)
  end
  function form:Section(text)
    local r = CreateFrame("Frame", nil, self)
    r.fs = K.Text(r, 12, K.C().gold); r.fs:SetPoint("BOTTOMLEFT", 2, 7); r.fs:SetText(text)
    K.Skin(r, function(s, c) K.Color(s.fs, c.gold) end)
    return add(r, self.y == 0 and 26 or 40)
  end
  function form:Switch(label, tip, get, set)
    local r = CreateFrame("Button", nil, self)
    lined(r, label)
    r.sw = K.Switch(r, get, function(v) set(v); S:Fire("MSGR_STYLE") end)
    r.sw:SetPoint("RIGHT", -2, 0)
    r.fs:SetPoint("RIGHT", r.sw, "LEFT", -8, 0)
    r:SetScript("OnClick", function(self) local fn = self.sw:GetScript("OnClick"); if fn then fn(self.sw, "LeftButton") end end)
    tipOn(r, label, tip)
    function r:Refresh() self.sw:Refresh() end
    return add(r)
  end
  -- opts: { { text, value }, ... } or a function giving them
  function form:Choice(label, tip, opts, get, set, enabled)
    local r = CreateFrame("Button", nil, self)
    r.hl = K.RFill(r, { 1, 1, 1, 0 }, 5)
    lined(r, label)
    r.chev = r:CreateTexture(nil, "ARTWORK"); r.chev:SetSize(12, 12); r.chev:SetPoint("RIGHT", -4, 0)
    K.Tex(r.chev, UI.MEDIA .. "UI\\i_down")
    r.val = K.Text(r, 12, K.C().btn); r.val:SetPoint("RIGHT", r.chev, "LEFT", -6, 0); r.val:SetJustifyH("RIGHT")
    local function list() return type(opts) == "function" and opts() or opts end
    local function textOf(v)
      for _, o in ipairs(list()) do if o.value == v then return o.text end end
      return tostring(v or "")
    end
    local function on() return not enabled or enabled() end
    r:SetScript("OnClick", function(self)
      if not on() then return end
      local cur = get()
      local items = { { text = label, title = true } }
      for _, o in ipairs(list()) do
        items[#items + 1] = { text = o.text, checked = o.value == cur, func = function() set(o.value); S:Fire("MSGR_STYLE"); self:Refresh() end }
      end
      UI:Menu(self.val, items)
    end)
    tipOn(r, label, tip)
    local function hover(self) local c = KK().C(); self.hl:SetColorTexture(c.sel[1], c.sel[2], c.sel[3], (self:IsMouseOver() and on()) and 0.6 or 0) end
    r:HookScript("OnEnter", hover); r:HookScript("OnLeave", hover)
    function r:Refresh()
      local c = KK().C()
      self.off = not on()
      self.val:SetText(textOf(get()))
      K.Color(self.val, self.off and c.dim or c.btn); K.Color(self.fs, self.off and c.dim or c.text)
      self.chev:SetVertexColor(c.btn[1], c.btn[2], c.btn[3], self.off and 0.35 or 1)
      hover(self)
    end
    return add(r)
  end
  -- a row with a button at its right; update(row) runs on every refresh (texts, shown or not)
  function form:Action(label, tip, btnText, w, onClick, update, primary)
    local r = CreateFrame("Frame", nil, self)
    r:EnableMouse(true)
    lined(r, label)
    r.btn = K.Button(r, btnText, w or 120, 24, function(b) onClick(b) end, primary and "primary" or nil)
    r.btn:SetPoint("RIGHT", -2, 0)
    r.fs:SetPoint("RIGHT", r.btn, "LEFT", -8, 0)
    tipOn(r, label, tip)
    function r:Refresh() if update then update(self) end end
    return add(r)
  end
  -- muted text that can wrap (fixed height)
  function form:Note(text, h)
    local r = CreateFrame("Frame", nil, self)
    r.fs = K.Text(r, 11, K.C().muted); r.fs:SetPoint("TOPLEFT", 2, -7); r.fs:SetPoint("RIGHT", -2, 0)
    r.fs:SetWordWrap(true); r.fs:SetJustifyV("TOP")
    K.Skin(r, function(s, c) K.Color(s.fs, c.muted) end)
    function r:Refresh() self.fs:SetText(type(text) == "function" and (text() or "") or text) end
    return add(r, h or 40)
  end
  function form:Refresh() for _, r in ipairs(self.rows) do if r.Refresh then r:Refresh() end end end
  return form
end

-- the three pages. Each is { key, label, form }.
local function buildPages(parent, width)
  local cfg = S.MsgCfg
  local function relayout() if own.PU then own.PU.Layout() end end
  local function D() return own.D end
  local pages = {}

  -- Chats --------------------------------------------------------------------
  local a = newForm(parent, width)
  a:Section("Opening chats")
  a:Choice("Open chats as", "Pop-up windows beside your chat box, or the full view inside your chat box.",
    { { text = "Pop-up windows", value = "popup" }, { text = "Full view in the chat box", value = "full" } },
    function() return G().msgView or "popup" end, function(v) G().msgView = v end)
  a:Choice("Windows at once", "How many pop-up chat windows can be open next to each other. More go to chat bubbles.",
    { { text = "1", value = 1 }, { text = "2", value = 2 }, { text = "3", value = 3 }, { text = "4", value = 4 }, { text = "5", value = 5 } },
    function() return tonumber(G().msgMaxWin) or 3 end, function(v) G().msgMaxWin = v end)
  a:Switch("Open a window when someone whispers", "Off: a round chat bubble with the count shows instead. You can change it for one person with the gear in their chat.",
    function() return G().msgAutoWin ~= false end, function(v) G().msgAutoWin = v and true or false end)
  a:Section("Whispers")
  a:Switch("Hide whispers from your chat box", "They are all in Psst! - Battle.net whispers too.",
    function() return G().msgWhispersHideChat ~= false end, function(v) G().msgWhispersHideChat = v and true or false end)
  a:Switch("/r and /w open the chat here", "Start a whisper in the game's chat box (/r, /w name, Tab through recent names) and that person's chat opens in Psst! instead. Not in combat.",
    function() return G().msgCatchWhispers ~= false end, function(v) G().msgCatchWhispers = v and true or false end)
  a:Switch("Send \"Seen\" and \"typing...\"", "Players who also have Psst! see when you read their message and when you're typing. You see theirs either way. (Not over Battle.net.)",
    function() return G().msgSendSeen ~= false end, function(v) G().msgSendSeen = v and true or false; G().msgSendTyping = G().msgSendSeen end)
  -- (2.2.1) on unless turned off
  a:Switch("Hide offline Battle.net friends", "Battle.net friends who are offline don't show in your contacts or the name search. Your chats with them stay.",
    function() return G().msgHideOfflineBN ~= false end, function(v) G().msgHideOfflineBN = v and true or false; S:Fire("PLAYER_INFO") end)
  a:Section("People")
  a:Switch("Record player history", "Trades, quests together, dungeons, raids, portals, summons and enchants with each player (History tab in their profile).",
    function() return G().msgHistory ~= false end, function(v) G().msgHistory = v and true or false end)
  a:Switch("Add services I use by themselves", "A portal you take, a summon you accept, an enchant put on your item or conjured food you're traded marks that person with the service.",
    function() return G().msgAutoServices ~= false end, function(v) G().msgAutoServices = v and true or false end)
  -- (2.1.3) archived chats (drag a chat left in your inbox): restore or delete them there
  a:Action("Archived chats", "Chats you archived (dragged left, or right-click > Archive). Each one is deleted for good 7 days after you archive it; a new message brings it back.",
    "Open", 90, function() S:ShowArchivedChats() end,
    function(r)
      local n = S.ArchivedConversations and #S:ArchivedConversations() or 0
      r.fs:SetText(n > 0 and ("Archived chats (" .. n .. ")") or "Archived chats")
    end)
  a:Note(function() return "Drag a chat to the left in your inbox to archive it. Archived chats are deleted for good after " .. (S.ARCHIVE_DAYS or 7) .. " days." end, 38)
  pages[#pages + 1] = { key = "chats", label = "Chats", form = a }

  -- Alerts -------------------------------------------------------------------
  local b = newForm(parent, width)
  b:Section("Message alerts")
  b:Choice("When someone messages me", "Count + pop-up box: the number on the Messages tab and the envelope, and a box with a preview. Count only: just the number. Off: nothing.",
    { { text = MODE_TEXT.popup, value = "popup" }, { text = MODE_TEXT.badge, value = "badge" }, { text = MODE_TEXT.off, value = "off" } },
    function() return cfg(S).notify end, function(v) cfg(S).notify = v end)
  b:Choice("Pop-up stays for", "How long the message pop-up box stays. It stays while your mouse is over it.",
    { { text = "3 seconds", value = 3 }, { text = "5 seconds", value = 5 }, { text = "6 seconds", value = 6 }, { text = "8 seconds", value = 8 }, { text = "12 seconds", value = 12 } },
    function() return cfg(S).popupTime or 6 end, function(v) cfg(S).popupTime = v end)
  b:Action("See the pop-up", "Shows the message pop-up box once, so you see what it looks like and where it is.", "Preview", 90, function()
    S:MsgToast(S.me, "This is what a new message looks like. Click me to open the chat!", nil, true)
  end)
  b:Switch("Play a sound", "A sound when a message comes in. You can change it for one person with the gear in their chat.",
    function() return cfg(S).sound and true or false end, function(v) cfg(S).sound = v end)
  do
    local opts = {}
    for _, s in ipairs(S.MSG_SOUNDS) do opts[#opts + 1] = { text = s.text, value = s.key } end
    b:Choice("Sound", nil, opts, function() return cfg(S).soundKey end, function(v) cfg(S).soundKey = v; S:PlayMsgSound(v, true) end,
      function() return cfg(S).sound and true or false end)
  end
  b:Action("Hear it", nil, "Test", 90, function() S:PlayMsgSound(cfg(S).soundKey, true) end)
  b:Section("For one person")
  b:Note(function()
    local list = {}
    for who in pairs(cfg(S).people) do
      local sm = S:MsgPersonSummary(who)
      list[#list + 1] = (S.DisplayName and S.DisplayName(who) or S.Short(who)) .. ((sm and sm ~= "") and (" (" .. sm .. ")") or "")
    end
    table.sort(list)
    if #list == 0 then return "None - use the gear at the top of a chat to set alerts for one person." end
    local shown = {}
    for i = 1, math.min(6, #list) do shown[i] = list[i] end
    return table.concat(shown, ", ") .. (#list > 6 and (" and " .. (#list - 6) .. " more") or "")
  end, 52)
  b:Action("Every per-person setting", "Remove the alert settings you made for single people.", "Reset all", 90, function()
    UI:Confirm("Remove every per-person alert setting?", function() wipe(cfg(S).people); S:Fire("MSGR_STYLE") end)
  end, function(r) local n = next(cfg(S).people) ~= nil; r.btn:SetEnabled(n); r.btn:Paint() end)
  pages[#pages + 1] = { key = "alerts", label = "Alerts", form = b }

  -- Layout and look ------------------------------------------------------------
  local c = newForm(parent, width)
  c:Section("Where things sit")
  c:Action("Move things around", function()
    return "Every part of Psst! shows as a box you can drag: the Messages tab, the chat bubbles, where chat windows open and the message pop-up."
      .. ((own.L and own.L.Collective and own.L.Collective()) and " The Collective's \"move everything\" moves them too." or "")
      .. ((own.EM and own.EM.Present()) and " So does EllesmereUI's Unlock Mode." or "")
  end, "Layout mode", 120, function() if own.L then own.L.Enter() end end, nil, true)
  c:Action("Put everything back", "Everything goes back beside your chat box, where it started.", "Put back", 120, function()
    UI:Confirm("Put every part of Psst! back beside your chat box?", function() if own.L then own.L.ResetAll() end end)
  end, function(r) local moved = own.L and own.L.AnyMoved and own.L.AnyMoved(); r.btn:SetEnabled(moved and true or false); r.btn:Paint() end)
  c:Section("On the screen")
  c:Switch("Messages tab in the chat box", "A Messages tab above your chat box (EllesmereUI's or the game's) opens the full view.",
    function() return G().msgTab ~= false end, function(v) G().msgTab = v and true or false; if D() then D().Apply() end end)
  c:Switch("Chat bubbles for minimised chats", "A minimised chat waits as a round bubble with the person's picture.",
    function() return G().msgHeads ~= false end, function(v) G().msgHeads = v and true or false; relayout() end)
  c:Switch("Search bubble (magnifying glass)", "A round bubble with a magnifying glass, always beside your chats: message someone new or find who offers a service.",
    function() return G().msgFindBubble ~= false end, function(v) G().msgFindBubble = v and true or false; relayout() end)
  c:Choice("Chat bubble size", "Ctrl + mouse wheel on a bubble changes it too.",
    { { text = "Small", value = 34 }, { text = "Normal", value = 46 }, { text = "Big", value = 58 }, { text = "Huge", value = 70 } },
    function() return tonumber(G().msgHeadSize) or 46 end, function(v) G().msgHeadSize = v; relayout() end)
  c:Section("Animations")
  c:Choice("Animations", "Full: windows slide and pop. Reduced: short fades only. Off: everything appears at once.",
    { { text = "Full", value = "full" }, { text = "Reduced", value = "reduced" }, { text = "Off", value = "off" } },
    function() return G().msgAnim or "full" end, function(v) G().msgAnim = v end)
  c:Choice("Animation speed", nil,
    { { text = "Slow", value = 0.7 }, { text = "Normal", value = 1 }, { text = "Fast", value = 1.5 } },
    function() return tonumber(G().msgAnimSpeed) or 1 end, function(v) G().msgAnimSpeed = v end,
    function() return G().msgAnim ~= "off" end)
  -- EllesmereUI installed: fade with its chat, and Psst!'s windows in its look (Ellesmere.lua)
  local EM = own.EM
  if EM and EM.Present() then
    c:Section("EllesmereUI")
    c:Switch("Fade and hide with EllesmereUI's chat", "Psst! fades when your chat fades (same delay and strength) and hides when its rules hide it (in combat, out of groups...). It stays while you use it.",
      function() return G().msgMatchChat ~= false end, function(v) G().msgMatchChat = v and true or false end)
    c:Switch("EllesmereUI look", function()
      return "Psst!'s windows in EllesmereUI's colours, font and square corners. Only Psst! changes." .. (EM.Blocked() and ("\n|cffff8866" .. EM.BLOCKED_TEXT .. "|r") or "")
    end, function() return EM.On() end, function(v) EM.Set(v) end)
  end
  pages[#pages + 1] = { key = "layout", label = "Layout and look", form = c }
  return pages
end

-- Command Center's Settings page: every row, page after page (no tabs)
local prefsWin
function S:BuildMessengerSettings(parent, width)
  local f = CreateFrame("Frame", nil, parent)
  f:SetWidth(width)
  local pages = buildPages(f, width)
  local y = 0
  for _, p in ipairs(pages) do
    p.form:ClearAllPoints(); p.form:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    y = y + p.form.y + 12
  end
  f:SetHeight(y)
  f.pages = pages
  function f:Refresh() for _, p in ipairs(self.pages) do p.form:Refresh() end end
  f:SetScript("OnShow", function(self) self:Refresh() end)
  S:Listen("MSGR_STYLE", function() if f:IsVisible() then f:Refresh() end end)
  f:Refresh()
  return f
end

-- Psst!'s own settings window (the gear in a chat > All Psst! settings, /psstmsg settings)
-- tab: "chats" / "alerts" / "layout" to open on that tab
function S:ShowMessengerSettings(tab)
  local K = KK()
  if not prefsWin then
    prefsWin = kWindow("CC_MessengerSettings", "Psst! settings", 540, 600)
    local w = prefsWin
    local pages = buildPages(w, 480)
    w.pages, w.page = pages, {}
    local list = {}
    for _, p in ipairs(pages) do list[#list + 1] = { key = p.key, label = p.label } end
    w.tabs = K.Tabs(w, list, function(key) w:Show_(key) end, 30)
    w.tabs:SetPoint("TOPLEFT", w.head, "BOTTOMLEFT", 14, -4)
    w.tline = K.Line(w, K.C().line); w.tline:SetPoint("TOPLEFT", 1, -69); w.tline:SetPoint("TOPRIGHT", -1, -69)
    K.Skin(w, function(self, c) self.tline:SetColorTexture(c.line[1], c.line[2], c.line[3], 1) end)
    for _, p in ipairs(pages) do
      local sc = K.Scroll(w)
      sc:SetPoint("TOPLEFT", 24, -78); sc:SetPoint("BOTTOMRIGHT", -30, 14)
      p.form:SetParent(sc.child); p.form:ClearAllPoints(); p.form:SetPoint("TOPLEFT", sc.child, "TOPLEFT", 0, 0)
      sc.child:SetHeight(p.form.y + 8)
      -- a thin bar at the right when the page is longer than the window
      sc.bar = CreateFrame("Frame", nil, w); sc.bar:SetWidth(4)
      sc.bar.t = K.RFill(sc.bar, K.C().line, 2)
      function sc:Bar()
        local h, ch = self:GetHeight() or 1, self.child:GetHeight() or 1
        if ch <= h + 1 then self.bar:Hide() return end
        local bh = math.max(24, h * h / ch)
        local top = (self:GetVerticalScroll() or 0) / (ch - h) * (h - bh)
        self.bar:ClearAllPoints(); self.bar:SetHeight(bh); self.bar:SetPoint("TOPLEFT", self, "TOPRIGHT", 12, -top)
        local c = KK().C(); self.bar.t:SetColorTexture(c.line[1] * 2, c.line[2] * 2, c.line[3] * 2, 1)
        self.bar:Show()
      end
      sc:HookScript("OnMouseWheel", function(self) self:Bar() end)
      sc:HookScript("OnSizeChanged", function(self) self:Bar() end)
      sc:Hide()
      w.page[p.key] = sc
    end
    function w:Show_(key)
      if not self.page[key] then key = "chats" end
      self.cur = key
      for k, sc in pairs(self.page) do
        sc:SetShown(k == key)
        if k == key then sc:SetVerticalScroll(0); sc:Bar() else sc.bar:Hide() end
      end
      self.tabs:Select(key)
    end
    function w:Refresh() for _, p in ipairs(self.pages) do p.form:Refresh() end end
    w:SetScript("OnShow", function(self) self:Refresh() end)
    S:Listen("MSGR_STYLE", function() if w:IsShown() then w:Refresh() end end)
    w.body = w   -- (older callers refresh prefsWin.body)
    w:Show_("chats")
  end
  if tab then prefsWin:Show_(tab) end
  prefsWin:Show(); prefsWin:Raise()
  prefsWin:Refresh()
end
function S:MessengerSettingsWindow() return prefsWin end

---------------------------------------------------------------------------
-- (2.1.3) Archived chats: a list with Restore / Delete now, and how many days each has left
-- (2.3.0: in Psst!'s look, like the settings window)
---------------------------------------------------------------------------
local archWin
local ROW_H = 44
function S:ShowArchivedChats()
  local K = KK()
  if not archWin then
    archWin = kWindow("CCMsgr_Archive", "Archived chats", 460, 440)
    local C = K.C()
    local note = K.Text(archWin, 11, C.muted)
    note:SetPoint("TOPLEFT", 16, -44); note:SetPoint("RIGHT", -16, 0); note:SetWordWrap(true); note:SetJustifyV("TOP")
    note:SetText("Chats you archived. Each one is deleted for good " .. (S.ARCHIVE_DAYS or 7) .. " days after you archived it. A new message from them brings the chat back to your inbox.")
    archWin.note = note
    local sc = K.Scroll(archWin)
    sc:SetPoint("TOPLEFT", 12, -84); sc:SetPoint("BOTTOMRIGHT", -12, 12)
    archWin.sc, archWin.child, archWin.rows = sc, sc.child, {}
    archWin.empty = K.Text(archWin, 12, C.muted)
    archWin.empty:SetPoint("TOP", sc, "TOP", 0, -40); archWin.empty:SetWidth(360); archWin.empty:SetWordWrap(true); archWin.empty:SetJustifyH("CENTER")
    archWin.empty:SetText("Nothing archived. Drag a chat to the left in your inbox to archive it.")
    K.Skin(archWin, function(self, c) K.Color(self.note, c.muted); K.Color(self.empty, c.muted) end)
    function archWin:Render()
      local list = S:ArchivedConversations()
      for _, r in ipairs(self.rows) do r:Hide() end
      for i, e in ipairs(list) do
        local r = self.rows[i]
        if not r then
          r = CreateFrame("Frame", nil, self.child)
          r:SetHeight(ROW_H)
          r.line = K.Line(r, K.C().line); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
          r.av = r:CreateTexture(nil, "ARTWORK"); r.av:SetSize(30, 30); r.av:SetPoint("LEFT", 4, 0)
          r.name = K.Text(r, 12); r.name:SetPoint("TOPLEFT", r.av, "TOPRIGHT", 9, -1); r.name:SetWidth(170)
          r.left = K.Text(r, 11, K.C().muted); r.left:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -3); r.left:SetWidth(190)
          r.del = K.Button(r, "Delete now", 90, 24, function(b)
            local who = b:GetParent().who
            UI:Confirm("Delete your chat with " .. (S.DisplayName and S.DisplayName(who) or S.Short(who)) .. " for good?\n|cff888888Every message is wiped (only on this computer).|r", function()
              S:DeleteArchived(who, b:GetParent().key); archWin:Render()
            end, "Delete")
          end)
          r.del:SetPoint("RIGHT", -2, 0)
          r.res = K.Button(r, "Restore", 80, 24, function(b) S:RestoreConversation(b:GetParent().who, b:GetParent().key); archWin:Render() end, "primary")
          r.res:SetPoint("RIGHT", r.del, "LEFT", -6, 0)
          K.Skin(r, function(s, c) s.line:SetColorTexture(c.line[1], c.line[2], c.line[3], 1); K.Color(s.left, c.muted) end)
          self.rows[i] = r
        end
        r.who, r.key = e.name, e.key
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", self.child, "TOPLEFT", 0, -(i - 1) * ROW_H); r:SetPoint("RIGHT", self.child, "RIGHT", 0, 0)
        if S.MsgSetAvatar then S.MsgSetAvatar(r.av, e.name) end
        r.name:SetText(S.ColorName and S:ColorName(e.name) or (S.Short(e.name) or "?"))
        local days = e.daysLeft or 0
        local whose = (e.char and S.me and e.char ~= (S.MsgName and S.MsgName(S.me))) and (" - on " .. tostring(e.char)) or ""
        r.left:SetText((days <= 0 and "deleted soon" or (days == 1 and "deleted in 1 day" or ("deleted in " .. days .. " days"))) .. whose)
        r:Show()
      end
      self.child:SetHeight(math.max(10, #list * ROW_H))
      self.empty:SetShown(#list == 0)
    end
    archWin:SetScript("OnShow", function(self) self:Render() end)
    S:Listen("MSGR_DATA", function() if archWin:IsShown() then archWin:Render() end; if prefsWin and prefsWin:IsShown() then prefsWin:Refresh() end end)
  end
  archWin:Show(); archWin:Raise()
  archWin:Render()
end

---------------------------------------------------------------------------
-- Pop-up toast (bottom right of the screen, fades out)
---------------------------------------------------------------------------
local toast
local function inCombat() return InCombatLockdown and InCombatLockdown() end

local function setHint()
  if not toast then return end
  toast.hint:SetText(inCombat() and "|cffff9933In combat - open it after the fight|r" or "|cff888888Click to open the chat|r")
end

local function buildToast()
  toast = CreateFrame("Button", "CC_MessageToast", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  toast:SetSize(320, 70)
  toast:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 160)
  toast:SetFrameStrata("DIALOG")   -- above the chat windows
  toast:SetClampedToScreen(true)
  UI:Backdrop(toast, { 0.05, 0.05, 0.06, 0.94 })
  toast.av = toast:CreateTexture(nil, "ARTWORK"); toast.av:SetSize(40, 40); toast.av:SetPoint("LEFT", 12, 0)
  toast.icon = toast:CreateTexture(nil, "OVERLAY"); toast.icon:SetSize(16, 16); toast.icon:SetPoint("BOTTOMRIGHT", toast.av, "BOTTOMRIGHT", 4, -4)
  toast.icon:SetTexture("Interface\\Icons\\INV_Letter_02")
  toast.name = UI:Text(toast, "", "normal"); toast.name:SetPoint("TOPLEFT", toast.av, "TOPRIGHT", 10, 2); toast.name:SetPoint("RIGHT", -26, 0)
  toast.name:SetWordWrap(false)
  toast.text = UI:Text(toast, "", "small"); toast.text:SetPoint("TOPLEFT", toast.name, "BOTTOMLEFT", 0, -3); toast.text:SetPoint("RIGHT", -12, 0)
  toast.text:SetWordWrap(true); toast.text:SetHeight(26); toast.text:SetJustifyV("TOP")
  toast.hint = UI:Text(toast, "", "small"); toast.hint:SetPoint("BOTTOMLEFT", toast.av, "BOTTOMRIGHT", 10, -6)
  -- streamer mode: the words are replaced by soft grey bars so the stream can't read them
  toast.blur = CreateFrame("Frame", nil, toast)
  toast.blur:SetPoint("TOPLEFT", toast.text, "TOPLEFT", 0, -2); toast.blur:SetPoint("RIGHT", toast, "RIGHT", -16, 0); toast.blur:SetHeight(24)
  for i, w in ipairs({ 0.92, 0.6 }) do
    local bar = toast.blur:CreateTexture(nil, "ARTWORK")
    bar:SetTexture(UI.MEDIA .. "UI\\pill"); bar:SetVertexColor(0.55, 0.55, 0.58, 0.55)
    bar:SetPoint("TOPLEFT", 0, -(i - 1) * 12); bar:SetHeight(9)
    toast.blur["bar" .. i], toast.blur["w" .. i] = bar, w
    local glow = toast.blur:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture(UI.ART.glow); glow:SetVertexColor(0.6, 0.6, 0.65, 0.35)
    glow:SetPoint("TOPLEFT", bar, -6, 5); glow:SetPoint("BOTTOMRIGHT", bar, 6, -5)
  end
  toast.blur:SetScript("OnSizeChanged", function(self, w) self.bar1:SetWidth(w * self.w1); self.bar2:SetWidth(w * self.w2) end)
  toast.blur:Hide()
  local x = UI:CloseIcon(toast, 20); x:SetPoint("TOPRIGHT", -4, -4)
  x:SetScript("OnClick", function() toast:Hide() end)
  toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  toast:SetScript("OnClick", function(self, button)
    if button == "RightButton" then self:Hide() return end
    if inCombat() then setHint(); return end
    if self.preview then self:Hide() return end
    local who = self.who
    self:Hide()
    if who then S:ShowMessenger(who) end
  end)
  -- fade: hold, then fade out; hovering keeps it up
  toast:SetScript("OnUpdate", function(self, el)
    if self.hold then self:SetAlpha(1) return end   -- (2.3.0) the layout mode's example stays
    if not self.left then return end
    if self:IsMouseOver() then self.left = math.max(self.left, 1.0); self:SetAlpha(1) return end
    self.left = self.left - el
    if self.fadeIn < 0.25 then self.fadeIn = self.fadeIn + el; self:SetAlpha(math.min(1, self.fadeIn / 0.25)) end
    if self.left <= 0 then self:Hide()
    elseif self.left < 1 then self:SetAlpha(self.left) end
  end)
  toast:SetScript("OnHide", function(self) self.count = 0 end)
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_DISABLED"); ev:RegisterEvent("PLAYER_REGEN_ENABLED")
  ev:SetScript("OnEvent", setHint)
  toast.count = 0
  toast:Hide()
end

function S:MsgToast(who, text, key, preview)
  if not toast then buildToast() end
  local again = toast:IsShown() and toast.who == who and not preview
  toast.count = (again and toast.count or 0) + 1
  toast.who, toast.key, toast.preview = who, key, preview
  if S.MsgSetAvatar then S.MsgSetAvatar(toast.av, who) end
  toast.name:SetText(S:ColorName(who) .. (S.ServiceIcons and S.ServiceIcons(who) or "") .. (toast.count > 1 and ("  |cffaaaaaa(" .. toast.count .. " new)|r") or ""))
  local streamer = (S.StreamerOn and S.StreamerOn("whispers") or (not S.StreamerOn and S.db.global.streamer)) and not preview
  toast.text:SetText(streamer and "" or (text or ""))
  toast.blur:SetShown(streamer and true or false)
  if streamer then local w = (toast.blur:GetWidth() or 240); toast.blur.bar1:SetWidth(w * 0.92); toast.blur.bar2:SetWidth(w * 0.6) end
  setHint()
  if streamer then toast.hint:SetText("|cff888888Streamer mode - text hidden|r") end
  toast.left = S:MsgCfg().popupTime or 6
  toast.fadeIn = toast:IsShown() and 1 or 0
  toast:SetAlpha(toast:IsShown() and 1 or 0)
  toast:Show()
  if S.PlaceToasts then S:PlaceToasts() end
  S:PlaceMsgToast()
end
S.MessageToastFrame = function() return toast end
-- (2.3.0) the pop-up's own spot (layout mode, The Collective, EllesmereUI's Unlock Mode); build = make it if it isn't there
function S:MsgToastFrame(build)
  if not toast and build then buildToast() end
  return toast
end
function S:PlaceMsgToast()
  if not toast then return end
  local L = own.L
  local x, y
  if L and L.Get then x, y = L.Get("toast") end
  if x then L.PutAt(toast, x, y)
  elseif not S.PlaceToasts then toast:ClearAllPoints(); toast:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -24, 160) end
end
