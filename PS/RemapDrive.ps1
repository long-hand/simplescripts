# Define the old and new target paths
$OldPath = "\\\\server\\data"
$NewPath = "\\fp.local\cy\fpmkt"
#for CIF users
#$NewPath= "\\fp.local\cy\CIF"

# Current logged-in user
$User = $env:USERNAME

# Distribution Group
$DistributionGroup = "DEP-CIF-ALL"

# Check membership
$IsMember = Get-DistributionGroupMember -Identity $DistributionGroup |
    Where-Object { $_.SamAccountName -eq $User }

if ($IsMember) {
    # Write-Host "$User is a member of '$DistributionGroup'." -ForegroundColor Green
    $NewPath= "\\fp.local\cy\CIF"
}
else {
    #Write-Host "$User is NOT a member of '$DistributionGroup'." -ForegroundColor Red
    $NewPath = "\\fp.local\cy\fpmkt"
}




# Create a COM object to handle network drive manipulations
$Network = New-Object -ComObject WScript.Network
$DriveLetters = $Network.EnumNetworkDrives()



# Loop through existing mapped drives to find a match
# Step by 2 because EnumNetworkDrives returns pairs: [0]=Letter, [1]=Path
for ($i = 0; $i -lt $DriveLetters.Count(); $i += 2) {
    $CurrentLetter = $DriveLetters.Item($i)
    $CurrentPath   = $DriveLetters.Item($i + 1)
        
    # Check if the current drive path matches the old server path
    if ($CurrentPath -match $OldPath) {
        
        # 1. Remove the old mapping (Force removal, update user profile)
        $Network.RemoveNetworkDrive($CurrentLetter, $true, $true)
        
        # Pause briefly to allow Windows to release the drive letter
        Start-Sleep -Seconds 1
        # Write-Host "Replace $CurrentLetter $CurrentPath"

        $CurrentPath = $CurrentPath -replace $OldPath,$NewPath 
         
        Write-Host "Replace $CurrentLetter $CurrentPath"    
      
        # 2. Map the new path to the exact same drive letter (Persistent = true)
        $Network.MapNetworkDrive($CurrentLetter, $CurrentPath, $true)
        
        #break
    }
}
