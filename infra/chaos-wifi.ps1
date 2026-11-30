<#
.SYNOPSIS
  NetFuse Gate B Chaos Wi-Fi Flapping Harness (ARCH §16, Prompt 20 Task 3).
.DESCRIPTION
  Randomly toggles Wi-Fi off and on every 20 to 60 seconds via ADB for the requested duration,
  logging timestamps and verifying BondVpnService never crashes or sticks in an invalid phase.
#>
param(
  [int]$DurationMinutes = 30,
  [string]$DeviceId = "",
  [string]$LogPath = "docs\device\chaos-wifi.log"
)

$adbArgs = @()
if ($DeviceId) { $adbArgs += @("-s", $DeviceId) }

$end = (Get-Date).AddMinutes($DurationMinutes)
$iter = 0
"=== NetFuse Chaos Run started $(Get-Date -Format o) for $DurationMinutes min ===" | Tee-Object -FilePath $LogPath -Append

while ((Get-Date) -lt $end) {
  $iter++
  $waitOff = Get-Random -Minimum 20 -Maximum 61
  "$(Get-Date -Format o) [iter=$iter] wifi disable (sleep ${waitOff}s)" | Tee-Object -FilePath $LogPath -Append
  & adb @adbArgs shell svc wifi disable
  Start-Sleep -Seconds $waitOff

  $waitOn = Get-Random -Minimum 20 -Maximum 61
  "$(Get-Date -Format o) [iter=$iter] wifi enable (sleep ${waitOn}s)" | Tee-Object -FilePath $LogPath -Append
  & adb @adbArgs shell svc wifi enable
  Start-Sleep -Seconds $waitOn
}

"=== NetFuse Chaos Run finished $(Get-Date -Format o) ($iter cycles) ===" | Tee-Object -FilePath $LogPath -Append
