$ErrorActionPreference='Stop'
$dir=(Resolve-Path .\dist).Path
$name="道藏书阁图解使用手册"
$w=New-Object -ComObject Word.Application
$w.Visible=$false
$w.DisplayAlerts=0
try {
 $doc=$w.Documents.Open("$dir\$name.docx",$false,$true,$false)
 $doc.Repaginate()
 Write-Output $doc.ComputeStatistics(2)
 $doc.ExportAsFixedFormat("$dir\$name.pdf",17,$false,0,0,1,100,0,$true,$true,1,$true,$true,$false)
} finally {
 if($doc){$doc.Close(0)}
 $w.Quit()
}
