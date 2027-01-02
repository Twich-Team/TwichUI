$ErrorActionPreference='Stop'
$outDir=Join-Path ([IO.Path]::GetTempPath()) ('Spearpoint-'+[guid]::NewGuid().ToString('N'))
Add-Type -Path "$PSScriptRoot\Spearpoint.cs" -ReferencedAssemblies System.Drawing,System.Drawing.Common,System.Drawing.Primitives,System.Private.Windows.GdiPlus,System.Private.Windows.Core,System.ComponentModel.Primitives
[Spearpoint]::Export("$PSScriptRoot\bronze.png",$outDir)
foreach($name in 'left.tga','rail.tga','right.tga'){
  $expected=(Get-FileHash -LiteralPath "$PSScriptRoot\..\runtime\!!!TwichUI\media\vitals\spearpoint\$name" -Algorithm SHA256).Hash
  if((Get-FileHash -LiteralPath "$outDir\$name" -Algorithm SHA256).Hash -ne $expected){throw "Mismatch $name"}
}
"Three textures verified in $outDir"