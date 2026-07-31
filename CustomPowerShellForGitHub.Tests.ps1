[CmdletBinding()]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '',
    Justification = 'Suppress false positives in Pester code blocks')]
[Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
    Justification = "These are just tests")]
param ()
BeforeAll {
    Import-Module $PSScriptRoot -Scope Local
    Set-StrictMode -Version 2
    $Script:RepositoryName = "CustomPowerShellForGitHub"
    $Script:DefaultOwner = Get-GitHubConfiguration -Name DefaultOwnerName
    $Script:VariableName = "ActionsVariable_Test_Name"
    $Script:ExpectedValue = "ActionsVariable_Test_Value"
    $Script:Repo = Get-GitHubRepository -RepositoryName $Script:RepositoryName
    $Script:PSDefaultParameterValues = @{
        "Invoke-GHRestMethod:AcceptHeader" = "application/vnd.github+json"
    }
}
Describe "Get-GitHubActionsVariable" {
    BeforeAll {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $ExistingVariables = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        if (-not $ExistingVariables -or $Script:VariableName -notin $ExistingVariables.variables.name)
        {
            $params = @{
                UriFragment  = $UriFragment
                Method       = 'Post'
                Body         = [pscustomobject]@{
                    name  = $Script:VariableName
                    value = $Script:ExpectedValue
                } | ConvertTo-Json -Compress
            }
            Invoke-GHRestMethod @params
        }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using named parameters" {
        $Actual = Get-GitHubActionsVariable -Name $Script:VariableName -RepositoryName $Script:RepositoryName
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using the pipeline" {
        $Actual = $Script:Repo | Get-GitHubActionsVariable -Name $Script:VariableName
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    AfterAll {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
        Invoke-GHRestMethod -UriFragment $UriFragment -Method Delete
    }
}
Describe "Update-GitHubActionsVariable" {
    BeforeEach {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $ExistingVariables = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get |
        Select-Object -Expand variables
        $Body = [pscustomobject]@{
            name  = $Script:VariableName
            value = "ActionsVariable_Value_Before"
        } | ConvertTo-Json -Compress

        if ($ExistingVariables)
        {
            if ($Script:VariableName -notin $ExistingVariables.name)
            {
                Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body
            }
            else
            {
                $TargetVariable = $ExistingVariables | Where-Object -Property name -EQ $Script:VariableName
                if ($TargetVariable)
                {
                    if ($TargetVariable.value -ne "ActionsVariable_Value_Before")
                    {
                        $UriFragment1 = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
                        Invoke-GHRestMethod -UriFragment $UriFragment1 -Method Delete
                        Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body
                    }
                }
                else { Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body }
            }
        }
        else { Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using named parameters" {
        Update-GitHubActionsVariable -Name $Script:VariableName -RepositoryName $Script:RepositoryName -Value $Script:ExpectedValue
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
        $Actual = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        if ($Actual.name -ne $Script:ExpectedValue)
        {
            Start-Sleep -Seconds 1
            $Actual = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        }
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using the pipeline" {
        $Script:Repo | Update-GitHubActionsVariable -Name $Script:VariableName -Value $Script:ExpectedValue
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
        {Invoke-GHRestMethod -UriFragment $UriFragment -Method Get | ConvertTo-Json | Out-File -FilePath "TestDrive:/Actual.json"} | Should -Not -Throw
        "TestDrive:/Actual.json" | Should -Exist -Because "Rest method should have had some sort of output"
        $Actual = Get-Content "TestDrive:/Actual.json" | ConvertFrom-Json
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    AfterEach {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
        Invoke-GHRestMethod -UriFragment $UriFragment -Method Delete
    }
}
Describe "Find-GitHubActionsVariable" {
    BeforeAll {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $ExistingVariables = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        if ($ExistingVariables -and $Script:VariableName -notin $ExistingVariables.variables.name)
        {
            $Body = [pscustomobject]@{
                name  = $Script:VariableName
                value = $Script:ExpectedValue
            } | ConvertTo-Json -Compress
            Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body
        }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using named parameters" {
        $Actual = Find-GitHubActionsVariable -RepositoryName $Script:RepositoryName | Where-Object -Property name -EQ $Script:VariableName
        if (-not $Actual)
        {
            Start-Sleep -Seconds 1
            $Actual = Find-GitHubActionsVariable -RepositoryName $Script:RepositoryName | Where-Object -Property name -EQ $Script:VariableName
        }
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using the pipeline" {
        $Actual = $Script:Repo | Find-GitHubActionsVariable | Where-Object -Property name -EQ $Script:VariableName
        if (-not $Actual)
        {
            Start-Sleep -Seconds 1
            $Actual = $Script:Repo | Find-GitHubActionsVariable | Where-Object -Property name -EQ $Script:VariableName
        }
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    AfterAll {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName"
        Invoke-GHRestMethod -UriFragment $UriFragment -Method Delete
    }
}
Describe "New-GitHubActionsVariable" {
    BeforeAll {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $ExistingVariables = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        if ($ExistingVariables -and $Script:VariableName -in $ExistingVariables.variables.name)
        {
            Invoke-GHRestMethod -UriFragment "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables/$Script:VariableName" -Method Delete
        }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using named parameters" {
        $Result = New-GitHubActionsVariable -Name $Script:VariableName -RepositoryName $Script:RepositoryName -Value $Script:ExpectedValue
        $UriFragment = "repos/$Script:DefaultOwner/$RepositoryName/actions/variables/$Script:VariableName"
        $Actual = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get -ErrorAction SilentlyContinue
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using the pipeline" {
        $Actual = $Script:Repo | New-GitHubActionsVariable -Name $Script:VariableName -Value $Script:ExpectedValue
        $Actual | Should -Not -BeNullOrEmpty
        $Actual.name | Should -Be $Script:VariableName
        $Actual.value | Should -Be $Script:ExpectedValue
    }
    AfterEach {
        $UriFragment = "repos/$Script:DefaultOwner/$RepositoryName/actions/variables/$Script:VariableName"
        Invoke-GHRestMethod -UriFragment $UriFragment -Method Delete
    }
}
Describe "Remove-GitHubActionsVariable" {
    BeforeEach {
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $ExistingVariables = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get
        if (-not $ExistingVariables -or $Script:VariableName -notin $ExistingVariables.variables.name)
        {
            $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
            $Body = [pscustomobject]@{
                name  = $Script:VariableName
                value = $Script:ExpectedValue
            } | ConvertTo-Json -Compress
            Invoke-GHRestMethod -UriFragment $UriFragment -Method Post -Body $Body
        }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using named parameters" {
        Remove-GitHubActionsVariable -RepositoryName $Script:RepositoryName -Name $Script:VariableName
        $Body = [pscustomobject]@{
            name  = $Script:VariableName
            value = $Script:ExpectedValue
        } | ConvertTo-Json -Compress
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $Result = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get -Body $Body | Select-Object -Expand variables
        if ($Result)
        {
            $Script:VariableName | Should -Not -BeIn $Result.name
        }
        else
        {
            $Result | Should -BeNullOrEmpty
        }
    }
    It "Retrieves the specified variable from the CustomPowerShellForGitHub repository using the pipeline" {
        $Script:Repo | Remove-GitHubActionsVariable -Name $Script:VariableName
        $Body = [pscustomobject]@{
            name  = $Script:VariableName
            value = $Script:ExpectedValue
        } | ConvertTo-Json -Compress
        $UriFragment = "repos/$Script:DefaultOwner/$Script:RepositoryName/actions/variables"
        $Result = Invoke-GHRestMethod -UriFragment $UriFragment -Method Get -Body $Body | Select-Object -Expand variables
        if ($Result)
        {
            $Script:VariableName | Should -Not -BeIn $Result.name
        }
        else
        {
            $Result | Should -BeNullOrEmpty
        }
    }
}
Describe "Find-GitHubActionsCache" {
    It "Retrieves all the caches for a repository" {
        $Result = Find-GitHubActionsCache -RepositoryName CustomPowerShellForGitHub | Select-Object -First 1
        $Result | Should -Not -BeNullOrEmpty
        $Result.key | Should -Not -BeNullOrEmpty
        $Result.id | Should -Not -BeNullOrEmpty
    }
}
Describe "Get-GitHubActionsCache" {
    BeforeAll {
        $params = @{
            UriFragment = "repos/variableresistor/CustomPowerShellForGitHub/actions/caches"
            Method = 'Get'
        }
        $Script:SomeCache = Invoke-GHRestMethod @params | Select-Object -ExpandProperty actions_caches |
        Select-Object -Property *,@{ label="RepositoryName";expression={ "CustomPowerShellForGitHub" } },@{
        label="OwnerName";expression={ $Script:DefaultOwner } }
    }
    It "Retrieves whatever caches in a repository has the same value as the named 'Key' parameter" {
        $Result = Get-GitHubActionsCache -RepositoryName CustomPowerShellForGitHub -Key $Script:SomeCache.key
        $Result | Should -Not -BeNullOrEmpty
        $Result[0].key | Should -Be $Script:SomeCache.key
    }
    It "Retrieves whatever caches in a repository has the same value as the named 'Ref' parameter" {
        $Result = Get-GitHubActionsCache -RepositoryName CustomPowerShellForGitHub -Key $Script:SomeCache.ref
        $Result | Should -Not -BeNullOrEmpty
        $Result[0].ref | Should -Be $Script:SomeCache.ref
    }
    It "Retrieves a specific the cache in a repository using the 'Id' named parameter" {
        $Result = Get-GitHubActionsCache -RepositoryName CustomPowerShellForGitHub -Ref $Script:SomeCache.ref
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.id | Should -Be $Script:SomeCache.id
    }
    It "Retrieves a specific the cache in a repository, pipeline the cache through the pipeline" {
        $Result = $Script:SomeCache | Get-GitHubActionsCache
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.id | Should -Be $Script:SomeCache.id
    }
}
Describe "Unpublish-GitHubActionsCache" {
    It "Deletes all caches by key" {
        Unpublish-GitHubActionsCache -RepositoryName $Script:Repo.name -Key $Script:Repo.name -WhatIf
    }
    It "Deletes all caches by key" {
        Unpublish-GitHubActionsCache -RepositoryName $Script:Repo.name -Key $Script:Repo.name -Ref "refs/heads/development" -WhatIf
    }
}
Describe "Find-GitHubCodeScanningAlert" {
    It "Lists open code scanning alerts in some format from the given repo" {
        $Alerts = Find-GitHubCodeScanningAlert -RepositoryName CustomPowerShellForGitHub -State Open
        $Alerts | Should -Not -BeNullOrEmpty
        $Alerts[0].RepositoryName | Should -Be "CustomPowerShellForGitHub"
        $Alerts[0].OwnerName | Should -Be "citynationalbank"
        $Alerts[0].number | Should -BeGreaterThan 0
    }
}
Describe "Get-GitHubCodeScanningAlert" {
    It "Retrieves a specific code scan alert from the given repo" {
        $Alert = Get-GitHubCodeScanningAlert -RepositoryName CustomPowerShellForGitHub -AlertNumber 62
        $Alert | Should -Not -BeNullOrEmpty
        $Alert.number | Should -Be 62
        $Alert.RepositoryName | Should -Be "CustomPowerShellForGitHub"
        $Alert.OwnerName | Should -Be "citynationalbank"
    }
}
Describe "Find-GitHubActionsWorkflowRun" {
    It "Finds recent workflow runs passing the repo name" {
        $TestParams = @{
            RepositoryName      = "CustomPowerShellForGitHub"
            Status              = "Completed"
            Branch              = "helios"
            Actor               = "variableresistor"
            ExcludePullRequests = $false
            TriggerEvent        = 'Pull Request'
        }
        $Result = Find-GitHubActionsWorkflowRun @TestParams | Select-Object -First 1
        $Result | Should -Not -BeNullOrEmpty
        $Result.RepositoryName | Should -Be "CustomPowerShellForGitHub"
        $Result.OwnerName | Should -Be "citynationalbank"
    }
}
Describe "GitHubActionsWorkflowRun" {
    $Script:Repo = Get-GitHubRepository -RepositoryName CustomPowerShellForGitHub
    BeforeAll {
        $Params = @{
            Status              = "Completed"
            RepositoryName      = "CustomPowerShellForGitHub"
            Branch              = "helios"
            Actor               = "variableresistor"
            TriggerEvent        = 'Pull Request'
        }
        $Script:TargetRun = Find-GitHubActionsWorkflowRun @Params | Select-Object -First 1
    }
    Context "Get-GitHubActionsWorkflowRun" {
        It "Retrieves a specific workflow run by workflow run id" {
            $WFRun = Get-GitHubActionsWorkflowRun -RepositoryName CustomPowerShellForGitHub -RunId $Script:TargetRun.id
            $WFRun | Should -Not -BeNullOrEmpty
            $WFRun | Should -HaveCount 1
            $WFRun.id | Should -Be $Script:TargetRun.id
            $WFRun.RepositoryName | Should -Be "CustomPowerShellForGitHub"
            $WFRun.OwnerName | Should -Be "citynationalbank"
        }
        It "Retrieves a specific workflow run via the pipeline" {
            $WFRun = $Script:TargetRun | Get-GitHubActionsWorkflowRun
            $WFRun | Should -Not -BeNullOrEmpty
            $WFRun | Should -HaveCount 1
            $WFRun.id | Should -Be $Script:TargetRun.id
            $WFRun.RepositoryName | Should -Be "CustomPowerShellForGitHub"
            $WFRun.OwnerName | Should -Be "citynationalbank"
        }
    }
    Context "Remove-GitHubActionsWorkflowRun" {
        It "Removes a specific workflow run by workflow run id" {
            $WFRun = $Script:TargetRun | Get-GitHubActionsWorkflowRun
            $WFRun | Remove-GitHubActionsWorkflowRun -WhatIf
            {$Script:TargetRun | Get-GitHubActionsWorkflowRun} | Should -Not -Throw -Because "We passed -WhatIf"
        }
    }
    # Context "Stop-GitHubActionsWorkflowRun" {
    #     It "Stops a workflow via pipeline" {
    #         $WFRun = Find-GitHubActionsWorkflowRun -Status Queued -RepositoryName CustomPowerShellForGitHub | Select-Object -First 1
    #         $WFRun | Stop-GitHubActionsWorkflowRun
    #         ($WFRun | Get-GitHubActionsWorkflowRun) | Should -Not -BeNullOrEmpty
    #     }
    # }
}

Describe "Find-GitHubSecretScan" {
    It "Retrieves open secret scans by provider slug" {
        $Result = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Provider azure -State Open | Select-Object -First 1
        $Result | Should -Not -BeNullOrEmpty
        $Result.provider | Should -Be "azure"
        $Result.state | Should -Be "open"
    }
    It "Retrieves only resolved secret scans" {
        $SecretScan = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1
        if ($SecretScan.state -ne "Resolved")
        {
            Resolve-GitHubSecretScan -Resolution 'Used in Tests' -ResolutionComment "Find-GitHubSecretScan unit test" -Number 1
        }
        $Result = Find-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Resolution 'Used in Tests' | Select-Object -First 1
        $Result | Should -Not -BeNullOrEmpty
        $Result.resolution | Should -Be "used_in_tests"
    }
}
Describe "Get-GitHubSecretScan" {
    It "Retrieves the specified scan by its number, passing the repository via parameter" {
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.number | Should -Be 1
    }
    It "Retrieves the specified scan by its number, passing the repository through the pipeline" {
        $Result = Get-GitHubRepository -RepositoryName CustomPowerShellForGitHub | Get-GitHubSecretScan -Number 1
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.number | Should -Be 1
    }
    It "Retrieves multiple scans" {
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1,2
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 2
    }
}
Describe "Get-GitHubSecretScanLocation" {
    It "Retrieves the specified scan's location by its number, passing the repository and number via parameters" {
        $Result = Get-GitHubSecretScanLocation -RepositoryName CustomPowerShellForGitHub -Number 1
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.details | Should -Not -BeNullOrEmpty
        $Result.details.path | Should -Be "WebApp/ClientApp/node_modules/public-encrypt/test/test_rsa_privkey.pem"
    }
    It "Retrieves the specified scan's location, passing the scan through the pipeline" {
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1 | Get-GitHubSecretScanLocation
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
    }
    It "Retrieves the specified scans' location, passing multiple scans through the pipeline" {
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1,2 | Get-GitHubSecretScanLocation
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 3
    }
}
Describe "Update-GitHubSecretScan" {
    BeforeAll {
        filter Reset-UpdateSecretTest
        {
            $Script:SecretScan = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1
            if ($Script:SecretScan.state -ne "Resolved")
            {
                $Script:SecretScan | Update-GitHubSecretScan -State Resolved -Resolution 'Used in Tests' -ResolutionComment "Reset for Update-GitHubSecretScan unit test"
            }
        }
    }
    It "Updates the specified scan to mark as resolved" {
        Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1 | Update-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -State Open
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.number | Should -Be 1
    }
    AfterAll {
        Reset-UpdateSecretTest
    }
}
Describe "Resolve-GitHubSecretScan" {
    BeforeAll {
        Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1 | Where-Object state -EQ "Resolved" | ForEach-Object {
            $_ | Update-GitHubSecretScan -State Open
        }
    }
    It "Updates the specified scan to mark as resolved" {
        Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1 |
        Resolve-GitHubSecretScan -Resolution 'Used in Tests' -ResolutionComment "Resolve-GitHubSecretScan unit test" -Number 1
        $Result = Get-GitHubSecretScan -RepositoryName CustomPowerShellForGitHub -Number 1
        $Result | Should -Not -BeNullOrEmpty
        $Result | Should -HaveCount 1
        $Result.number | Should -Be 1
        $Result.state | Should -Be "resolved"
    }
}

Describe "Publish-GitHubRelease" {
    BeforeAll {
        filter Initialize-Test
        {
            Get-GitHubRelease -RepositoryName $Script:RepositoryName -OwnerName $Script:DefaultOwner | Where-Object -Property name -EQ "test-release" |
            ForEach-Object {
                $splat = @{
                    UriFragment  = "repos/$Script:DefaultOwner/$Script:RepositoryName/releases/$($_.id)"
                    Method       = "Delete"
                }
                Invoke-GHRestMethod @splat
            }
            git -C $PSScriptRoot tag --list "test-tag" | ForEach-Object  {
                git -C $PSScriptRoot tag --delete "test-tag"
            }
        }
        Initialize-Test
    }
    It "Creates a new release" {
        $Splat = @{
            RepositoryName = $Script:RepositoryName
            OwnerName      = $Script:DefaultOwner
            TagName        = "test-tag"
            BranchName     = "development"
            Name           = "test-release"
        }
        $Result = Publish-GitHubRelease @Splat
        $Result | Should -Not -BeNullOrEmpty
        $Result.id | Should -Not -BeNullOrEmpty
        $Result.name | Should -Be "test-release"
        $Result.tag_name | Should -Be "test-tag"
    }
    AfterAll {
        Initialize-Test
    }
}
