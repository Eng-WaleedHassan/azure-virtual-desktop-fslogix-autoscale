# AVD Cutover, Image Refresh & Autoscale SOP

## 1. Monthly Image Refresh Without User Disruption
1. Build and seal the updated Windows 11 Multi-Session image in Azure Compute Gallery (`vNext`).
2. Deploy new session hosts into the existing Host Pool (`vdpool-corp-prod-01`).
3. Place legacy session hosts into **Drain Mode** (`AllowNewSessions = false`):
   ```powershell
   Update-AzWvdSessionHost -ResourceGroupName rg-avd-prod-01 -HostPoolName vdpool-corp-prod-01 -Name "avd-sh-01.corp.local" -AllowNewSession:$false
   ```
4. Broadcast a 30-minute maintenance notice to remaining active sessions, then deallocate and remove legacy hosts after 0 active sessions.

## 2. FSLogix Troubleshooting Checklist
- Check `%ProgramData%\FSLogix\Logs\Profile\Profile-*.log` for `STATUS_ACCESS_DENIED` (missing Storage File Data SMB Share Contributor RBAC) or `ERROR_SHARING_VIOLATION` (stale VHDX handle on another host).
- Verify `klist` shows an `krbtgt` Azure AD Kerberos ticket when using Entra Kerberos auth.
- Confirm Private DNS zone `privatelink.file.core.windows.net` resolves to the Private Endpoint IP, never a public IP.
