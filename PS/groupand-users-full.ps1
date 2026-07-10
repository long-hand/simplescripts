<#
.SYNOPSIS
Enterprise RBAC Discovery and Graphviz Generator

# FEATURES

Phase 1:

* Enumerate folder ACLs once
* Build ACL index

Phase 2:

* Enumerate AD groups
* Count enabled users
* Match groups to ACL index

# OUTPUTS

ACL_Index.csv
Group_Summary.csv
RBAC_Detail.csv
RBAC_Graph.dot
RBAC_Graph.svg
RBAC_Graph.png

# REQUIREMENTS

RSAT ActiveDirectory Module
Graphviz (optional)
#>

#--------------------------------------------------

# CONFIGURATION

#--------------------------------------------------

Import-Module ActiveDirectory

$GroupOU = "dc=fp,dc=local"
$UserOU = "dc=fp,dc=local"
$DistGroup="CN=CIF,OU=DisributionGroups,OU=Cyprus Users,DC=fp,DC=local"
#ou=Departments,ou=Cyprus,ou=Locations
$ScanRoots = @(
"D:\CIF"
)

#$OutputPath = "c:\HOME\avolkov\Documents\Graphviz\"
$OutputPath = "D:\HOME\avolkov\Documents\Graphviz\"

$GraphvizExe = "C:\Program Files\Graphviz\bin\dot.exe"

New-Item -Path $OutputPath -ItemType Directory -Force | Out-Null

$VisitedGroups = @{}

#$groupmembers = Get-ADgroup -Filter {Name -eq $DistGroup}|Get-ADGroupMember
#Get-ADPrincipalGroupMembership username | select name


function Get-NestedGroupStructure
{
    param(
        [string]$GroupName,
        [string]$ParentGroup = $null
    )
    if($VisitedGroups.ContainsKey($GroupName))
{
    Write-Host "$GroupName has loops"
    return
}

$VisitedGroups[$GroupName] = $true
    try
    {
        $Members = Get-ADGroupMember $GroupName

        foreach($Member in $Members)
        {
            if($Member.objectClass -eq "group")
            {
                $NestedRelations.Add(
                    [PSCustomObject]@{
                        ParentGroup = $GroupName
                        ChildGroup  = $Member.Name
                    }
                )
                Write-Host "Get parent $GroupName for $($Member.SamAccountName) "

                Get-NestedGroupStructure `
                    -GroupName $Member.SamAccountName `
                    -ParentGroup $GroupName
            }

            elseif($Member.objectClass -eq "user")
            {
                 $UserRelations.Add(
                    [PSCustomObject]@{
                        GroupName = $GroupName
                        UserName  = $Member.SamAccountName
                    }
                )
            }
            
        }
    }
    catch{}
}

#--------------------------------------------------

# PHASE 1

# ACL DISCOVERY (SCAN ONCE)

#--------------------------------------------------

Write-Host "Phase 1 - ACL Discovery" -ForegroundColor Cyan

$AclIndex = [System.Collections.Generic.List[Object]]::new()

foreach ($Root in $ScanRoots)
{
Write-Host "Scanning $Root"


$Folders = Get-ChildItem `
    -Path $Root `
    -Directory `
    -Recurse `
    -Depth 0 `
    -ErrorAction SilentlyContinue

foreach ($Folder in $Folders)
{
    try
    {
        $Acl = Get-Acl $Folder.FullName

        foreach ($Ace in $Acl.Access)
        {
        if ($Ace.IdentityReference.Value -notin @("BUILTIN\Administrators", "NT AUTHORITY\SYSTEM" , "BUILTIN\Administrator", "CREATOR OWNER" ) ) {
            $AclIndex.Add(
                [PSCustomObject]@{
                    Folder      = $Folder.FullName
                    Identity    = $Ace.IdentityReference.Value
                    Rights      = $Ace.FileSystemRights
                    AccessType  = $Ace.AccessControlType
                    Inherited   = $Ace.IsInherited
                }
            )
            }
        }
    }
    catch {}
}


}

$AclIndex |
Export-Csv `    "$OutputPath\ACL_Index.csv"`
-NoTypeInformation

Write-Host "ACL Index Complete"

#--------------------------------------------------

# PHASE 2

# GROUP ANALYSIS

#--------------------------------------------------

Write-Host "Phase 2 - Group Analysis" -ForegroundColor Cyan

$Groups = Get-ADGroup `    -SearchBase $GroupOU -LDAPFilter "(groupType:1.2.840.113556.1.4.803:=2147483648)"

$GroupSummary = [System.Collections.Generic.List[Object]]::new()
$RBACDetail   = [System.Collections.Generic.List[Object]]::new()

$NestedRelations = [System.Collections.Generic.List[Object]]::new()
$UserRelations   = [System.Collections.Generic.List[Object]]::new()

foreach ($Group in $Groups)
{
Write-Host "Analyzing $($Group.Name)"

Get-NestedGroupStructure `
    -GroupName $Group.SamAccountName


try
{
    $EnabledCount =
        (
            Get-ADGroupMember `
                $Group `
                -Recursive |
            Where-Object objectClass -eq "user" |
            ForEach-Object {
                Get-ADUser `
                    $_.SamAccountName `
                    -Properties Enabled
            } |
            Where-Object Enabled
        ).Count
}
catch
{
    $EnabledCount = 0
  
}


$GroupSummary.Add(
    [PSCustomObject]@{
        GroupName   = $Group.Name
        Users       = $EnabledCount
    }
)

$Matches =
    $AclIndex |
    Where-Object {

        $_.Identity -match
        "(^|\\)$([regex]::Escape($Group.Name))$"
    }

foreach ($Match in $Matches)
{
    $RBACDetail.Add(
        [PSCustomObject]@{
            Group      = $Group.Name
            Users      = $EnabledCount
            Folder     = $Match.Folder
            Rights     = $Match.Rights
            Inherited  = $Match.Inherited
        }
    )
}

}

#User

Get-ADUser -SearchBase $UserOU -Filter "Enabled -eq 'True'" |
ForEach-Object {
    $UserName = $_.SamAccountName
    Write-Host "Analyzing $($UserName)"

$Matches =
    $AclIndex |
    Where-Object {

        $_.Identity -match
        "(^|\\)$([regex]::Escape($UserName))$"
    }

foreach ($Match in $Matches)
{
    $RBACDetail.Add(
        [PSCustomObject]@{
            Group      = $UserName
            Users      = -1
            Folder     = $Match.Folder
            Rights     = $Match.Rights
            Inherited  = $Match.Inherited
        }
    )
}

    }

$NestedRelations |
Export-Csv `
"$OutputPath\NestedGroups.csv" `
-NoTypeInformation

$UserRelations |
Export-Csv `
"$OutputPath\UserGroups.csv" `
-NoTypeInformation

$GroupSummary |
Export-Csv `    "$OutputPath\Group_Summary.csv"`
-NoTypeInformation

$RBACDetail |
Export-Csv `    "$OutputPath\RBAC_Detail.csv"`
-NoTypeInformation

#--------------------------------------------------

# GRAPHVIZ

#--------------------------------------------------

Write-Host "Generating Graphviz"

$Dot = New-Object System.Text.StringBuilder

[void]$Dot.AppendLine("digraph RBAC {")
[void]$Dot.AppendLine("rankdir=LR;")
[void]$Dot.AppendLine("splines=true;")
[void]$Dot.AppendLine("overlap=false;")
[void]$Dot.AppendLine("concentrate=true;")

[void]$Dot.AppendLine(
'node [shape=box style=filled fillcolor=lightblue]'
)

#foreach ($Group in $GroupSummary)
#{
#$Label = "$($Group.GroupName)\nUsers: $($Group.Users)"

#[void]$Dot.AppendLine(

#"`"$($Group.GroupName)`" [label=`"$Label`"];"
#)
#}

foreach($Relation in $NestedRelations)
{
    [void]$Dot.AppendLine(
        " `"$($Relation.ChildGroup)`" ->  `"$($Relation.ParentGroup)`"  [color=blue penwidth=2];"
    )
}

foreach ($Entry in $RBACDetail)
{
$FolderNode = $Entry.Folder
$Permission = $Entry.Rights.ToString()
$GroupName =   $Entry.Group
$Users = $Entry.Users

switch -Regex ($Permission)
{
    "FullControl" { $Color = "red" }
    "Modify"      { $Color = "orange" }
    "Write"       { $Color = "yellow" }
    "Read"        { $Color = "green" }
    default       { $Color = "gray" }
}


[void]$Dot.AppendLine(

"`"$($FolderNode)`" [shape=folder fillcolor=white];"
)

if ($Users -lt 0 ) {
  $Label = "$($GroupName)"
  $Fill = " fillcolor=`"yellow`""
}
else
{
$Label = "$($GroupName)\nUsers: $($Users)"
$Fill = ""
}

[void]$Dot.AppendLine(

"`"$($Entry.Group)`" [label=`"$Label`" $Fill];"
)

#exclude Administrators
if ($($Entry.Group) -ne "Administrators" )
{
[void]$Dot.AppendLine(

"`"$($Entry.Group)`" -> `"$($FolderNode)`" [label=`"$Permission`" color=$Color];"

)
}
}

[void]$Dot.AppendLine("}")

$DotPath = "$OutputPath\RBAC_Graph.dot"

$Dot.ToString() |
Set-Content $DotPath

#--------------------------------------------------

# RENDER

#--------------------------------------------------

if (Test-Path $GraphvizExe)
{
& $GraphvizExe   `      -Tsvg `
$DotPath `
-o "$OutputPath\RBAC_Graph.svg"

& $GraphvizExe `
    -Tpng `
    $DotPath `
    -o "$OutputPath\RBAC_Graph.png"

Write-Host "SVG and PNG generated"


}
else
{
Write-Warning "Graphviz not installed"
}

Write-Host "Completed"
