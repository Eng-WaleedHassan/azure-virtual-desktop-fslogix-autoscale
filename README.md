# Azure Virtual Desktop (AVD) Enterprise Deployment — FSLogix & Autoscale

Production blueprint for deploying **Azure Virtual Desktop (AVD)** with pooled Windows 11 Multi-Session host pools, **FSLogix Profile Containers** backed by Azure Files Premium over Private Endpoints, **Autoscale Scaling Plans**, **MSIX App Attach**, and **AVD Insights** monitoring.

## Architecture Overview

![AVD Enterprise Architecture](docs/images/architecture.png)

## Deployment Workflow

![AVD Deployment Flow](docs/images/deployment-flow.png)

## Repository Contents

| Path | Description |
|---|---|
| `bicep/main.bicep` | Deploys Host Pool, Desktop Application Group, Workspace, Autoscale Scaling Plan, Azure Files Premium Storage Account, Private Endpoint, and Diagnostic Settings. |
| `bicep/parameters.prod.json` | Production parameter file for Egypt/UAE/Europe regional deployments. |
| `scripts/Prepare-AVDGoldenImage.ps1` | Golden image hardening, Virtual Desktop Optimization Tool (VDOT) tuning, FSLogix agent installation, Teams VDI WebRTC redirector, and Sysprep verification. |
| `scripts/Configure-FSLogixAndKerberos.ps1` | Configures Azure Files Entra Kerberos authentication, NTFS share permissions, and FSLogix Registry/GPO baseline with Cloud Cache. |
| `scripts/Manage-MSIXAppAttach.ps1` | Stages, registers, and validates MSIX App Attach packages on session hosts. |
| `kql/avd-insights-monitoring.kql` | KQL queries for session host density, FSLogix profile load times, RDP Shortpath UDP adoption, and failed connection diagnostics. |
| `runbooks/avd-cutover-and-scaling-sop.md` | Day-0 deployment checklist, drain-mode patching procedure, and peak-hour scaling validation. |

## Quick Start

```powershell
# 1. Deploy AVD control plane, scaling plan, and FSLogix storage
az deployment group create `
  --resource-group rg-avd-prod-01 `
  --template-file bicep/main.bicep `
  --parameters bicep/parameters.prod.json

# 2. Configure FSLogix registry & Kerberos permissions on session hosts
.\scripts\Configure-FSLogixAndKerberos.ps1 `
  -StorageAccountName "stavdfslogix01" `
  -ShareName "fslogix-profiles" `
  -AllowedGroupSid "S-1-5-21-0000000000-0000000000-0000000000-1105"
```


## Field Notes & Production Gotchas

- Enable `PreventLoginWithTempProfile=1` in FSLogix registry policy; silently logging users into temporary profiles masks Azure Files Private Endpoint DNS issues until users report lost desktop data.

## Real-World Enterprise Context (Saudi Arabia & Egypt)

Enterprise Azure Virtual Desktop (AVD) deployment providing secure remote Windows 11 multi-session workspaces for hybrid staff and contractors in Egypt & KSA with FSLogix profiles on Azure Files Premium, Autoscale, and MSIX App Attach.

## Prerequisites & Target Environment

| Requirement | Specification |
|---|---|
| **Licenses** | Microsoft 365 E3/E5 or Windows 11 Enterprise E3 + Azure Subscription |
| **Storage & AD** | Azure Files Premium (AD DS or Entra Kerberos joined) for FSLogix VHDX profiles |
| **Tooling** | Azure CLI, Bicep CLI, Az.DesktopVirtualization PowerShell module |
| **Ports** | TCP 443 outbound (Reverse Connect — zero inbound RDP 3389), TCP 445 (SMB to Private Endpoint) |

## Quick-Start Implementation Steps

1. **Clone & Review Parameters:**
   ```bash
   git clone https://github.com/Eng-WaleedHassan/azure-virtual-desktop-fslogix-autoscale.git
   cd azure-virtual-desktop-fslogix-autoscale
   ```
2. **Validate & Deploy Azure Infrastructure (Bicep):**
   ```bash
   az deployment group what-if --resource-group rg-prod-mena-01 --template-file bicep/main.bicep
   az deployment group create  --resource-group rg-prod-mena-01 --template-file bicep/main.bicep
   ```
3. **Run PowerShell Automation & Compliance Audits:**
   ```powershell
   .\scripts\Configure-FSLogixAndKerberos.ps1
   .\scripts\Manage-MSIXAppAttach.ps1
   .\scripts\Prepare-AVDGoldenImage.ps1
   ```
4. **Import Policies, Queries & Dashboards:**
   Import `kql/avd-insights-monitoring.kql`, `bicep/parameters.prod.json` into Microsoft Sentinel / Defender XDR / Entra ID / Intune / Grafana and validate in Report-Only / Audit mode before enforcement.

## Post-Deployment Verification Commands

```bash
az desktopvirtualization hostpool show --name <hp> --resource-group <rg>
Test user login via Windows App / RD Web and verify FSLogix VHDX creation on Azure Files
Confirm Autoscale scaling plan ramps down off-peak hosts (Thursday night – Saturday)
```

## KSA & Egypt Multi-Site Topology & IP Plan

![azure-virtual-desktop-fslogix-autoscale Topology](docs/images/topology-and-matrix.png)

## Enterprise IP Addressing & VLAN Allocation Plan (KSA & Egypt)

| Site / Segment | Subnet / CIDR | VLAN | Purpose & Security Zone |
|---|---|---|---|
| **Riyadh HQ — Core Servers & AD** | `10.10.10.0/24` | VLAN 10 | Domain Controllers, AD CS PKI, DNS/DHCP, Management |
| **Riyadh HQ — ERP & App Tier** | `10.10.20.0/24` | VLAN 20 | SQL Always On, VMware vCenter, ERP/SharePoint/RDS |
| **Riyadh HQ — Backup & Storage** | `10.10.30.0/24` | VLAN 30 | Veeam v12 Hardened Linux Immutable Repo, iSCSI/vSAN |
| **Cairo Operations / DR Site** | `10.20.10.0/24` | VLAN 10 | Cairo Local DC, Branch File Sync, Secondary Firewall |
| **Regional Branches (Jeddah/Dammam/Alex)** | `10.30.0.0/16` | VLAN 40 | Branch Users, POS/Kiosk, Branch Switching & Wi-Fi |
| **Azure UAE North Hub & Spokes** | `10.100.0.0/16` | Cloud VNet | GatewaySubnet, Azure Firewall, Private Endpoints, AVD |
| **Isolated OT / Medical IoT / Quarantine** | `10.90.0.0/24` | VLAN 90/999 | Zero-Trust Isolated Zone (No Direct Internet Egress) |


## Notion Workspace Integration

Import the bundled `notion/` folder (`notion/Notion-Project-Hub.md` + `notion/implementation-tasks.csv`) directly into **Notion** (*Settings → Import → Markdown & CSV*) for an interactive project hub and task board.

## Author, Services & Direct Contact

**Waleed Abdel Wanis Hassan Hassanin** — *Senior IT Infrastructure & Systems Engineer | Founder of ServaSpace*  
12+ years of hands-on enterprise experience across **Saudi Arabia (Riyadh — Council of Cooperative Societies, 2015–2024; Al Sabiqat Technical Consultant, 2024–Present)** and **Egypt (Cairo — Independent Senior Consultant & Founder of ServaSpace)**.

- **Personal CV & Portfolio Website:** [https://waleedhassan.servaspace.com](https://waleedhassan.servaspace.com) *(Official ATS Executive CV & PDF)*
- **Enterprise IT & Cloud Services:** [https://servaspace.com](https://servaspace.com)
- **WhatsApp (Primary):** [+20 103 7777 823](https://wa.me/201037777823)
- **WhatsApp (Secondary):** [+20 155 44 82 882](https://wa.me/201554482882)
- **LinkedIn:** [https://www.linkedin.com/in/Eng-WaleedHassan](https://www.linkedin.com/in/Eng-WaleedHassan)
- **GitHub:** [https://github.com/Eng-WaleedHassan](https://github.com/Eng-WaleedHassan)
- **Email:** [eng.waleedhassan12@gmail.com](mailto:eng.waleedhassan12@gmail.com)
- **Certifications:** Fortinet NSE 4 FortiOS (2026) | Microsoft SC-300, AZ-104, MD-102 (2026) | Cisco CCNP Enterprise | MCSE (Cloud, Productivity, SharePoint, Server) | MCSA | Veeam & VMware Enterprise Specialist
