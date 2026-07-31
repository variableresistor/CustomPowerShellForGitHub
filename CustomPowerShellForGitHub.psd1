@{
# Script module or binary module file associated with this manifest.
RootModule = 'CustomPowerShellForGitHub'

# Version number of this module.
ModuleVersion = '1.0.0'

# ID used to uniquely identify this module
GUID = 'b2570014-e435-40d7-8d03-377a7a78c85d'

# Author of this module
Author = 'Neil White'

# Company or vendor of this module
CompanyName = 'Neil White'

# Copyright statement for this module
Copyright = '(c) 2025 Neil White. All rights reserved.'

# Description of the functionality provided by this module
Description = 'Custom implementations derived from the PowerShellForGithub module'

# Minimum version of the PowerShell engine required by this module
PowerShellVersion = '5.1.0'

# Modules that must be imported into the global environment prior to importing this module
RequiredModules = @("PowerShellForGithub")

# List of all files packaged with this module
FileList = @("CustomPowerShellForGitHub.psm1")

# Functions to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no functions to export.
FunctionsToExport = @(
    "Get-GitHubActionsVariable"
    "Set-GitHubActionsVariable"
    "Update-GitHubActionsVariable"
    "Remove-GitHubActionsVariable"
    "New-GitHubActionsVariable"
    "Find-GitHubActionsVariable"
    "Find-GitHubActionsCache"
    "Get-GitHubActionsCache"
    "Unpublish-GitHubActionsCache"
    "Find-GitHubCodeScanningAlert"
    "Get-GitHubCodeScanningAlert"
    "Find-GitHubActionsWorkflowRun"
    "Get-GitHubActionsWorkflowRun"
    "Remove-GitHubActionsWorkflowRun"
    "Stop-GitHubActionsWorkflowRun"
    "Find-GitHubSecretScan"
    "Update-GitHubSecretScan"
    "Get-GitHubSecretScan"
    "Get-GitHubSecretScanLocation"
    "Remove-GitHubSecretScan"
    "Resolve-GitHubSecretScan"
    "Publish-GitHubRelease"
)

# Cmdlets to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no cmdlets to export.
CmdletsToExport = @()

# Variables to export from this module
VariablesToExport = @()

# Aliases to export from this module, for best performance, do not use wildcards and do not delete the entry, use an empty array if there are no aliases to export.
AliasesToExport = @(
    "Add-GitHubActionsVariable"
    "Clear-GitHubActionsCache"
)

# Private data to pass to the module specified in RootModule/ModuleToProcess. This may also contain a PSData hashtable with additional module metadata used by PowerShell.
PrivateData = @{
    PSData = @{
        ExternalModuleDependencies = @("PowerShellForGithub")
        ReleaseNotes = "Initial publish"
    }
}
}

