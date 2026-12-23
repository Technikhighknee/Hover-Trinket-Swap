$ErrorActionPreference = "Stop";

$Cache = "$PSScriptRoot\.externals";
$Dist = "$PSScriptRoot\dist";
$Build = "$Dist\HoverTrinketSwap";

$Repositories = @{
    "Ace3" = "https://github.com/WoWUIDev/Ace3.git"
    "LibDataBroker-1.1" = "https://github.com/tekkub/libdatabroker-1-1.git"
    "Technikhighknee-LibFlyout" = "https://github.com/Technikhighknee/Technikhighknee-LibFlyout.git"
    "Technikhighknee-LibInventory" = "https://github.com/Technikhighknee/Technikhighknee-LibInventory.git"
};

$Libraries = @{
    "LibStub" = "Ace3\LibStub\LibStub.lua"
    "CallbackHandler-1.0" = "Ace3\CallbackHandler-1.0\CallbackHandler-1.0.lua"
    "AceAddon-3.0" = "Ace3\AceAddon-3.0\AceAddon-3.0.lua"
    "AceEvent-3.0" = "Ace3\AceEvent-3.0\AceEvent-3.0.lua"
    "AceConsole-3.0" = "Ace3\AceConsole-3.0\AceConsole-3.0.lua"
    "AceDB-3.0" = "Ace3\AceDB-3.0\AceDB-3.0.lua"
    "LibDataBroker-1.1" = "LibDataBroker-1.1\LibDataBroker-1.1.lua"
    "LibDBIcon-1.0" = "LibDBIcon-1.0\LibDBIcon-1.0.lua"

    "Technikhighknee-LibFlyout" = @(
        "Technikhighknee-LibFlyout\Core.lua"
        "Technikhighknee-LibFlyout\Visuals.lua"
        "Technikhighknee-LibFlyout\Tooltip.lua"
        "Technikhighknee-LibFlyout\Flyout.lua"
        "Technikhighknee-LibFlyout\LibFlyout.xml"
    )
    
    "Technikhighknee-LibInventory" = @(
        "Technikhighknee-LibInventory\Core.lua"
        "Technikhighknee-LibInventory\Inventory.lua"
        "Technikhighknee-LibInventory\Equipment.lua"
        "Technikhighknee-LibInventory\EquipQueue.lua"
        "Technikhighknee-LibInventory\LibInventory.xml"
    )
};

New-Item -ItemType Directory -Force -Path $Cache, $Dist | Out-Null;

foreach ($Repo in $Repositories.GetEnumerator()) {
    $Path = "$Cache\$($Repo.Key)";
    
    if (-not (Test-Path $Path)) {
        Write-Host "Cloning $($Repo.Key)...";
        git clone --depth 1 $Repo.Value $Path;
        
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to clone $($Repo.Key)";
        }
    } else {
        Write-Host "Updating $($Repo.Key)...";
        git -C $Path pull --ff-only;
        
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to update $($Repo.Key)";
        }
    }
}

Write-Host "Updating LibDBIcon-1.0...";

svn export --force `
"https://repos.wowace.com/wow/libdbicon-1-0/trunk/LibDBIcon-1.0" `
"$Cache\LibDBIcon-1.0";

if ($LASTEXITCODE -ne 0) {
    throw "Failed to update LibDBIcon-1.0";
}

try {
    New-Item -ItemType Directory -Force -Path $Build | Out-Null;
    
    Copy-Item "$PSScriptRoot\Icon.tga" $Build;
    Copy-Item "$PSScriptRoot\HoverTrinketSwap.lua" $Build;
    Copy-Item "$PSScriptRoot\HoverTrinketSwap.toc" $Build;
    
    foreach ($Lib in $Libraries.GetEnumerator()) {
        $Target = "$Build\Libs\$($Lib.Key)";
        
        New-Item -ItemType Directory -Force -Path $Target | Out-Null;
        
        foreach ($Source in @($Lib.Value)) {
            Copy-Item "$Cache\$Source" $Target;
        }
    }
    
    Compress-Archive `
    -Path $Build `
    -DestinationPath "$Dist\HoverTrinketSwap.zip" `
    -Force;
}

finally {
    if (Test-Path $Build) {
        Remove-Item $Build -Recurse -Force;
    }
}
