# CSV file containing source folders
$csvFile = "d:\home\avolkov\\CSV\folders.csv"

# Root destination folder
$destinationRoot = "d:\CIF\"

# Read CSV
$folders = Import-Csv $csvFile

foreach ($item in $folders) {

    $source = $item.SourceFolder

    if (-not (Test-Path $source)) {
        Write-Warning "Source folder does not exist: $source"
        continue
    }

    # Get source folder name
    $folderName = Split-Path $source -Leaf

    # Example:
    # Customer_1001_Backup -> 1001
    # Adjust this logic to match your naming convention
    if ($folderName -match '^Customer_(.*?)_Backup$') {
        $targetFolderName = $matches[1]
    }
    else {
        # If pattern doesn't match, use the whole folder name
        $targetFolderName = $folderName
    }

    $destination = Join-Path $destinationRoot $targetFolderName

    # Create destination folder if needed
    if (!(Test-Path $destination)) {
        New-Item -ItemType Directory -Path $destination | Out-Null
    }

    Write-Host "Copying:"
    Write-Host "  Source      : $source"
    Write-Host "  Destination : $destination"
#copy:DATO /z /e /ndl /np /nfl
   robocopy `
        "$source" `
        "$destination" `
        /E `
        /COPY:DATO `
        /Z `
        /R:2 `
        /W:5 `
        /MT:16 `
        /NP `
        /NFL `
        /NDL

    $rc = $LASTEXITCODE

    if ($rc -le 7) {
        Write-Host "Success (Robocopy exit code: $rc)" -ForegroundColor Green
    }
    else {
        Write-Warning "Robocopy failed (Exit code: $rc)"
    }
}