param([string]$Only)
$ErrorActionPreference = 'Stop'
$backendRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$source = Join-Path $backendRoot 'docs/hoc-backend'
$destination = Join-Path $backendRoot '.local/learning-doc-review'
New-Item -ItemType Directory -Path $destination -Force | Out-Null
$word = New-Object -ComObject Word.Application
if ($word.Documents.Count -gt 0) { throw 'Unexpected documents in the new Word instance; not touching user documents.' }
$word.Visible = $false
$word.DisplayAlerts = 0
try {
    $files = Get-ChildItem -LiteralPath $source -Filter '*.docx' | Sort-Object Name
    if ($Only) { $files = $files | Where-Object { $_.Name -like $Only } }
    foreach ($file in $files) {
        $document = $null
        try {
            Write-Output ('Opening ' + $file.Name)
            $missing = [Type]::Missing
            $document = $word.Documents.OpenNoRepairDialog($file.FullName, $false, $true, $false, $missing, $missing, $false, $missing, $missing, 0, $missing, $false, $true, $missing, $true)
            Write-Output ('Paginating ' + $file.Name)
            $document.Repaginate()
            $pdf = Join-Path $destination ($file.BaseName + '.pdf')
            Write-Output ('Exporting ' + $file.Name)
            $document.ExportAsFixedFormat($pdf, 17)
            $pages = $document.ComputeStatistics(2)
            Write-Output ($file.Name + ': ' + $pages + ' pages')
        } finally {
            if ($document) { $document.Close(0); [System.Runtime.InteropServices.Marshal]::ReleaseComObject($document) | Out-Null }
        }
    }
} finally {
    $word.Quit()
    [System.Runtime.InteropServices.Marshal]::ReleaseComObject($word) | Out-Null
}
