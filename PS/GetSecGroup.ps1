Import-Module ActiveDirectory


$DeptName = "MyDeptName"
$GroupName = "SG-".$DeptName

$OU = "OU=Groups,DC=company,DC=local"

$Group = Get-ADGroup `
    -LDAPFilter "(&(objectClass=group)(sAMAccountName=MySecurityGroup)(groupType:1.2.840.113556.1.4.803:=2147483648))" `
    -SearchBase $OU `
    -ErrorAction SilentlyContinue

if ($Group) {
    Write-Host "Security Group found"
}
else {
    Write-Host "Security Group not found"
}
