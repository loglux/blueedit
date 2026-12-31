# Runs inside Windows Sandbox before each check (start.ps1): Smart App Control off in this throwaway Windows.
#
# A fresh Windows 11 starts Smart App Control in evaluation mode (VerifiedAndReputablePolicyState = 2), and there it
# blocked our unsigned installer on some runs and not on others ("An Application Control policy has blocked this
# file": 16 and 19 December 2026; 11 and 18 December it ran). The sandbox is thrown away after the check, so this
# changes nothing outside it (docs/ci.md, "Windows Sandbox"). The state before and after goes to C:\out\prepare.txt.
$ErrorActionPreference = 'Continue'
$key = 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Policy'
$before = (Get-ItemProperty $key -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
Set-ItemProperty $key -Name VerifiedAndReputablePolicyState -Value 0 -Type DWord
$refresh = & CiTool.exe --refresh 2>&1 | Out-String
$after = (Get-ItemProperty $key -ErrorAction SilentlyContinue).VerifiedAndReputablePolicyState
"Smart App Control (VerifiedAndReputablePolicyState): before $before, after $after`nCiTool --refresh: $($refresh.Trim())" |
    Set-Content C:\out\prepare.txt -Encoding utf8
