# ============================================================
#  Teams VoIP Admin Tool
# ============================================================

Clear-Host
Write-Host "============================================" -ForegroundColor Cyan
Write-Host "        Teams VoIP Admin Tool" -ForegroundColor Cyan
Write-Host "============================================`n" -ForegroundColor Cyan

# --- Collect all inputs up front ---
$identity = Read-Host "Enter UPN (e.g. username@domain.com)"
$number   = Read-Host "Enter phone number to assign (e.g. +12345678901)"

Write-Host "`nSelect region:"
Write-Host "  1. AMER  (O_VP_AMER)"
Write-Host "  2. APAC  (O_VP_APAC)"
$region = Read-Host "Choice (1 or 2)"
switch ($region) {
    '1' { $policy = "O_VP_AMER" }
    '2' { $policy = "O_VP_APAC" }
    default {
        Write-Host "`nInvalid region selection. Exiting." -ForegroundColor Red
        exit
    }
}

Write-Host "`n============================================" -ForegroundColor Cyan
Write-Host " Running provisioning for $identity" -ForegroundColor Cyan
Write-Host "============================================`n" -ForegroundColor Cyan

# --- Step 1: Connect to Microsoft Teams (skip if already connected) ---
Write-Host "[1/4] Checking Microsoft Teams connection..." -ForegroundColor Cyan
try {
    Get-CsTenant -ErrorAction Stop | Out-Null
    Write-Host "      Already connected to Microsoft Teams. Skipping." -ForegroundColor Yellow
} catch {
    Write-Host "      Not connected. Connecting to Microsoft Teams..." -ForegroundColor Cyan
    try {
        Connect-MicrosoftTeams | Out-Null
        Write-Host "      SUCCESS: Connected to Microsoft Teams." -ForegroundColor Green
    } catch {
        Write-Host "      ERROR: Could not connect to Microsoft Teams." -ForegroundColor Red
        Write-Host "      $_" -ForegroundColor Red
        exit
    }
}

# --- Step 2: Check if number is already assigned ---
Write-Host "`n[2/4] Checking if $number is already assigned..." -ForegroundColor Cyan
$existing = Get-CsOnlineUser -Filter "LineUri -eq '$number'" | Select-Object UserPrincipalName, LineUri

if ($existing) {
    Write-Host "      WARNING: $number is currently assigned to $($existing.UserPrincipalName)." -ForegroundColor Yellow
    $confirm = Read-Host "      Do you want to remove it and reassign to $identity? (Y/N)"
    if ($confirm -ne 'Y' -and $confirm -ne 'y') {
        Write-Host "`nProvisioning cancelled. No changes were made." -ForegroundColor Yellow
        exit
    }
    try {
        Remove-CsPhoneNumberAssignment -Identity $existing.UserPrincipalName -PhoneNumber $number -PhoneNumberType DirectRouting
        Write-Host "      SUCCESS: Removed $number from $($existing.UserPrincipalName)." -ForegroundColor Green
    } catch {
        Write-Host "      ERROR: Could not remove existing assignment." -ForegroundColor Red
        Write-Host "      $_" -ForegroundColor Red
        exit
    }
} else {
    Write-Host "      SUCCESS: Number is free, no existing assignment." -ForegroundColor Green
}

# --- Step 3: Assign number to user ---
Write-Host "`n[3/4] Assigning $number to $identity..." -ForegroundColor Cyan
try {
    Set-CsPhoneNumberAssignment -Identity $identity -PhoneNumber $number -PhoneNumberType DirectRouting
    Write-Host "      SUCCESS: $number assigned to $identity." -ForegroundColor Green
} catch {
    Write-Host "      ERROR: Could not assign number." -ForegroundColor Red
    Write-Host "      $_" -ForegroundColor Red
    exit
}

# --- Step 4: Grant voice routing policy ---
Write-Host "`n[4/4] Granting voice policy '$policy' to $identity..." -ForegroundColor Cyan
try {
    Grant-CsOnlineVoiceRoutingPolicy -Identity $identity -PolicyName $policy
    Write-Host "      SUCCESS: Policy '$policy' granted to $identity." -ForegroundColor Green
} catch {
    Write-Host "      ERROR: Could not grant voice routing policy." -ForegroundColor Red
    Write-Host "      $_" -ForegroundColor Red
    exit
}

Write-Host "`n============================================" -ForegroundColor Green
Write-Host " Provisioning complete!" -ForegroundColor Green
Write-Host "   User   : $identity" -ForegroundColor Green
Write-Host "   Number : $number" -ForegroundColor Green
Write-Host "   Policy : $policy" -ForegroundColor Green
Write-Host "============================================`n" -ForegroundColor Green
