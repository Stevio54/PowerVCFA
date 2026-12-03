"""The object table for the PowerVCFA code generator (see generate.py).

One entry per API object. Keys:
  key      the collection path, with {} for each path parameter before it, e.g. /iaas/api/block-devices
           or /iaas/api/block-devices/{}/snapshots for an object that lives under another object
  cls      the class name, without the VCFA prefix
  noun     the cmdlet noun, without the VCFA prefix (defaults to cls)
  merge    other collection keys whose item operations belong to the same object (e.g. the admin
           view of catalog items)
  ops      per-operation overrides, keyed 'METHOD /rest' (rest = the path after the item id, '' for
           the item itself, or 'METHOD *' for the collection). Values: dict with
             method  the class method name (None = no method)
             verb    the cmdlet verb, noun  the cmdlet noun (without VCFA); cmdlet=False = no cmdlet
             args    positional method arguments mapped to query parameters, e.g. ['capacityInGB']
  skip     operations to leave out, as 'METHOD /full/path' (they are listed in the report)
  extra    raw PowerShell members added to the class (for behaviour the spec cannot describe)
  nocmd    cmdlet verbs not to generate for this object (e.g. {'New'} when an inherited PowervRA
           command with richer parameters is kept)
  name_by  the property shown as the object's name when the API has no 'name' field

Objects not listed here are not generated. The generator reports every spec operation that no
class or command covers, so the table can be checked against the specs.
"""

# --- Objects with hand-written classes (src/Classes/0*-3*.ps1). The generator does not touch them,
# --- but counts their operations as covered when it reports.
HANDWRITTEN = [
    '/iaas/api/machines', '/iaas/api/machines/{}/disks', '/iaas/api/machines/{}/network-interfaces',
    '/iaas/api/machines/{}/snapshots', '/iaas/api/machines/{}/operations/revert', '/iaas/api/projects',
    '/iaas/api/request-tracker', '/project-service/api/projects', '/deployment/api/deployments',
    '/deployment/api/deployments/{}/actions', '/deployment/api/deployments/{}/resources',
    '/deployment/api/deployments/{}/resources/{}/actions', '/deployment/api/requests',
    '/deployment/api/requests/{}/events', '/deployment/api/resources', '/deployment/api/projects',
    '/deployment/api/deployments/names',
]

# --- Collections that are lookups for forms and policy editors, metrics or UI filters, not objects
NOT_OBJECTS_PREFIXES = [
    '/approval/api/policy/data/', '/deploymentlimit/api/policy/data/', '/aggregator/api/metrics',
    '/deployment/api/deployments/filters', '/deployment/api/resources/filters',
    '/csp/gateway/am/api/loggedin/', '/csp/gateway/am/api/v2/', '/csp/gateway/am/api/v3/',
    '/csp/gateway/slc/', '/cmx/api/resources/supervisor-clusters/endpoint',
    '/cmx/api/resources/k8s/clusters/assign', '/cmx/api/projects', '/iaas/api/naming/projectId',
    '/iaas/api/integrations-ipam/package-import', '/iaas/api/cloud-accounts/region-enumeration',
    '/form-service/api/forms/provider', '/userprofile/api/branding/byservice', '/userprofile/api/branding/byuser',
    '/workitem/api/workitems/deployment', '/content/api/vcf', '/iaas/api/certificates',
    '/cmx/api/resources/vcenter/endpoints', '/cmx/api/resources/vsphere/endpoints',
    '/cmx/api/resources/installers', '/form-service/api/deployment/resource-types',
]

O = []
def obj(key, cls, noun=None, **kw):
    O.append(dict(key=key, cls=cls, noun=noun or cls, **kw))

# ------------------------------------------------------------------------------------------- iaas
obj('/iaas/api/block-devices', 'BlockDevice', ops={
    'POST ': dict(method='Resize', verb='Resize', args=['capacityInGB']),
    'POST /operations/snapshots': dict(method='NewSnapshot', verb='New', noun='BlockDeviceSnapshot'),
    'POST /operations/promote': dict(method='Promote', verb='Invoke', noun='BlockDevicePromotion'),
    'POST /operations/revert': dict(method='RevertToSnapshot', verb='Restore', noun='BlockDeviceSnapshot', args=['id'],
                                    arg_names={'id': 'snapshotId'}),
})
obj('/iaas/api/block-devices/{}/snapshots', 'BlockDeviceSnapshot')
obj('/iaas/api/cloud-accounts', 'CloudAccount', ops={
    'POST /private-image-enumeration': dict(method='EnumeratePrivateImages', verb='Start', noun='CloudAccountImageEnumeration'),
})
for suffix, name, keep_new, images in [('avilb', 'AviLb', False, False), ('aws', 'Aws', False, True), ('azure', 'Azure', True, True),
                                       ('gcp', 'Gcp', True, True), ('nsx-t', 'NsxT', False, False), ('nsx-v', 'NsxV', False, False),
                                       ('vcf', 'Vcf', False, True), ('vmc', 'Vmc', False, True), ('vsphere', 'vSphere', True, True)]:
    obj(f'/iaas/api/cloud-accounts-{suffix}', f'CloudAccount{name}', nocmd={'New'} if keep_new else set(), ops={
        'POST /private-image-enumeration': dict(method='EnumeratePrivateImages', verb='Start', noun=f'CloudAccount{name}ImageEnumeration'),
    } if images else {})
obj('/iaas/api/compute-gateways', 'ComputeGateway')
obj('/iaas/api/compute-nats', 'ComputeNat', ops={
    'POST /operations/reconfigure': dict(method='Reconfigure', verb='Set', noun='ComputeNatRule'),
})
obj('/iaas/api/configuration-properties', 'ConfigurationProperty', name_by='key')
obj('/iaas/api/data-collectors', 'DataCollector')
obj('/iaas/api/deployments', 'IaasDeployment')
obj('/iaas/api/external-ip-blocks', 'ExternalIPBlock')
obj('/iaas/api/external-network-ip-ranges', 'ExternalNetworkIPRange', nocmd={'Set'})
obj('/iaas/api/fabric-azure-storage-accounts', 'FabricAzureStorageAccount')
obj('/iaas/api/fabric-computes', 'FabricCompute')
obj('/iaas/api/fabric-images', 'FabricImage')
obj('/iaas/api/fabric-networks', 'FabricNetwork', ops={
    'GET /network-ip-ranges': dict(method='GetNetworkIPRanges', verb='Get', noun='FabricNetworkIPRange'),
})
obj('/iaas/api/fabric-networks-vsphere', 'FabricNetworkvSphere', noun='vSphereFabricNetwork', nocmd={'Set'}, ops={
    'GET /network-ip-ranges': dict(method='GetNetworkIPRanges', verb='Get', noun='vSphereFabricNetworkIPRange'),
})
obj('/iaas/api/fabric-vsphere-datastores', 'FabricvSphereDatastore', noun='vSphereFabricDatastore')
obj('/iaas/api/fabric-vsphere-storage-policies', 'FabricvSphereStoragePolicy', noun='vSphereFabricStoragePolicy')
obj('/iaas/api/flavor-profiles', 'FlavorProfile')
obj('/iaas/api/image-profiles', 'ImageProfile')
obj('/iaas/api/integrations', 'Integration')
obj('/iaas/api/load-balancers', 'LoadBalancer', ops={
    'POST /operations/scale': dict(method='Scale', verb='Set', noun='LoadBalancerScale'),
    'POST /operations/delete': dict(method='DeleteOperation', cmdlet=False),
})
obj('/iaas/api/load-balancers/{}/network-interfaces', 'LoadBalancerNetworkInterface')
obj('/iaas/api/naming', 'CustomNaming')
obj('/iaas/api/network-domains', 'NetworkDomain')
obj('/iaas/api/network-ip-ranges', 'NetworkIPRange', ops={
    'GET /ip-addresses': dict(method='GetIPAddresses', verb='Get', noun='NetworkIPAddress'),
    'POST /ip-addresses/allocate': dict(method='AllocateIPAddresses', verb='Request', noun='NetworkIPAddress'),
    'POST /ip-addresses/release': dict(method='ReleaseIPAddresses', verb='Remove', noun='NetworkIPAddressAllocation'),
    'POST /unregistered-ip-addresses/release': dict(method='ReleaseUnregisteredIPAddresses', verb='Remove', noun='NetworkIPRangeUnregisteredIPAddress'),
})
obj('/iaas/api/network-ip-ranges/{}/ip-addresses', 'NetworkIPAddress', nocmd={'Get'})
obj('/iaas/api/network-profiles', 'NetworkProfile', nocmd={'New'})
obj('/iaas/api/networks', 'Network', ops={
    'GET /network-ip-ranges': dict(method='GetNetworkIPRanges', verb='Get', noun='NetworkNetworkIPRange'),
})
obj('/iaas/api/regions', 'Region')
obj('/iaas/api/security-groups', 'SecurityGroup', ops={
    'POST /operations/reconfigure': dict(method='Reconfigure', verb='Set', noun='SecurityGroupRule'),
})
obj('/iaas/api/storage-profiles', 'StorageProfile', ops={
    'GET /storage-profile-associations': dict(method='GetAssociations', verb='Get', noun='StorageProfileAssociation'),
    'PATCH /storage-profile-associations': dict(method='SetAssociations', verb='Set', noun='StorageProfileAssociation'),
})
for suffix, name in [('aws', 'Aws'), ('azure', 'Azure'), ('gcp', 'Gcp'), ('vsphere', 'vSphere')]:
    obj(f'/iaas/api/storage-profiles-{suffix}', f'StorageProfile{name}')
obj('/iaas/api/tags', 'Tag', name_by='key')
obj('/iaas/api/zones', 'CloudZone', ops={
    'GET /computes': dict(method='GetComputes', verb='Get', noun='CloudZoneCompute'),
})

# -------------------------------------------------------------------------- deployment and catalog
obj('/catalog/api/items', 'CatalogItem', merge=['/catalog/api/admin/items'], ops={
    'POST /request': dict(method='Request', verb='Request', noun='CatalogItem'),
    'POST /upfront-prices': dict(method='RequestUpfrontPrice', verb='Request', noun='CatalogItemUpfrontPrice'),
    'GET /versions': dict(method='GetVersions', verb='Get', noun='CatalogItemVersion'),
    'PATCH ': dict(method='Update', verb='Set'),
})
obj('/catalog/api/items/{}/versions', 'CatalogItemVersion', nocmd={'Get'},
    merge=['/catalog/api/admin/items/{}/versions'], ops={'PATCH ': dict(method='Update', verb='Set')})
obj('/catalog/api/items/{}/upfront-prices', 'CatalogItemUpfrontPrice', nocmd={'Get'})
obj('/catalog/api/items/{}/data', 'CatalogItemData', nocmd={'Get'})
obj('/catalog/api/admin/entitlements', 'CatalogEntitlement')
obj('/catalog/api/admin/sources', 'CatalogSource')
obj('/catalog/api/types', 'CatalogType')
obj('/deployment/api/resource-types', 'DeploymentResourceType')
obj('/icon/api/icons', 'Icon')
obj('/notification/api/scenario-configs', 'NotificationScenarioConfig', name_by='scenarioName')
obj('/notification/api/scenarios', 'NotificationScenario')
obj('/policy/api/policies', 'Policy')
obj('/policy/api/policyDecisions', 'PolicyDecision')
obj('/policy/api/policyTypes', 'PolicyType')
obj('/price/api/private/pricing-cards', 'PricingCard')
obj('/price/api/private/pricing-card-assignments', 'PricingCardAssignment', name_by='entityName')

# ----------------------------------------------------------------------------- templates and forms
obj('/blueprint/api/blueprints', 'Blueprint', ops={
    'GET /inputs-schema': dict(method='GetInputsSchema', verb='Get', noun='BlueprintInputSchema'),
})
obj('/blueprint/api/blueprints/{}/versions', 'BlueprintVersion', name_by='version', ops={
    'POST /actions/release': dict(method='Release', verb='Publish', noun='BlueprintVersion'),
    'POST /actions/unrelease': dict(method='Unrelease', verb='Unpublish', noun='BlueprintVersion'),
    'GET /inputs-schema': dict(method='GetInputsSchema', cmdlet=False),
    'POST /actions/restore': dict(method='Restore', verb='Restore', noun='BlueprintVersion'),
})
obj('/blueprint/api/blueprint-requests', 'BlueprintRequest', ops={
    'POST /actions/cancel': dict(method='Cancel', verb='Stop', noun='BlueprintRequest'),
    'GET /resources-plan': dict(method='GetResourcesPlan', verb='Get', noun='BlueprintRequestResourcePlan'),
})
obj('/blueprint/api/blueprint-integrations/terraform/versions', 'TerraformVersion', name_by='version')
obj('/blueprint/api/resource-types', 'BlueprintResourceType')
obj('/properties/api/property-groups', 'PropertyGroup')
obj('/form-service/api/forms', 'CustomForm')
obj('/form-service/api/forms/versions', 'CustomFormVersion')
obj('/form-service/api/custom/resource-types', 'CustomResourceType', name_by='displayName')
obj('/form-service/api/custom/resource-types/{}/resource-actions', 'CustomResourceTypeAction', nocmd={'Get'})
obj('/form-service/api/custom/resource-actions', 'CustomResourceAction', name_by='displayName')

# ----------------------------------------------------------------------------------- extensibility
obj('/abx/api/resources/actions', 'AbxAction', ops={
    'PUT /release': dict(method='Release', verb='Publish', noun='AbxAction'),
    'DELETE /release': dict(method='Unrelease', verb='Unpublish', noun='AbxAction'),
    'POST /action-runs': dict(method='Run', verb='Invoke', noun='AbxAction'),
    'GET /action-runs': dict(method='GetRuns', verb='Get', noun='AbxActionRunHistory'),
    'GET /flows': dict(method='GetFlows', verb='Get', noun='AbxActionFlow'),
    'GET /versions': dict(method='GetVersions', verb='Get', noun='AbxActionVersion'),
    'POST /versions': dict(method='NewVersion', verb='New', noun='AbxActionVersion'),
    'DELETE *': dict(method=None, cmdlet=False),
})
obj('/abx/api/resources/actions/{}/versions', 'AbxActionVersion', nocmd={'Get', 'New'}, ops={
    'PUT /restore': dict(method='Restore', verb='Restore', noun='AbxActionVersion'),
})
obj('/abx/api/resources/action-runs', 'AbxActionRun', ops={
    'PATCH /cancel': dict(method='Cancel', verb='Stop', noun='AbxActionRun'),
    'DELETE *': dict(method=None, cmdlet=False),
})
obj('/abx/api/resources/action-secrets', 'AbxSecret')
obj('/abx/api/resources/action-templates', 'AbxActionTemplate')
obj('/abx/api/provisioning/endpoints', 'AbxEndpoint')

# ------------------------------------------------------------------------------------- governance
obj('/approval/api/approvals', 'Approval', name_by='itemName', extra='''
    # --- Approve, reject or cancel the approval request (POST /approval/api/approvals/action)
    [psobject] Approve() { return $this.Act('APPROVE', $null, $false) }
    [psobject] Approve([string]$Comment) { return $this.Act('APPROVE', $Comment, $false) }
    [psobject] Approve([string]$Comment, [bool]$FullApproval) { return $this.Act('APPROVE', $Comment, $FullApproval) }
    [psobject] Reject([string]$Comment) { return $this.Act('REJECT', $Comment, $false) }
    [psobject] Cancel([string]$Comment) { return $this.Act('CANCEL', $Comment, $false) }

    hidden [psobject] Act([string]$Action, [string]$Comment, [bool]$FullApproval) {
        $Body = @{ itemId = $this.Id; action = $Action }
        if ($Comment) { $Body['comment'] = $Comment }
        if ($FullApproval) { $Body['fullApproval'] = $true }
        return $this.Connection.Request('POST', '/approval/api/approvals/action', $null, $Body)
    }
''')
obj('/workitem/api/workitems', 'WorkItem', ops={
    'POST /reject': dict(method='Reject', verb='Deny', noun='WorkItem'),
    'POST /answer': dict(method='Answer', verb='Approve', noun='WorkItem'),
}, skip=['GET /workitem/api/workitems/{deploymentId}/{requestId}'])

# ------------------------------------------------------------------------------------- kubernetes
obj('/cmx/api/resources/cluster-plans', 'K8sClusterPlan')
obj('/cmx/api/resources/k8s-zones', 'K8sZone', ops={
    'PUT /projects': dict(method='SetProjects', verb='Set', noun='K8sZoneProject'),
})
obj('/cmx/api/resources/k8s/clusters', 'K8sCluster', ops={
    'DELETE /destroy': dict(method='Destroy', verb='Remove', noun='K8sClusterResource'),
    'GET /kube-config': dict(method='GetKubeConfig', verb='Get', noun='K8sClusterKubeConfig'),
    'GET /nodes': dict(method='GetNodes', verb='Get', noun='K8sClusterNode'),
})
obj('/cmx/api/resources/k8s/namespaces', 'K8sNamespace', ops={
    'GET /kube-config': dict(method='GetKubeConfig', verb='Get', noun='K8sNamespaceKubeConfig'),
})
obj('/cmx/api/resources/limit-ranges', 'K8sLimitRange')
obj('/cmx/api/resources/resource-quotas', 'K8sResourceQuota')
obj('/cmx/api/resources/pks/endpoints', 'PksEndpoint')
obj('/cmx/api/resources/pks/endpoints/{}/clusters', 'PksCluster')
obj('/cmx/api/resources/supervisor-clusters', 'SupervisorCluster')
obj('/cmx/api/resources/supervisor-namespaces', 'SupervisorNamespace')
obj('/cmx/api/resources/supervisor-namespaces/{}/principals', 'SupervisorNamespacePrincipal', nocmd={'Get'})
obj('/cmx/api/resources/tmc/endpoints', 'TmcEndpoint')

# --------------------------------------------------------------------------------------- content
obj('/content/api/sources', 'ContentSource')
obj('/content/api/sourcecontrol/sync-requests', 'ContentSyncRequest')

# ----------------------------------------------------------------------------- identity and other
obj('/csp/gateway/am/api/orgs', 'Organization', ops={
    'DELETE /oauth-apps': dict(method='RemoveOAuthApps', verb='Remove', noun='OrganizationOAuthApp'),
    'DELETE /groups': dict(method='RemoveGroups', verb='Remove', noun='OrganizationGroup'),
    'GET /groups-search': dict(method='FindGroups', verb='Find', noun='OrganizationGroup'),
    'GET /users/search': dict(method='FindUsers', verb='Find', noun='OrganizationUser'),
    'GET /sub-orgs': dict(method='GetSubOrganizations', verb='Get', noun='SubOrganization'),
})
obj('/csp/gateway/am/api/orgs/{}/groups', 'OrganizationGroup', nocmd={'Get'})
obj('/csp/gateway/am/api/orgs/{}/oauth-apps', 'OAuthApp')
obj('/csp/gateway/am/api/orgs/{}/roles', 'OrganizationRole', nocmd={'Get'})
obj('/csp/gateway/am/api/users', 'User', name_by='username')
obj('/csp/gateway/am/api/users/{}/orgs', 'UserOrganization', nocmd={'Get'})
obj('/userprofile/api/branding', 'Branding')
obj('/migration/api/quickstart/workflows', 'QuickstartWorkflow')
obj('/relocation/onboarding/plan', 'OnboardingPlan', nocmd={'New'})
obj('/relocation/onboarding/deployment', 'OnboardingDeployment', nocmd={'New'})
obj('/relocation/onboarding/resource', 'OnboardingResource', nocmd={'New'})
obj('/relocation/onboarding/blueprint', 'OnboardingBlueprint')
obj('/relocation/api/wo/execute-plan', 'OnboardingPlanExecution', nocmd={'Get', 'New'})

OBJECTS = O

# --- Operations that are not on an object but are worth a command of their own:
# --- 'METHOD /path': (verb, noun). Path parameters become mandatory parameters.
LOOSE = {
    'POST /abx/api/resources/actions/import': ('Import', 'AbxAction'),
    'POST /abx/api/resources/actions/export': ('Export', 'AbxAction'),
    'POST /approval/api/approvals/action': ('Invoke', 'ApprovalAction'),
    'GET /workitem/api/workitems/{deploymentId}/{requestId}': ('Get', 'DeploymentRequestWorkItem'),
    'POST /blueprint/api/blueprint-validation': ('Test', 'Blueprint'),
    'POST /blueprint/api/blueprint-integrations/terraform/create-blueprint-mapping': ('New', 'TerraformBlueprintMapping'),
    'POST /blueprint/api/blueprint-integrations/terraform/create-blueprint-from-mapping': ('New', 'TerraformBlueprint'),
    'GET /blueprint/api/blueprint-integrations/terraform/get-configuration-sources': ('Get', 'TerraformConfigurationSource'),
    'GET /blueprint/api/blueprint-integrations/terraform/get-configuration-source-tree': ('Get', 'TerraformConfigurationSourceTree'),
    'GET /blueprint/api/blueprint-integrations/terraform/get-configuration-source-commits': ('Get', 'TerraformConfigurationSourceCommit'),
    'GET /price/api/private/pricing-card-assignments/strategy': ('Get', 'PricingCardAssignmentStrategy'),
    'POST /price/api/private/pricing-card-assignments/strategy': ('New', 'PricingCardAssignmentStrategy'),
    'PATCH /price/api/private/pricing-card-assignments/strategy': ('Set', 'PricingCardAssignmentStrategy'),
    'POST /price/api/cloudhealth/perspective-sync': ('Sync', 'CloudHealthPerspective'),
    'GET /notification/api/scenario-branding': ('Get', 'NotificationBranding'),
    'POST /notification/api/scenario-branding': ('Set', 'NotificationBranding'),
    'DELETE /notification/api/scenario-branding': ('Remove', 'NotificationBranding'),
    'GET /policy/api/policies/limit-usage': ('Get', 'PolicyLimitUsage'),
    'GET /catalog/api/admin/sources/limit-usage': ('Get', 'CatalogSourceLimitUsage'),
    'GET /deployment/api/billing-metrics': ('Get', 'BillingMetric'),
    'PUT /cmx/api/resources/k8s/clusters/validate': ('Test', 'K8sCluster'),
    'GET /cmx/api/resources/tags': ('Get', 'K8sCapabilityTag'),
    'GET /cmx/api/resources/tmc/endpoints/tanzu-cli-binaries': ('Get', 'TmcCliBinary'),
    'POST /content/api/sourcecontrol/sync-all-requests': ('Sync', 'ContentSource'),
    'GET /content/api/sourcecontrol/sync-history': ('Get', 'ContentSyncHistory'),
    'GET /form-service/api/forms/search': ('Find', 'CustomForm'),
    'GET /form-service/api/forms/fetchBySourceAndType': ('Get', 'CustomFormBySource'),
    'DELETE /form-service/api/forms/deleteBySourceAndType': ('Remove', 'CustomFormBySource'),
    'POST /iaas/api/tags/tags-usage': ('Get', 'TagUsage'),
    'POST /iaas/api/cloud-accounts-vsphere/region-enumeration': ('Find', 'CloudAccountvSphereRegion'),
    'POST /iaas/api/cloud-accounts-vmc/region-enumeration': ('Find', 'CloudAccountVmcRegion'),
    'POST /iaas/api/cloud-accounts-vcf/region-enumeration': ('Find', 'CloudAccountVcfRegion'),
    'POST /iaas/api/cloud-accounts-gcp/region-enumeration': ('Find', 'CloudAccountGcpRegion'),
    'POST /iaas/api/cloud-accounts-azure/region-enumeration': ('Find', 'CloudAccountAzureRegion'),
    'POST /iaas/api/cloud-accounts-aws/region-enumeration': ('Find', 'CloudAccountAwsRegion'),
    'GET /iaas/api/request-graph': ('Get', 'RequestGraph'),
    'GET /iaas/api/images': ('Get', 'Image'),
    'GET /iaas/api/folders': ('Get', 'Folder'),
    'GET /iaas/api/flavors': ('Get', 'Flavor'),
    'GET /iaas/api/fabric-flavors': ('Get', 'FabricFlavor'),
    'GET /iaas/api/fabric-azure-disk-encryption-sets': ('Get', 'FabricAzureDiskEncryptionSet'),
    'GET /iaas/api/fabric-aws-volume-types': ('Get', 'FabricAwsVolumeType'),
    'GET /iaas/api/event-logs': ('Get', 'EventLog'),
    'GET /csp/gateway/am/api/userinfo': ('Get', 'UserInfo'),
    'GET /csp/gateway/am/api/groups/search': ('Find', 'Group'),
    'POST /relocation/onboarding/task/create-deployment': ('Invoke', 'OnboardingDeploymentTask'),
    'POST /relocation/onboarding/task/create-deployment-bulk': ('Invoke', 'OnboardingDeploymentBulkTask'),
    'POST /relocation/api/wo/query-unmanaged-machine': ('Find', 'UnmanagedMachine'),
}

# --- Operations deliberately left without a command, and why (shown in docs/generated-objects.md)
EXCLUDED = {
    'service information (about, health, upgrade state)': [
        '/approval/api/about', '/blueprint/api/about', '/catalog/api/about', '/content/api/about', '/iaas/api/about',
        '/project-service/api/about', '/relocation/about', '/migration/health/', '/admin/api/upgrade',
    ],
    'sign-in and tokens (Connect-VCFAServer and Disconnect-VCFAServer handle these)': [
        '/core/authn/logout', '/access-token', '/iaas/api/login', '/csp/gateway/am/api/login', '/csp/gateway/am/api/auth/',
        '/oauth/check_id_token', '/.well-known/openid-configuration',
    ],
    'used by the VCF Automation UI to draw and validate request forms': [
        '/form-service/api/forms/renderer/', '/form-service/api/forms/designer/', '/form-service/api/custom/schema-generation',
        '/form-service/api/forms/fetchStatus', '/form-service/api/custom/resource-actions/binding-action',
        '/deploymentlimit/api/policy/resourceCriteria/schema', '/approval/api/approvals/userGroups',
        '/cmx/api/resources/cluster-plans/aggregation', '/userprofile/api/branding/count', '/content/api/sources/list',
    ],
    'internal to the services (called by other services, not by people)': [
        '/cmx/api/requests/blueprint/blueprint-provider-request', '/cmx/api/resources/tmc/endpoints/request-tracker',
    ],
    'TMC lookups made while adding an endpoint in the UI (the TmcEndpoint GetClustergroups() and GetWorkspaces() methods cover saved endpoints)': [
        '/cmx/api/resources/tmc/endpoints/clustergroups', '/cmx/api/resources/tmc/endpoints/workspaces',
    ],
}
