local Addon = LibStub("AceAddon-3.0"):NewAddon(
    "HoverTrinketSwap",
    "AceEvent-3.0",
    "AceConsole-3.0"
);

local Flyout = LibStub("Technikhighknee-LibFlyout");
local Inventory = LibStub("Technikhighknee-LibInventory");
local DataBroker = LibStub("LibDataBroker-1.1");
local MinimapIcon = LibStub("LibDBIcon-1.0");

local SIZE, GAP = 36, 4;
local QUEUED_ICON = 134376;

local directions = {
    RIGHT = "DOWN",
    DOWN = "LEFT",
    LEFT = "UP",
    UP = "RIGHT"
};

local defaults = {
    profile = {
        x = -200,
        y = -100,
        direction = "RIGHT",
        visible = true,
        minimap = {
            minimapPos = 225
        }
    }
};

function Addon:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New(
        "HoverTrinketSwapDB", defaults
    );

    if self.db:GetCurrentProfile() == "Default" then
        self.db:SetProfile(self.db.keys.char);
        self.db:CopyProfile("Default", true);
    end

    self:RegisterChatCommand("hovertrinketswap", "ResetPosition");
    self:RegisterChatCommand("hts", "ResetPosition");

    self:CreateMinimapButton();

    local lifecycle = CreateFrame("Frame");

    lifecycle:RegisterEvent("PLAYER_REGEN_ENABLED");

    lifecycle:SetScript("OnEvent", function()
        self:UpdateView();
    end);
end

function Addon:OnEnable()
    self.active = true;

    self.queue = Inventory:CreateEquipQueue(
        function()
            self:RefreshVisuals();

            if self.tooltip then
                self.tooltip:Refresh();
            end
        end,
        function(reason)
            self:Print(reason);
        end
    );

    Inventory.RegisterCallback(
        self, "InventoryChanged", "Refresh"
    );

    self:RegisterEvent(
        "BAG_UPDATE_COOLDOWN", "RefreshVisuals"
    );

    self:RegisterEvent(
        "SPELL_UPDATE_COOLDOWN", "RefreshVisuals"
    );

    self:RegisterEvent(
        "PLAYER_REGEN_DISABLED", "FinishDrag"
    );

    MinimapIcon:Show(self:GetName());
    self:UpdateView();
end

function Addon:OnDisable()
    self.active = false;

    MinimapIcon:Hide(self:GetName());

    Inventory.UnregisterCallback(
        self, "InventoryChanged"
    );

    if self.tooltip then
        self.tooltip:Hide();
    end

    if self.queue then
        self.queue:Destroy();
        self.queue = nil;
    end

    if self.menu then
        self.menu:Close();
    end

    if self.frame and not InCombatLockdown() then
        self.frame:Hide();
    end
end

function Addon:CreateMinimapButton()
    local launcher = DataBroker:NewDataObject(self:GetName(), {
        type = "launcher",
        text = "Hover Trinket Swap",
        icon = "Interface\\AddOns\\HoverTrinketSwap\\Icon.tga",

        OnClick = function(_, button)
            if self.active and button == "LeftButton" then
                self:ToggleView();
            end
        end,

        OnTooltipShow = function (tooltip)
            tooltip:AddLine("Hover Trinket Swap");
        end
    });

    MinimapIcon:Register(
        self:GetName(),
        launcher,
        self.db.profile.minimap
    );
end

function Addon:ToggleView()
    self.db.profile.visible = not self.db.profile.visible;
    self:UpdateView();
end

function Addon:UpdateView()
    if InCombatLockdown() then return end;

    if not self.active or not self.db.profile.visible then
        if self.frame then
            self.tooltip:Hide();
            self.menu:Close();
            self.frame:Hide();
        end

        return;
    end

    if not self.frame then
        self:CreateView();
    end

    if not self.frame:IsShown() then
        self:ApplyLayout();
        self.frame:Show();
    end

    self:Refresh();
end

function Addon:CreateView()
    self.slots = {};

    local frame = CreateFrame("Frame", nil, UIParent);

    frame:SetMovable(true);
    frame:SetClampedToScreen(true);
    frame:Hide();

    self.frame = frame;

    self.menu = Flyout:Create({
        size = SIZE,
        gap = GAP,
        tooltipBoundary = frame
    });

    self.tooltip = self.menu:GetTooltip();

    for slot = 13, 14 do
        local button = CreateFrame(
            "Button",
            nil,
            frame,
            "SecureActionButtonTemplate"
        );

        button:SetSize(SIZE, SIZE);

        button:SetHighlightTexture(
            "Interface\\Buttons\\ButtonHilight-Square"
        );

        button.slot = slot;

        local _, emptyTexture =
            C_PaperDollInfo.GetInventorySlotInfoForInvSlot(slot);

        button.emptyTexture = emptyTexture;
        button:SetNormalTexture(emptyTexture);

        button.cooldown = Flyout:CreateCooldown(button);
        button.marker = Flyout:CreateMarker(button);

        button:RegisterForClicks(
            "LeftButtonUp",
            "RightButtonUp"
        );

        button:SetAttribute("useOnKeyDown", false);
        button:SetAttribute("*item1", tostring(slot));
        button:SetAttribute("shift-type1", "");
        button:SetAttribute("checkselfcast", true);

        button:HookScript("OnClick", function(_, mouseButton)
            if not self.active
                or mouseButton ~= "RightButton"
                or InCombatLockdown()
            then
                return;
            end

            if IsShiftKeyDown() then
                self:RotateLayout();

            else
                if self.queue:IsBusy() then
                    self:Print("equip-in-progress");
                    return;
                end

                local ok, reason = Inventory:Swap(13, 14);

                if ok then
                    self.tooltip:Hide();
                    self.menu:Close();
                    self.queue:Clear();
                else
                    self:Print(reason);
                end
            end
        end);

        button:SetScript("OnEnter", function(b)
            if not self.active or self.dragging then return end;

            if not IsShiftKeyDown() then
                self:OpenFlyout(b);
            else
                self.menu:Close();
            end

            self.tooltip:Enter(b, function(view)
                view:SetInventoryItem("player", b.slot);

                local pending = self.queue:GetPending(b.slot);

                if pending then
                    view:AddLine(
                        "Queued: " .. (pending.link or "Trinket"),
                        1, 0.8, 0, true
                    );
                end
            end);
        end);

        button:SetScript("OnLeave", function(b)
            self.tooltip:Leave(b);
        end);

        button:RegisterForDrag("LeftButton");

        button:SetScript("OnDragStart", function()
            if self.active
                and IsShiftKeyDown()
                and not InCombatLockdown()
            then
                self.tooltip:Hide();
                self.menu:Close();

                self.dragging = true;

                frame:StartMoving();
            end
        end);

        button:SetScript("OnDragStop", function()
            self:FinishDrag();
        end);

        self.slots[slot] = button;
    end
end

function Addon:GetTrinkets()
    local items = Inventory:Query(function(item)
        return item.equipLocation == "INVTYPE_TRINKET";
    end);

    table.sort(items, function(a, b)
        if a.id ~= b.id then
            return a.id < b.id;
        end

        return (a.guid or "") < (b.guid or "");
    end);

    return items;
end

function Addon:OpenFlyout(button)
    self.menu:Open(button, self:GetTrinkets(), {
        key = function(item)
            return item.guid or item.link or item.id;
        end,

        icon = function(item)
            return item.icon;
        end,

        cooldown = function(item)
            return Inventory:GetCooldown(item);
        end,

        marker = function(item, anchor)
            local pending = self.queue:GetPending(anchor.slot);

            if pending and item.guid == pending.guid then
                return QUEUED_ICON;
            end
        end,

        tooltip = function(tooltip, item)
            local current = Inventory:FindByGUID(item.guid);

            if current then
                tooltip:SetBagItem(
                    current.bag, current.slot
                );

            elseif item.link then
                tooltip:SetHyperlink(item.link);
            end
        end,

        select = function(item, anchor)
            local pending = self.queue:GetPending(anchor.slot);

            if pending and pending.guid == item.guid then
                self.queue:Cancel(anchor.slot);
                return;
            end

            local ok, reason = self.queue:Equip(
                item, anchor.slot
            );

            if not ok then
                self:Print(reason);
            end
        end
    });
end

function Addon:Refresh()
    if not self.slots or not self.active then return end

    for slot, button in pairs(self.slots) do
        button:GetNormalTexture():SetTexture(
            GetInventoryItemTexture("player", slot)
                or button.emptyTexture
        );

        if not InCombatLockdown() then
            local action = GetInventoryItemID("player", slot)
                and "item"
                or nil;

            if button:GetAttribute("*type1") ~= action then
                button:SetAttribute("*type1", action);
            end
        end
    end

    if self.menu:GetAnchor() then
        self.menu:Update(self:GetTrinkets());
    end

    if not self.menu:GetAnchor() then
        self.tooltip:Refresh();
    end

    self:RefreshVisuals();
end

function Addon:RefreshVisuals()
    if not self.slots or not self.active or not self.queue then
        return;
    end

    for slot, button in pairs(self.slots) do
        Flyout:UpdateCooldown(
            button.cooldown,
            Inventory:GetEquippedCooldown(slot)
        );

        button.marker:SetTexture(
            self.queue:GetPending(slot)
                and QUEUED_ICON
                or nil
        );
    end

    self.menu:RefreshVisuals();
end

function Addon:ApplyLayout()
    if not self.frame or InCombatLockdown() then return end;

    local profile = assert(self.db.profile, "That should not happen... ever... Be a hero and tell the author.");

    local direction = directions[profile.direction]
        and profile.direction
        or "RIGHT";

    local vertical = direction == "RIGHT"
        or direction == "LEFT";

    self.menu:SetDirection(direction);

    self.frame:SetSize(
        vertical and SIZE or SIZE * 2 + GAP,
        vertical and SIZE * 2 + GAP or SIZE
    );

    for slot, button in pairs(self.slots) do
        local offset = (slot - 13) * (SIZE + GAP);

        button:ClearAllPoints();

        button:SetPoint(
            "TOPLEFT",
            self.frame,
            "TOPLEFT",
            vertical and 0 or offset,
            vertical and -offset or 0
        );
    end

    self.frame:ClearAllPoints();

    self.frame:SetPoint(
        "CENTER",
        UIParent,
        "CENTER",
        profile.x,
        profile.y
    );
end

function Addon:RotateLayout()
    if InCombatLockdown() then return end

    self.db.profile.direction =
        directions[self.db.profile.direction] or "RIGHT";

    self:ApplyLayout();
end

function Addon:FinishDrag()
    if not self.dragging then return end

    self.dragging = false;

    self.frame:StopMovingOrSizing();

    local x, y = self.frame:GetCenter();
    local centerX, centerY = UIParent:GetCenter();

    self.db.profile.x = x - centerX;
    self.db.profile.y = y - centerY;

    self:ApplyLayout();
end

function Addon:ResetPosition()
    if InCombatLockdown() then
        self:Print("combat");
        return;
    end

    self.db.profile.x = defaults.profile.x;
    self.db.profile.y = defaults.profile.y;

    self:ApplyLayout();
end
