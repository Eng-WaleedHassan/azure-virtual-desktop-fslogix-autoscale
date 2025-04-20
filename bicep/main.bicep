targetScope = 'resourceGroup'

@description('Azure region for AVD control plane and storage resources')
param location string = resourceGroup().location

@description('Environment prefix (e.g., prod, uat)')
param env string = 'prod'

@description('Host pool friendly name')
param hostPoolName string = 'vdpool-corp-${env}-01'

@description('Maximum concurrent user sessions per session host')
param maxSessionLimit int = 16

@description('Existing Subnet Resource ID for Azure Files Private Endpoint')
param storageSubnetId string

@description('Existing Log Analytics Workspace Resource ID for AVD Insights')
param logAnalyticsWorkspaceId string

@description('Time zone for Autoscale Scaling Plan')
param scalingTimeZone string = 'Egypt Standard Time'

var workspaceName = 'vdws-corp-${env}-01'
var appGroupName = 'vdag-corp-desktop-${env}-01'
var scalingPlanName = 'vdscale-corp-${env}-01'
var storageAccountName = toLower('stavdfslogix${env}${uniqueString(resourceGroup().id)}')

resource hostPool 'Microsoft.DesktopVirtualization/hostPools@2023-09-05' = {
  name: hostPoolName
  location: location
  properties: {
    hostPoolType: 'Pooled'
    loadBalancerType: 'DepthFirst'
    preferredAppGroupType: 'Desktop'
    maxSessionLimit: maxSessionLimit
    startVMOnConnect: true
    validationEnvironment: false
    customRdpProperty: 'audiocapturemode:i:1;camerastoredirect:s:*;drivestoredirect:s:;redirectclipboard:i:1;redirectprinters:i:0;usbdevicestoredirect:s:;use multimon:i:1;enablerdsaadauth:i:1;'
    agentUpdate: {
      type: 'Scheduled'
      useSessionHostLocalTime: false
      maintenanceWindowTimeZone: scalingTimeZone
      maintenanceWindows: [
        {
          dayOfWeek: 'Friday'
          hour: 2
        }
      ]
    }
  }
}

resource appGroup 'Microsoft.DesktopVirtualization/applicationGroups@2023-09-05' = {
  name: appGroupName
  location: location
  properties: {
    applicationGroupType: 'Desktop'
    hostPoolArmPath: hostPool.id
    friendlyName: 'Corporate Windows 11 Desktop'
    description: 'Standard Windows 11 Multi-Session Desktop for Corporate Users'
  }
}

resource workspace 'Microsoft.DesktopVirtualization/workspaces@2023-09-05' = {
  name: workspaceName
  location: location
  properties: {
    friendlyName: 'Corporate AVD Workspace (${toUpper(env)})'
    applicationGroupReferences: [
      appGroup.id
    ]
  }
}

resource scalingPlan 'Microsoft.DesktopVirtualization/scalingPlans@2023-09-05' = {
  name: scalingPlanName
  location: location
  properties: {
    friendlyName: 'Weekday Business Hours Autoscale'
    hostPoolType: 'Pooled'
    timeZone: scalingTimeZone
    exclusionTag: 'ExcludeFromAutoscale'
    hostPoolReferences: [
      {
        hostPoolArmPath: hostPool.id
        scalingPlanEnabled: true
      }
    ]
    schedules: [
      {
        name: 'Egypt-Workweek-Sun-Thu'
        daysOfWeek: [
          'Sunday'
          'Monday'
          'Tuesday'
          'Wednesday'
          'Thursday'
        ]
        rampUpStartTime: { hour: 7, minute: 30 }
        rampUpLoadBalancingAlgorithm: 'BreadthFirst'
        rampUpMinimumHostsPct: 30
        rampUpCapacityThresholdPct: 60
        peakStartTime: { hour: 9, minute: 0 }
        peakLoadBalancingAlgorithm: 'DepthFirst'
        rampDownStartTime: { hour: 17, minute: 30 }
        rampDownLoadBalancingAlgorithm: 'DepthFirst'
        rampDownMinimumHostsPct: 10
        rampDownCapacityThresholdPct: 85
        rampDownForceLogoffUsers: true
        rampDownWaitTimeMinutes: 30
        rampDownNotificationMessage: 'Your AVD session will log off in 30 minutes for scheduled off-peak scaling. Please save your work.'
        rampDownStopHostsWhen: 'ZeroActiveSessions'
        offPeakStartTime: { hour: 20, minute: 0 }
        offPeakLoadBalancingAlgorithm: 'DepthFirst'
      }
    ]
  }
}

resource fslogixStorage 'Microsoft.Storage/storageAccounts@2023-01-01' = {
  name: take(storageAccountName, 24)
  location: location
  kind: 'FileStorage'
  sku: {
    name: 'Premium_ZRS'
  }
  properties: {
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    publicNetworkAccess: 'Disabled'
    azureFilesIdentityBasedAuthentication: {
      directoryServiceOptions: 'AADKERB'
    }
    largeFileSharesState: 'Enabled'
  }
}

resource fileServices 'Microsoft.Storage/storageAccounts/fileServices@2023-01-01' = {
  parent: fslogixStorage
  name: 'default'
  properties: {
    protocolSettings: {
      smb: {
        versions: 'SMB3.1.1;'
        authenticationMethods: 'Kerberos;'
        kerberosTicketEncryption: 'AES-256;'
        channelEncryption: 'AES-256-GCM;'
        multichannel: {
          enabled: true
        }
      }
    }
  }
}

resource profileShare 'Microsoft.Storage/storageAccounts/fileServices/shares@2023-01-01' = {
  parent: fileServices
  name: 'fslogix-profiles'
  properties: {
    shareQuota: 2048
    enabledProtocols: 'SMB'
  }
}

resource storagePrivateEndpoint 'Microsoft.Network/privateEndpoints@2023-09-01' = {
  name: 'pe-fslogix-${env}-01'
  location: location
  properties: {
    subnet: {
      id: storageSubnetId
    }
    privateLinkServiceConnections: [
      {
        name: 'plsc-fslogix-file'
        properties: {
          privateLinkServiceId: fslogixStorage.id
          groupIds: [
            'file'
          ]
        }
      }
    ]
  }
}

resource hostPoolDiagnostics 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = {
  name: 'diag-avd-insights'
  scope: hostPool
  properties: {
    workspaceId: logAnalyticsWorkspaceId
    logs: [
      { category: 'Checkpoint', enabled: true }
      { category: 'Error', enabled: true }
      { category: 'Management', enabled: true }
      { category: 'Connection', enabled: true }
      { category: 'HostRegistration', enabled: true }
      { category: 'AgentHealthStatus', enabled: true }
      { category: 'NetworkData', enabled: true }
      { category: 'SessionHostManagement', enabled: true }
    ]
  }
}

output hostPoolId string = hostPool.id
output workspaceId string = workspace.id
output fslogixStorageName string = fslogixStorage.name
