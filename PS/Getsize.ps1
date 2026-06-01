# Set PATH
$Path = "C:\Data"

# Totalsize
$totalSize = (Get-ChildItem -Path $Path -File -Recurse |
              Measure-Object -Property Length -Sum).Sum

Write-Host "Total size: $([math]::Round($totalSize / 1GB, 2)) GB"
Write-Host ""

# Folder size Level 1
Get-ChildItem -Path $Path -Directory | ForEach-Object {
    $folderSize = (Get-ChildItem -Path $_.FullName -File -Recurse |
                   Measure-Object -Property Length -Sum).Sum

    [PSCustomObject]@{
        Folder = $_.Name
        SizeGB = [math]::Round($folderSize / 1GB, 2)
    }
} | Sort-Object SizeGB -Descending | Format-Table -AutoSize


$Path = "C:\Data"

Get-ChildItem -Path $Path -Directory -Recurse | ForEach-Object {
    $size = (Get-ChildItem -Path $_.FullName -File -Recurse |
             Measure-Object Length -Sum).Sum

    [PSCustomObject]@{
        Path   = $_.FullName
        SizeGB = [math]::Round($size / 1GB, 2)
    }
} | Sort-Object SizeGB -Descending

