local ADDON, ns = ...
local C = ns.Core
local O = {}
ns.Options = O

local PANEL_W, PANEL_H = 360, 510
local panel

local function divider(parent, y)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetColorTexture(1, 1, 1, 0.08)
  t:SetHeight(1)
  t:SetPoint("TOPLEFT", 14, y)
  t:SetPoint("TOPRIGHT", -14, y)
  return t
end

local function heading(parent, text, x, y)
  local fs = parent:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
  fs:SetPoint("TOPLEFT", x, y)
  fs:SetText(text)
  fs:SetTextColor(1, 0.82, 0)
  return fs
end

local function check(parent, text, x, y, get, set)
  local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
  cb:SetPoint("TOPLEFT", x, y)
  cb:SetSize(24, 24)
  -- the template's label is .text on some builds and .Text on others
  local lbl = cb:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  lbl:SetPoint("LEFT", cb, "RIGHT", 2, 0)
  lbl:SetText(text)
  cb.label = lbl
  cb:SetScript("OnClick", function(self) set(self:GetChecked() and true or false) end)
  cb.Refresh = function(self) self:SetChecked(get()) end
  return cb
end

function O.Build()
  if panel then return panel end

  panel = CreateFrame("Frame", "FYBOptionsFrame", UIParent, "BackdropTemplate")
  panel:SetSize(PANEL_W, PANEL_H)
  panel:SetPoint("CENTER")
  panel:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 24,
    insets = { left = 6, right = 6, top = 6, bottom = 6 },
  })
  panel:SetMovable(true)
  panel:EnableMouse(true)
  panel:RegisterForDrag("LeftButton")
  panel:SetScript("OnDragStart", panel.StartMoving)
  panel:SetScript("OnDragStop", panel.StopMovingOrSizing)
  panel:SetClampedToScreen(true)
  panel:Hide()
  table.insert(UISpecialFrames, "FYBOptionsFrame")

  local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOP", 0, -16)
  title:SetText("FluffYouBlizzard")

  local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  sub:SetPoint("TOP", title, "BOTTOM", 0, -4)
  sub:SetText("softens what you send, keeps the sentence")
  sub:SetTextColor(0.7, 0.7, 0.7)

  local close = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -6, -6)

  divider(panel, -52)

  panel.widgets = {}
  local function reg(w) table.insert(panel.widgets, w); return w end

  local y = -62
  reg(check(panel, "Filtering on", 18, y,
    function() return C.cfg().enabled end,
    function(v) C.cfg().enabled = v end))
  y = y - 26
  reg(check(panel, "Announce changes in chat (off by default)", 18, y,
    function() return C.cfg().announce end,
    function(v) C.cfg().announce = v end))
  y = y - 26
  reg(check(panel, "Self-mute (send nothing at all)", 18, y,
    function() return C.cfg().selfMute end,
    function(v) C.cfg().selfMute = v end))

  y = y - 30
  divider(panel, y + 8)
  heading(panel, "How far it looks for who you mean", 18, y)
  y = y - 22
  local slider = CreateFrame("Slider", "FYBWindowSlider", panel, "OptionsSliderTemplate")
  slider:SetPoint("TOPLEFT", 24, y)
  slider:SetWidth(PANEL_W - 70)
  slider:SetMinMaxValues(2, 8)
  slider:SetValueStep(1)
  if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end

  -- these are globals on older builds and members on newer ones
  local sname = slider.GetName and slider:GetName() or nil
  local low = slider.Low or (sname and _G[sname .. "Low"])
  local high = slider.High or (sname and _G[sname .. "High"])
  local valText = slider.Text or (sname and _G[sname .. "Text"])
  if low and low.SetText then low:SetText("2") end
  if high and high.SetText then high:SetText("8") end
  if not (valText and valText.SetText) then
    valText = slider:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    valText:SetPoint("BOTTOM", slider, "TOP", 0, 2)
  end

  local function setWindowText(v)
    if valText and valText.SetText then valText:SetText(("%d words"):format(v)) end
  end

  slider:SetScript("OnValueChanged", function(_, v)
    v = math.floor(v + 0.5)
    C.cfg().window = v
    setWindowText(v)
  end)
  slider.Refresh = function(self)
    local v = C.cfg().window
    self:SetValue(v)
    setWindowText(v)
  end
  reg(slider)

  y = y - 48
  divider(panel, y + 8)
  heading(panel, "Channels", 18, y)
  y = y - 22

  local CHANS = {
    { "SAY", "Say" }, { "YELL", "Yell" },
    { "PARTY", "Party" }, { "RAID", "Raid" },
    { "GUILD", "Guild" }, { "INSTANCE_CHAT", "Instance" },
    { "WHISPER", "Whisper" }, { "CHANNEL", "Channels" },
    { "OFFICER", "Officer" }, { "EMOTE", "Emotes" },
  }
  for i, c in ipairs(CHANS) do
    local col = (i - 1) % 2
    local row = math.floor((i - 1) / 2)
    local key = c[1]
    reg(check(panel, c[2], 18 + col * 150, y - row * 24,
      function() return C.cfg().channels[key] end,
      function(v) C.cfg().channels[key] = v end))
  end
  y = y - (math.ceil(#CHANS / 2) * 24) - 14

  divider(panel, y + 10)
  heading(panel, "Try a line (sends nothing)", 18, y)
  y = y - 24

  local box = CreateFrame("EditBox", nil, panel, "InputBoxTemplate")
  box:SetPoint("TOPLEFT", 24, y)
  box:SetSize(PANEL_W - 60, 20)
  box:SetAutoFocus(false)
  box:SetMaxLetters(200)

  local outBox = CreateFrame("Frame", nil, panel, "BackdropTemplate")
  outBox:SetPoint("TOPLEFT", 20, y - 28)
  outBox:SetPoint("TOPRIGHT", -20, y - 28)
  outBox:SetHeight(58)
  outBox:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  outBox:SetBackdropColor(0, 0, 0, 0.45)
  outBox:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)

  local out = outBox:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  out:SetPoint("TOPLEFT", 8, -8)
  out:SetPoint("BOTTOMRIGHT", -8, 8)
  out:SetJustifyH("LEFT")
  out:SetJustifyV("TOP")
  out:SetText("")

  box:SetScript("OnEnterPressed", function(self)
    local text = self:GetText()
    if text == "" then out:SetText("") return end
    local action, result = C.preview(text)
    if action == "swap" then
      out:SetText("|cff7fd4ff" .. result .. "|r")
    else
      out:SetText("|cff909090unchanged|r")
    end
  end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

  local hint = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("BOTTOM", 0, 14)
  hint:SetText("/fyb debug  |  /fyb selftest")

  panel.Refresh = function(self)
    for _, w in ipairs(self.widgets) do
      if w.Refresh then w:Refresh(w) end
    end
  end

  return panel
end

function O.Toggle()
  local p = O.Build()
  if p:IsShown() then
    p:Hide()
  else
    p:Refresh(p)
    p:Show()
  end
end
