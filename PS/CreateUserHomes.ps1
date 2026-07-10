#
# 
# Create Home folders and set local permissions
#

Import-Module ActiveDirectory
#Variables
$RootFolder = "D:\HOME"
$OU = "ou=Departments,ou=Cyprus,ou=Locations,dc=fp,dc=local"
$NBDOMAIN="FP"
$QUOTATPL="100 MB Limit"

#Setup root homes folder
if (-not (Test-Path ${RootFolder})) {
    New-Item -ItemType Directory -Path ${RootFolder} | Out-Null
     icacls ${RootFolder} /inheritance:r
    icacls ${RootFolder} /grant:r "BUILTIN\Administrators:(OI)(CI)(F)" "SYSTEM:(OI)(CI)(F)"
#    icacls ${RootFolder} /grant "Authenticated Users:(AD)" 
#    icacls ${RootFolder} /grant "Authenticated Users:(REA,RA,X,RD)"
    icacls ${RootFolder} /grant "Authenticated Users:(REA,RA,X)"
    icacls ${RootFolder} /grant "CREATOR OWNER:(OI)(CI)(IO)(F)"
}

# Scan active users in OU and create home if not exists
Get-ADUser -SearchBase $OU -Filter "Enabled -eq 'True'" |
ForEach-Object {
    $UserName = $_.SamAccountName
    $Folder = Join-Path ${RootFolder} $UserName
    if (-not (Test-Path ${Folder})) {
        New-Item -ItemType Directory -Path ${Folder} | Out-Null
        icacls ${Folder} /inheritance:r | Out-Null
        icacls ${Folder} /grant:r "${NBDOMAIN}\${UserName}:(OI)(CI)(F)"  
        icacls ${Folder} /grant:r "BUILTIN\Administrators:(OI)(CI)(F)"
        icacls ${Folder} /grant:r "SYSTEM:(OI)(CI)(F)" | Out-Null
        icacls ${Folder} /setowner "${NBDOMAIN}\${UserName}" | Out-Null
        Write-Host "${Folder} has been created"
    }
    $currentquota=get-fsrmquota -path "${Folder}" -erroraction SilentlyContinue
    if (-not $currentquota ) {
    new-fsrmquota -path "${Folder}" -Description "limit usage based on template $QUOTATPL" -Template "$QUOTATPL"
    }
}
