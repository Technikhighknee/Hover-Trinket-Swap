local Addon = LibStub("AceAddon-3.0"):NewAddon(
    "HoverTrinketSwap",
    "AceEvent-3.0",
    "AceConsole-3.0"
);

local Flyout = LibStub("Technikhighknee-LibFlyout");
local Inventory = LibStub("Technikhighknee-LibInventory");

local SIZE, GAP = 36, 4;

local defaults = {
    profile = {
        x = -200,
        y = -100,
    }
};

function Addon:OnInitialize()
    self.db = LibStub("AceDB-3.0"):New(
        "HoverTrinketSwapDB", defaults, true
    );

    self:RegisterChatCommand("hovertrinketswap", "ResetPosition");
    self:RegisterChatCommand("hts", "ResetPosition");
end

function Addon:OnEnable()
    if not self.frame then
        self:CreateView();
    end

    self:ApplyPosition();
    self.frame:Show();
    self:Refresh();

    Inventory.RegisterCallback(
        self, "InventoryChanged", "Refresh"
    );

    self:RegisterEvent(
        "PLAYER_REGEN_DISABLED", "CloseFlyout"
    );
end

function Addon:OnDisable()
    Inventory.UnregisterCallback(self, "InventoryChanged");

    self:CloseFlyout();
    self.frame:Hide();
end

function Addon:CreateView()
    self.menu = Flyout:Create({
        size = SIZE,
        gap = GAP
    });

    self.slots = {};

    local frame = CreateFrame("Frame", nil, UIParent);

    frame:SetSize(SIZE, SIZE * 2 + GAP);
    frame:SetMovable(true);
    frame:SetClampedToScreen(true);

    self.frame = frame;

    for slot = 13, 14 do
        local button = CreateFrame("Button", nil, frame);

        button:SetSize(SIZE, SIZE);

        button:SetPoint(
            "TOPLEFT", frame, "TOPLEFT",
            0, -(slot - 13) * (SIZE + GAP)
        );

        button:SetHighlightTexture(
            "Interface\\Buttons\\ButtonHilight-Square"
        );

        button.slot = slot;

        button:SetScript("OnEnter", function(b)
            GameTooltip:SetOwner(b, "ANCHOR_TOP");
            GameTooltip:SetInventoryItem("player", b.slot);
            GameTooltip:Show();

            if not InCombatLockdown()
                and not IsShiftKeyDown()
                and not self.dragging
            then
                self:OpenFlyout(b);
            end
        end);

        button:SetScript("OnLeave", function(b) 
            if GameTooltip:IsOwned(b) then
                GameTooltip:Hide();
            end
        end);

        button:RegisterForDrag("LeftButton");

        button:SetScript("OnDragStart", function()
            if IsShiftKeyDown() and not InCombatLockdown() then
                self:CloseFlyout()

                self.dragging = true;

                frame:StartMoving();
            end
        end);

        button:SetScript("OnDragStop", function()
            if not self.dragging then return end;

            self.dragging = false;

            frame:StopMovingOrSizing();

            local x, y = frame:GetCenter();
            local centerX, centerY = UIParent:GetCenter();

            self.db.profile.x = x - centerX;
            self.db.profile.y = y - centerY;

            self:ApplyPosition();
        end);

        self.slots[slot] = button;
    end
end

function Addon:OpenFlyout(button)
    local items = Inventory:Query(function(item)
        return item.equipLocation == "INVTYPE_TRINKET"
    end);

    self.menu:Open(button, items, {
        icon = function(item)
            return item.icon;
        end,

        tooltip = function(tooltip, item)
            tooltip:SetBagItem(item.bag, item.slot);
        end,

        select = function(item, anchor)
            local ok, reason = Inventory:Equip(
                item, anchor.slot
            );

            if not ok then
                self:Print(reason);
            end
        end
    });
end

function Addon:CloseFlyout()
    if self.menu then
        self.menu:Close();
    end
end

function Addon:Refresh()
    self:CloseFlyout()

    for slot, button in pairs(self.slots) do
        local texture = GetInventoryItemTexture(
            "player", slot
        );

        button:SetNormalTexture(texture or 134400);
    end
end

function Addon:ApplyPosition()
    self.frame:ClearAllPoints();
    
    self.frame:SetPoint(
        "CENTER", UIParent, "CENTER",
        self.db.profile.x,
        self.db.profile.y
    );
end

function Addon:ResetPosition()
    self.db.profile.x = defaults.profile.x;
    self.db.profile.y = defaults.profile.y;

    self:CloseFlyout();
    self:ApplyPosition();
end
