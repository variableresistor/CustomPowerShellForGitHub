[CmdletBinding()]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
    Justification = "These aren't system functions")]
param ()

$Module = Get-Module -Name PowerShellForGitHub -ListAvailable | Select-Object -First 1
Write-Verbose "Importing PowerShellForGithub private functions..."
$ScriptsToImport = "GitHubCore","UpdateCheck","Helpers","GitHubConfiguration","Telemetry"
Get-ChildItem -Path (Split-Path $Module.Path) | Where-Object -Property BaseName -In $ScriptsToImport | ForEach-Object -Process {
    . $_.FullName
}
Write-Verbose "Done importing private functions from PowerShellForGithub"

if (-not (Get-GitHubConfiguration -Name WebRequestTimeoutSec) -or -not (Get-GitHubConfiguration -Name DisableUpdateCheck))
{
    Set-GitHubConfiguration -WebRequestTimeoutSec 120 -DisableUpdateCheck
    Import-Module -Name PowerShellForGitHub -Force
}

if (-not (Get-GitHubConfiguration -Name DisableUpdateCheck))
{
    $jobNameToday = "Invoke-UpdateCheck-" + (Get-Date -format 'yyyyMMdd')
    if ($PSVersionTable.PSVersion -lt [version]"7.5.0")
    {
        Start-Job -Name $jobNameToday -ScriptBlock {} | Out-Null
    }
    else
    {
        Start-ThreadJob -Name $jobNameToday -ScriptBlock {} | Out-Null
    }
}
$Script:AcceptHeader = "application/vnd.github+json"

filter Get-GitHubActionsVariable
{
    <#
    .SYNOPSIS
    Gets a specific variable in a repository.
    .NOTES
    https://docs.github.com/en/rest/actions/variables?apiVersion=2022-11-28#get-a-repository-variable
    #>
    [CmdletBinding(DefaultParameterSetName="Url")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Url")]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        # Name of the variable
        [Parameter(Mandatory)]
        [string]$Name
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables/$Name"
        Method = 'Get'
        AcceptHeader = $AcceptHeader
    }
    # Here put it in a try block because it's a thrown exception rather than a write-error exception
    try
    {
        Write-Verbose "Retrieving variable '$Name' in repository '$($Elements.repositoryName)'"
        Invoke-GHRestMethod @params
    }
    catch
    {
        Write-Error -Exception $_.Exception
    }
}
filter Find-GitHubActionsVariable
{
    <#
    .SYNOPSIS
    Lists all repository variables.
    .NOTES
    https://docs.github.com/en/rest/actions/variables?apiVersion=2022-11-28#list-repository-variables
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [Alias("name")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [Alias("RepositoryUrl")]
        [uri]$Uri
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables"
        Method = 'Get'
        AcceptHeader = $AcceptHeader
    }
    Write-Verbose "Retrieving all variables in repository '$RepositoryName'"
    Invoke-GHRestMethod @params | Select-Object -ExpandProperty variables
}

filter Update-GitHubActionsVariable
{
    <#
    .SYNOPSIS
    Updates a repository variable that you can reference in a GitHub Actions workflow.
    .NOTES
    https://docs.github.com/en/rest/actions/variables?apiVersion=2022-11-28#update-a-repository-variable
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        # Name of the variable
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Name,

        # The new value
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Value
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables/$Name"
        Method = 'Patch'
        Body = [pscustomobject]@{
            name = $Name
            value = $Value
        } | ConvertTo-Json -Compress
        AcceptHeader = $AcceptHeader
    }
    Write-Verbose "Updating variable '$Name' in repository $RepositoryName to value '$Value'"
    Invoke-GHRestMethod @params
}
filter Remove-GitHubActionsVariable
{
    <#
    .SYNOPSIS
    Deletes a repository variable using the variable name.
    .NOTES
    https://docs.github.com/en/rest/actions/variables?apiVersion=2022-11-28#delete-a-repository-variable
    #>
    [CmdletBinding(DefaultParameterSetName='Uri')]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        # Name of the variable
        [Parameter(Mandatory)]
        [string]$Name
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables/$Name"
    $params = @{
        UriFragment = $UriFragment
        Method = 'Delete'
        AcceptHeader = $AcceptHeader
    }
    Write-Verbose "Deleting variable '$Name' in repository $RepositoryName"
    Invoke-GHRestMethod @params
}
filter New-GitHubActionsVariable
{
    <#
    .SYNOPSIS
    Creates a repository variable that you can reference in a GitHub Actions workflow.
    .NOTES
    https://docs.github.com/en/rest/actions/variables?apiVersion=2022-11-28#create-a-repository-variable
    #>
    [CmdletBinding()]
    [Alias("Add-GitHubActionsVariable")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        # Name of the variable
        [Parameter(Mandatory)]
        [string]$Name,

        # Value of the new variable
        [Parameter(Mandatory)]
        [string]$Value
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables"
        Method = 'Post'
        Body = [pscustomobject]@{
            name = $Name
            value = $Value
        } | ConvertTo-Json -Compress
        AcceptHeader = $AcceptHeader
    }
    Write-Verbose "Creating variable '$Name' with value '$Value' in repository $RepositoryName"
    Invoke-GHRestMethod @params | Out-Null
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/variables/$Name"
        Method = 'Get'
        AcceptHeader = $AcceptHeader
        ErrorAction  = "SilentlyContinue"
    }
    $VariableInfo = Invoke-GHRestMethod @params
    $StartWaitTime = [datetime]::Now
    $MaxTime = $StartWaitTime.AddSeconds(10)
    while (-not $VariableInfo -and [datetime]::Now -gt $MaxTime)
    {
        Start-Sleep -Milliseconds 10
        $VariableInfo = Invoke-GHRestMethod @params
    }
    [datetime]::Now -gt $MaxTime ? (Write-Error "The get operation timed out while retrieving variable '$Name'") : $VariableInfo
}
filter Find-GitHubActionsCache
{
    <#
    .SYNOPSIS
    Retrieves all the caches for the provided repository
    .EXAMPLE
    Find-GitHubActionsCache -RepositoryName TestRepo
    .EXAMPLE
    Get-GitHubRepository | Find-GitHubActionsCache
    .NOTES
    https://docs.github.com/en/rest/actions/cache?apiVersion=2022-11-28#list-github-actions-caches-for-a-repository
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [uri]$Uri
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/caches"
        Method = 'Get'
        AcceptHeader = $AcceptHeader
    }
    Write-Verbose "Retreiving caches for repository $RepositoryName"
    Invoke-GHRestMethod @params | Select-Object -ExpandProperty actions_caches |
    Select-Object -Property *,@{
        label="RepositoryName";expression={ $Elements.repositoryName }
    },@{
        label="OwnerName";expression={ $Elements.ownerName }
    }
}
filter Get-GitHubActionsCache
{
    <#
    .SYNOPSIS
    Retrieves a specific cache for the provided repository
    .PARAMETER Ref
    The full Git reference for narrowing down the cache. The ref for a branch should be formatted as refs/heads/<branch name>.
    To reference a pull request use refs/pull/<number>/merge.
    .PARAMETER Key
    An explicit key or prefix for identifying the cache
    .EXAMPLE
    $Cache1 = Find-GitHubActionsCache -RepositoryName TestRepo | Select -First 1
    $Cache1 | Get-GitHubActionsCache
    .EXAMPLE
    $Cache1 = Find-GitHubActionsCache -RepositoryName TestRepo | Select -First 1
    Get-GitHubActionsCache -Repository TestRepo -Key TestRepo # The name of the repo being the key
    .NOTES
    https://docs.github.com/en/rest/actions/cache?apiVersion=2022-11-28#list-github-actions-caches-for-a-repository
    #>
    [CmdletBinding(DefaultParameterSetName="id")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName="ref")]
        [ValidatePattern("refs/")]
        [string]$Ref,

        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName="id")]
        [ulong]$Id,

        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName="key")]
        [string]$Key
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/caches?"
    if ($PSBoundParameters.ContainsKey("Ref"))
    {
        Write-Verbose "Retreiving caches associated with ref $Ref for repository $RepositoryName"
        $UriFragment += "ref=$Ref"
    }
    elseif ($PSBoundParameters.ContainsKey("Key"))
    {
        Write-Verbose "Retreiving caches associated with key $Key for repository $RepositoryName"
        $UriFragment += "Key=$Key"
    }
    elseif ($PSBoundParameters.ContainsKey("Id"))
    {
        Write-Verbose "Retreiving caches associated with id $Id for repository $RepositoryName"
        $UriFragment += "Id=$Id"
    }

    $params = @{
        UriFragment = $UriFragment
        Method = 'Get'
        AcceptHeader = $AcceptHeader
    }
    Invoke-GHRestMethod @params | Select-Object -ExpandProperty actions_caches|
    Select-Object -Property *,@{
        label="RepositoryName";expression={ $Elements.repositoryName }
    },@{
        label="OwnerName";expression={ $Elements.ownerName }
    }
}
filter Unpublish-GitHubActionsCache
{
    <#
    .SYNOPSIS
    Removes one or more caches from the repository's GitHub Actions
    .NOTES
    https://docs.github.com/en/rest/actions/cache?apiVersion=2022-11-28#delete-github-actions-caches-for-a-repository-using-a-cache-key
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [Alias("Clear-GitHubActionsCache")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [uri]$RepositoryUrl,

        # A key for identifying the cache
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [string]$Key,

        # A key for identifying the cache
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidatePattern("refs/")]
        [string]$Ref
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/caches?key=$($Cache.key)" -as [string]
        Method = 'Delete'
        AcceptHeader = $AcceptHeader
    }

    $ShouldProcessText = "$($Elements.repositoryName):$Key"

    if ($PSBoundParameters.ContainsKey("Ref"))
    {
        Write-Verbose "Removing cache for key '$($Cache.key)' for ref '$Ref'"
        $params.UriFragment += "&ref=$Ref"
        $ShouldProcessText = "$($Elements.repositoryName):$Key`:$Ref"
    }
    else
    {
        Write-Verbose "Removing caches with key '$Ref' from repository $($Elements.repositoryName)"
    }
    if ($PSCmdlet.ShouldProcess($ShouldProcessText,'Delete'))
    {
        Invoke-GHRestMethod @params
    }
}
filter Find-GitHubCodeScanningAlert
{
    <#
    .SYNOPSIS
    Lists open code scanning alerts from the given repository
    .PARAMETER Ref
    The Git reference for the results you want to list. The ref for a branch can be formatted either as
    refs/heads/<branch name> or simply <branch name>. To reference a pull request use refs/pull/<number>/merge.
    .EXAMPLE
    Find-GitHubCodeScanningAlert -RepositoryName CustomPowerShellForGitHub -State Open
    .NOTES
    https://docs.github.com/en/rest/code-scanning/code-scanning?apiVersion=2022-11-28#list-code-scanning-alerts-for-a-repository
    https://docs.github.com/en/search-github/getting-started-with-searching-on-github/understanding-the-search-syntax#query-for-dates
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [Alias("name")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [uri]$Uri,

        # State of the alert
        [ValidateSet("Open","Closed","Dismissed","Fixed")]
        [string]$State = "Open",

        [Alias("BranchName")]
        [string]$Ref,

        # The number of the pull request for the results you want to list.
        [uint]$PR
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/code-scanning/alerts?state=$($State.ToLower())"
    if ($Ref)
    {
        $UriFragment += "&ref=$Ref"
    }
    elseif ($PR)
    {
        $UriFragment += "&pr=$PR"
    }
    Write-Verbose "Retrieving code scanning alerts for repository $($Elements.repositoryName)"
    $params = @{
        UriFragment  = $UriFragment
        AcceptHeader = $AcceptHeader
        Method       = "Get"
    }
    Invoke-GHRestMethod - @params | Select-Object -Property *,@{
        label="RepositoryName";expression={ $Elements.repositoryName }
    },@{
        label="OwnerName";expression={ $Elements.ownerName }
    }
}
filter Get-GitHubCodeScanningAlert
{
    <#
    .SYNOPSIS
    Gets a single code scanning alert.
    .EXAMPLE
    Get-GitHubCodeScanningAlert -AlertNumber 64
    .EXAMPLE
    Find-GitHubCodeScanningAlert | Get-GitHubCodeScanningAlert
    .NOTES
    https://docs.github.com/en/rest/code-scanning/code-scanning?apiVersion=2022-11-28#get-a-code-scanning-alert
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ParameterSetName='Elements')]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(Mandatory,ValueFromPipelineByPropertyName,ParameterSetName='Uri')]
        [ValidateNotNullOrEmpty()]
        [uri]$RepositoryUrl,

        # The number that identifies an alert. Supports pipeline input.
        [Parameter(Mandatory,ValueFromPipeline,ValueFromPipelineByPropertyName)]
        [Alias("number")]
        [uint[]]$AlertNumber
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Number in $AlertNumber)
    {
        [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/code-scanning/alerts/$Number"
        Write-Verbose "Retrieving alert number $Number for repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = $UriFragment
            AcceptHeader = $AcceptHeader
            Method       = "Get"
        }
        Invoke-GHRestMethod @params | Select-Object -Property *,@{
            label="RepositoryName";expression={ $Elements.repositoryName }
        },@{
            label="OwnerName";expression={ $Elements.ownerName }
        }
    }
}
filter Find-GitHubActionsWorkflowRun
{
    <#
    .SYNOPSIS
    Lists open code scanning alerts from the given repository
    .PARAMETER Event
    Returns workflow run triggered by the event you specify. For example, push, pull_request or issue.
    For more information, see https://docs.github.com/actions/automating-your-workflow-with-github-actions/events-that-trigger-workflows.
    .EXAMPLE
    Find-GitHubActionsWorkflowRun -Status completed -RepositoryName CustomPowerShellForGitHub -Branch development -Actor variableresistor -TriggerEvent "Pull Request"
    .NOTES
    https://docs.github.com/en/rest/actions/workflow-runs#list-workflow-runs-for-a-repository
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName='Elements')]
        [string]$OwnerName,

        [ValidateSet('Push','Pull Request','Pull Request Target','Workflow Dispatch','Repository Dispatch','Schedule','Workflow Run','Check Run','Check Suite',
            'Create','Delete','Deployment','Deployment Status','Fork','Wiki Page Updated','Issue Comment','Issues','Label','Milestone','Page Build','Project',
            'Project Card','Project Column','Pull Request Review','Pull Request Review Comment','Pull Request Review Thread','Release','Status','Watch'
        )]
        [string]$TriggerEvent,

        # Returns workflow runs with the check run status or conclusion that you specify
        [ValidateSet("Completed","Action Required"," Cancelled","Failure","Neutral","Skipped","Stale","Success","Timed Out","In-Progress","Queued","Requested","Waiting","Pending")]
        [string]$Status,

        # Returns workflow runs associated with a branch. Use the name of the branch of the push.
        [string]$Branch,

        # Returns someone's workflow runs. Use the login for the user who created the push associated with the check suite or workflow run.
        [string]$Actor,

        [switch]$ExcludePullRequests
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/runs?exclude_pull_requests=$($ExcludePullRequests.ToString().ToLower())"

    if ($TriggerEvent)
    {
        $EventLookup = @{
            'Push'                        = 'push'
            'Pull Request'                = 'pull_request'
            'Pull Request Target'         = 'pull_request_target'
            'Workflow Dispatch'           = 'workflow_dispatch'
            'Repository Dispatch'         = 'repository_dispatch'
            'Schedule'                    = 'schedule'
            'Workflow Run'                = 'workflow_run'
            'Check Run'                   = 'check_run'
            'Check Suite'                 = 'check_suite'
            'Create'                      = 'create'
            'Delete'                      = 'delete'
            'Deployment'                  = 'deployment'
            'Deployment Status'           = 'deployment_status'
            'Fork'                        = 'fork'
            'Wiki Page Updated'           = 'gollum'
            'Issue Comment'               = 'issue_comment'
            'Issues'                      = 'issues'
            'Label'                       = 'label'
            'Milestone'                   = 'milestone'
            'Page Build'                  = 'page_build'
            'Project'                     = 'project'
            'Project Card'                = 'project_card'
            'Project Column'              = 'project_column'
            'Pull Request Review'         = 'pull_request_review'
            'Pull Request Review Comment' = 'pull_request_review_comment'
            'Pull Request Review Thread'  = 'pull_request_review_thread'
            'Release'                     = 'release'
            'Status'                      = 'status'
            'Watch'                       = 'watch'
        }
        $UriFragment += "&event=$($EventLookup.Item($TriggerEvent))"
    }
    if ($Status)
    {
        $StatusLookup = @{
            Completed = "completed"
            "Action Required" = "action_required"
            Cancelled = "cancelled"
            Failure = "failure"
            Neutral = "neutral"
            Skipped = "skipped"
            Stale = "stale"
            Success = "success"
            "Timed Out" = "timed_out"
            "In-Progress" = "in_progress"
            Queued = "queued"
            Requested = "requested"
            Waiting = "waiting"
            Pending = "pending"
        }
        $UriFragment += "&status=$($StatusLookup.Item($Status))"
    }
    if ($Branch)
    {
        $UriFragment += "&branch=$Branch"
    }
    if ($Actor)
    {
        $UriFragment += "&actor=$Actor"
    }
    Write-Verbose "Retrieving workflow runs in repository $($Elements.repositoryName)"
    $params = @{
        UriFragment  = $UriFragment
        AcceptHeader = $AcceptHeader
        Method       = "Get"
    }
    Invoke-GHRestMethod @params | Select-Object -ExpandProperty workflow_runs | Select-Object -Property *,@{
        label="RepositoryName";expression={ $Elements.repositoryName }
    },@{
        label="OwnerName";expression={ $Elements.ownerName }
    }
}
filter Get-GitHubActionsWorkflowRun
{
    <#
    .SYNOPSIS
    Gets a specific workflow run.
    .EXAMPLE
    $RunInfo = Find-GitHubActionsWorkflowRun -Status completed -RepositoryName CustomPowerShellForGitHub -Branch development | Select -First 1
    Get-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub -RunId $RunInfo.id
    .EXAMPLE
    Find-GitHubActionsWorkflowRun -Status completed -RepositoryName CustomPowerShellForGitHub -Branch development | Get-GitHubActionsWorkflowRun
    .NOTES
    https://docs.github.com/en/rest/actions/workflow-runs#get-a-workflow-run
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # The unique identifier of the workflow run.
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [Alias("id")]
        [UInt64[]]$RunId
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $RunId)
    {
        Write-Verbose "Retrieving workflow run '$Id' repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/runs/$Id"
            AcceptHeader = $AcceptHeader
            Method       = "Get"
        }
        Invoke-GHRestMethod @params | Select-Object -Property *,@{
            label="RepositoryName";expression={ $Elements.repositoryName }
        },@{
            label="OwnerName";expression={ $Elements.ownerName }
        }
    }
}
filter Stop-GitHubActionsWorkflowRun
{
    <#
    .SYNOPSIS
    Stops the specified workflow run.
    .EXAMPLE
    $RunInfo = Find-GitHubActionsWorkflowRun -Status In-Progress -RepositoryName CustomPowerShellForGitHub -Branch development | Select -First 1
    Stop-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub
    .EXAMPLE
    Find-GitHubActionsWorkflowRun -Status Queued -RepositoryName CustomPowerShellForGitHub -Branch development |
    Stop-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub
    .NOTES
    https://docs.github.com/en/rest/actions/workflow-runs#cancel-a-workflow-run
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # The unique identifier of the workflow run.
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [Alias("id")]
        [UInt64[]]$RunId
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $RunId)
    {
        Write-Verbose "Retrieving workflow run '$Id' repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/runs/$Id/cancel"
            AcceptHeader = $AcceptHeader
            Method       = "Post"
        }
        Invoke-GHRestMethod @params | Select-Object -Property *,@{
            label="RepositoryName";expression={ $Elements.repositoryName }
        },@{
            label="OwnerName";expression={ $Elements.ownerName }
        }
    }
}
filter Remove-GitHubActionsWorkflowRun
{
    <#
    .SYNOPSIS
    Deletes a specific workflow run.
    .EXAMPLE
    $RunInfo = Find-GitHubActionsWorkflowRun -Status completed -RepositoryName CustomPowerShellForGitHub -Branch development | Select -First 1
    $WFRun = Get-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub -RunId $RunInfo.id
    $WFRun | Remove-GitHubActionsWorkflowRun
    .EXAMPLE
    $RunInfo = Find-GitHubActionsWorkflowRun -Status completed -RepositoryName CustomPowerShellForGitHub -Branch development | Select -First 1
    Remove-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub -RunId $RunInfo.id
    .NOTES
    https://docs.github.com/en/rest/actions/workflow-runs#delete-a-workflow-run
    #>
    [CmdletBinding(SupportsShouldProcess)]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # The unique identifier of the workflow run.
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [Alias("id")]
        [UInt64[]]$RunId
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $RunId)
    {
        $params = @{
            UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/actions/runs/$Id"
            AcceptHeader = $AcceptHeader
            Method       = "Delete"
        }
        Write-Verbose "Deleting workflow run '$Id' in repo $RepositoryName"
        if ($PSCmdlet.ShouldProcess("$RepositoryName workflow run $Id",'Delete'))
        {
            Invoke-GHRestMethod @params
        }
    }
}
filter Find-GitHubSecretScan
{
    <#
    .SYNOPSIS
    Lists secret scanning alerts for an eligible repository, from newest to oldest.
    .EXAMPLE
    Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub
    .EXAMPLE
    Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open
    .EXAMPLE
    Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Resolved -Resolution used_in_tests
    .NOTES
    https://docs.github.com/en/rest/secret-scanning/secret-scanning#list-secret-scanning-alerts-for-a-repository
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [Alias("name")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Set to open or resolved to only list secret scanning alerts in a specific state.
        [ValidateSet("Open","Resolved")]
        [string]$State,

        # A list of resolutions. Only secret scanning alerts with one of these resolutions are listed.
        [ValidateSet("False Positive","Won't Fix","Revoked","Pattern Edited","Pattern Deleted","Used in Tests")]
        [string[]]$Resolution,

        # A list of provider slugs to filter by. Provider slugs use lowercase with underscores.
        [string[]]$Provider
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/secret-scanning/alerts?"
    if ($State)
    {
        $UriFragment += "&state=$($State.ToLower())"
    }
    if ($Resolution)
    {
        $ResolutionLookup = @{
            "False Positive"  = "false_positive"
            "Won't Fix"       = "wont_fix"
            Revoked           = "revoked"
            "Pattern Edited"  = "pattern_edited"
            "Pattern Deleted" = "pattern_deleted"
            "Used in Tests"   = "used_in_tests"
        }
        $UriFragment += "&resolution=$(($Resolution | ForEach-Object -Process { ($ResolutionLookup.Item($_)).ToLower() }) -join ',')"
    }
    if ($Provider)
    {
        $UriFragment += "&providers=$($Provider -join ',')"
    }

    $UriFragment = $UriFragment.Replace("?&","?")
    Write-Verbose "Retrieving secret scans in repository $($Elements.repositoryName)"
    $params = @{
        UriFragment  = $UriFragment
        AcceptHeader = $AcceptHeader
        Method       = "Get"
    }
    Invoke-GHRestMethod @params | Select-Object -Property *,@{
        label="RepositoryName";expression={ $Elements.repositoryName }
    },@{
        label="OwnerName";expression={ $Elements.ownerName }
    }
}
filter Get-GitHubSecretScan
{
    <#
    .SYNOPSIS
    Gets a single secret scanning alerts detected in an eligible repository.
    .EXAMPLE
    $ScanInfo = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1
    Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number $ScanInfo.id
    .EXAMPLE
    Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1 | Get-GitHubSecretScan
    .NOTES
    https://docs.github.com/en/rest/secret-scanning/secret-scanning#get-a-secret-scanning-alert
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Uri")]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # Alert number of the scan
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [UInt64[]]$Number
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $Number)
    {
        Write-Verbose "Retrieving alert number '$Id' in repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/secret-scanning/alerts/$Id"
            AcceptHeader = $AcceptHeader
            Method       = "Get"
        }
        Invoke-GHRestMethod @params | Select-Object -Property *,@{
            label="RepositoryName";expression={ $Elements.repositoryName }
        },@{
            label="OwnerName";expression={ $Elements.ownerName }
        }
    }
}
filter Update-GitHubSecretScan
{
    <#
    .SYNOPSIS
    Updates the status of a secret scanning alerts in an eligible repository.
    .EXAMPLE
    $ScanInfo = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1
    $Scan = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number $ScanInfo.id
    $Scan | Update-GitHubSecretScan -State Open
    .EXAMPLE
    Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1 | Update-GitHubSecretScan -State Resolved `
    Resolution "Won't Fix" -ResolutionComment "This is not our problem"
    .NOTES
    https://docs.github.com/en/rest/secret-scanning/secret-scanning#update-a-secret-scanning-alert
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Uri")]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # Alert number of the scan to update
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [UInt64[]]$Number,

        # Sets the state of the secret scanning alert. You must provide resolution when you set the state to resolved.
        [ValidateSet("Open","Resolved")]
        [string]$State,

        # Sets the state of the secret scanning alert. You must provide resolution when you set the state to resolved.
        [ValidateSet("False Positive","Won't fix","Revoked","Used in Tests")]
        [string]$Resolution,

        # An optional comment when closing or reopening an alert. Cannot be updated or deleted.
        [string]$ResolutionComment
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $Number)
    {
        [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/secret-scanning/alerts/$Id"
        $Body = @{}
        if ($State)
        {
            $Body.Add("state",$State.ToLower())
        }
        if ($Resolution)
        {
            $ResolutionLookup = @{
                "False Positive" = "false_positive"
                "Won't Fix"      = "wont_fix"
                "Revoked"        = "revoked"
                "Used in Tests"  = "used_in_tests"
            }
            $Body.Add("resolution",$ResolutionLookup.Item($Resolution))
        }
        if ($ResolutionComment)
        {
            $Body.Add("resolution_comment",$ResolutionComment)
        }
        Write-Verbose "Updating alert number '$Id' in repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = $UriFragment
            AcceptHeader = $AcceptHeader
            Method       = "Patch"
            Body         = $Body | ConvertTo-Json -Depth 10 -Compress
        }
        Invoke-GHRestMethod @params
    }
}
filter Resolve-GitHubSecretScan
{
    <#
    .SYNOPSIS
    Resolves the secret scanning alerts in an eligible repository
    .EXAMPLE
    $Scan = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1
    $Scan | Update-GitHubSecretScan -State Resolved Resolution "Won't Fix" -ResolutionComment "This is not our problem"
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Alert number of the scan to update
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [UInt64[]]$Number,

        # Sets the state of the secret scanning alert. You must provide resolution when you set the state to resolved.
        [Parameter(Mandatory)]
        [ValidateSet("False Positive","Won't fix","Revoked","Used in Tests")]
        [string]$Resolution,

        # An optional comment when closing or reopening an alert. Cannot be updated or deleted.
        [Parameter(Mandatory)]
        [string]$ResolutionComment
    )
    Update-GitHubSecretScan @PSBoundParameters -State Resolved
}
filter Get-GitHubSecretScanLocation
{
    <#
    .SYNOPSIS
    Lists all locations for a given secret scanning alert for an eligible repository.
    .EXAMPLE
    Get-GitHubSecretScanLocation -RepositoryName CustomPowerShellForGitHub -Number 1
    .EXAMPLE
    $ScanInfo = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open | Select -First 1
    $Scan = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number $ScanInfo.id
    $Scan = $Scan | Get-GitHubSecretScanLocation
    .NOTES
    https://docs.github.com/en/rest/secret-scanning/secret-scanning#list-locations-for-a-secret-scanning-alert
    #>
    [CmdletBinding(DefaultParameterSetName="Elements")]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Elements")]
        [string]$OwnerName,

        # Uri of the repository
        [Parameter(ValueFromPipelineByPropertyName,ParameterSetName="Uri")]
        [ValidateNotNullOrEmpty()]
        [Alias("RepositoryUrl")]
        [string]$Uri,

        # Alert number of the scan
        [Parameter(Mandatory,ValueFromPipelineByPropertyName)]
        [UInt64[]]$Number
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    foreach ($Id in $Number)
    {
        Write-Verbose "Retrieving alert number '$Id' in repository $($Elements.repositoryName)"
        $params = @{
            UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/secret-scanning/alerts/$Id/locations"
            AcceptHeader = $AcceptHeader
            Method       = "Get"
        }
        Invoke-GHRestMethod @params | Select-Object -Property *,@{
            label="RepositoryName";expression={ $Elements.repositoryName }
        },@{
            label="OwnerName";expression={ $Elements.ownerName }
        }
    }
}
filter Publish-GitHubRelease
{
    <#
    .SYNOPSIS
    Creates a release
    .EXAMPLE
    New-GitHubRelease -RepositoryName CustomPowerShellForGitHub -TagName release-18.0
    .NOTES
    https://docs.github.com/en/rest/releases/releases#create-a-release
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # The name of the tag.
        [Parameter(Mandatory)]
        [string]$TagName,

        # Branch or Commit hash of where to tag should be created from. Default: the repository's default branch.
        [string]$BranchName,

        # The name of the release.
        [string]$Name,

        # Text describing the contents of the tag.
        [string]$Body
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $RequestBody = @{
        tag_name         = $TagName
        make_latest      = "legacy"
    }
    if ($Name)
    {
        $RequestBody.Add("name",$Name)
    }
    if ($Body)
    {
        $RequestBody.Add("body",$Body)
    }
    if ($BranchName)
    {
        $RequestBody.Add("target_commitish",$BranchName)
    }
    $params = @{
        UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/releases"
        AcceptHeader = $AcceptHeader
        Method       = "Post"
        Body         = $RequestBody | ConvertTo-Json -Depth 3 -Compress
    }
    Invoke-GHRestMethod @params | ForEach-Object -Process {
        Get-GitHubRelease -RepositoryName $Elements.repositoryName -OwnerName $Elements.ownerName -Release $_.id
    }
}

filter Get-GitHubRepositoryRuleset
{
    <#
    .SYNOPSIS
    Retrieves one or more rulesets
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Name of the existing rule
        [Parameter(ValueFromPipelineByPropertyName)]
        [string[]]$Name,

        # Id of the existing rule
        [Parameter(ValueFromPipelineByPropertyName)]
        [uint[]]$Id
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    [string]$UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/rulesets"
    $params = @{
        AcceptHeader = $AcceptHeader
        Method       = "Get"
    }

    if ($Id)
    {
        $Id | ForEach-Object -Process {
            $UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/rulesets/$_"
            Invoke-GHRestMethod @params -UriFragment $UriFragment | Select-Object -Property *,@{
                Name="RepositoryName"
                Expression={$Elements.repositoryName}
            },@{
                Name="OwnerName"
                Expression={$Elements.ownerName}
            }
        }
    }
    elseif ($Name)
    {
        Find-GitHubRepositoryRuleset -RepositoryName $Elements.repositoryName -OwnerName $Elements.ownerName |
        Where-Object -Property name -In $Name
    }
    else
    {
        Find-GitHubRepositoryRuleset -RepositoryName $Elements.repositoryName -OwnerName $Elements.ownerName
    }
}

filter Find-GitHubRepositoryRuleset
{
    <#
    .SYNOPSIS
    Retrieves the existing "Classic" branch rulesets, checks for a corresponding branch ruleset,
    then creates a branch ruleset if there is none with the corresponding properties.
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        UriFragment = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/rulesets"
        AcceptHeader = $AcceptHeader
        Method       = "Get"
    }
    Invoke-GHRestMethod @params | Select-Object -Property *,@{
        Name="RepositoryName"
        Expression={$Elements.repositoryName}
    },@{
        Name="OwnerName"
        Expression={$Elements.ownerName}
    }
}

filter Convert-GitHubRepositoryBranchPatternProtectionRuleToRuleset
{
    <#
    .SYNOPSIS
    Retrieves the existing "Classic" branch rulesets, checks for a corresponding branch ruleset,
    then creates a branch ruleset if there is none with the corresponding properties.
    #>
    [CmdletBinding()]
    param (
        # Name of the repository
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$RepositoryName,

        # Owner of the repository. If not supplied here, the DefaultOwnerName configuration property value will be used.
        [Parameter(ValueFromPipelineByPropertyName)]
        [string]$OwnerName,

        # Name of the existing rule
        [string]$BranchPatternName
    )
    $Elements = Resolve-RepositoryElements -BoundParameters $PSBoundParameters
    $params = @{
        RepositoryName = $Elements.repositoryName
        OwnerName      = $Elements.ownerName
    }
    $ExistingPatternRules = $null
    if ($BranchPatternName)
    {
        $ExistingPatternRules = Get-GitHubRepositoryBranchPatternProtectionRule @params -BranchPatternName $BranchPatternName
    }
    else
    {
        $ExistingPatternRules = Get-GitHubRepositoryBranchPatternProtectionRule @params
    }
    $ExistingRulesets = Find-GitHubRepositoryRuleset @params
    [string[]]$ExistingRuleNames = $ExistingRulesets | Select-Object -Expand name
    $ExcludeBranches = "production","staging","*helios*","*poc*"
    foreach ($ExistingPatternRule in ($ExistingPatternRules | Where-Object -Property pattern -NotIn $ExcludeBranches))
    {
        if ($ExistingPatternRule.pattern -notin $ExistingRuleNames)
        {
            $RuleDetails = @{
                name        = $ExistingPatternRule.pattern
                target      = "branch"
                enforcement = "active"
                conditions  = @{
                    ref_name = @{
                        include = @("refs/heads/$($ExistingPatternRule.pattern)")
                        exclude = @()
                    }
                }
                rules = @(
                    @{ type = "deletion" }
                    @{
                        type = "pull_request"
                        parameters = @{
                            allowed_merge_methods = "merge","squash","rebase"
                            dismiss_stale_reviews_on_push = $true
                            require_code_owner_review = $true
                            require_last_push_approval = $true
                            required_approving_review_count = $ExistingPatternRule.requiredApprovingReviewCount
                            required_review_thread_resolution = $true
                        }
                    }
                    @{
                        type = "update"
                        parameters = @{
                            update_allows_fetch_and_merge = $true
                        }
                    }
                )
            }
            if ($ExistingPatternRule.requiresStatusChecks)
            {
                $RuleDetails.rules += @{
                    type = "required_status_checks"
                    parameters = @{
                        do_not_enforce_on_create = $true
                        required_status_checks = @($ExistingPatternRule.requiredStatusCheckContexts | Select-Object -Property @{Name="context";Expression={$_}})
                        strict_required_status_checks_policy = $false
                    }
                }
            }
            $params = @{
                UriFragment  = "repos/$($Elements.ownerName)/$($Elements.repositoryName)/rulesets"
                AcceptHeader = $AcceptHeader
                Method       = "Post"
                Body         = $RuleDetails | ConvertTo-Json -Depth 99
            }
            Invoke-GHRestMethod @params
        }
    }
}

filter Restore-GitHubRepositoryBranchPatternProtectionRule
{
    $ASNs = Import-Csv -Path (Join-Path -Path (Split-Path (Split-Path $PSScriptRoot)) -Child "Migration\Data\AppNameLookup.csv" -Resolve) |
    Select-Object -Expand ShortName
    foreach ($Repo in (Get-GitHubRepository -Visibility Private  | Where-Object -Property archived -EQ $false |
    Where-Object -Property language -In "PowerShell","TSQL","C#","Visual Basic .NET","Visual Basic 6.0" |
    Where-Object -Property name -Match "\w{5}_" | Where-Object { $_.name.Substring(0,5) -in $ASNs }))
    {
        $ExistingRules = $Repo | Get-GitHubRepositoryBranchPatternProtectionRule
        $Repo.default_branch,"*poc*","release-*","*helios*","production","staging" | Where-Object { $_ -notin $ExistingRules.pattern } |
        ForEach-Object -Process {
            $Splat = @{
                BranchPatternName            = $_
                RequiredApprovingReviewCount = 1
                RequireCodeOwnerReviews      = $true
                DismissStaleReviews          = $true
                AllowDeletions               = $_ -in "production","*poc*","staging"
                Verbose                      = $true
            }
            $Repo | New-GitHubRepositoryBranchPatternProtectionRule @Splat
        }
    }
}
