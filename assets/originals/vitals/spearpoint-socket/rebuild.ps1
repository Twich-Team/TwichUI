$ErrorActionPreference='Stop'
$src=$PSScriptRoot
Add-Type -Path "$src\SocketArt.cs" -ReferencedAssemblies System.Drawing,System.Drawing.Common,System.Drawing.Primitives,System.Private.Windows.GdiPlus,System.Private.Windows.Core,System.ComponentModel.Primitives
$out=Join-Path ([IO.Path]::GetTempPath()) ("socket-"+[guid]::NewGuid().ToString('N')+".tga")
[SocketArt]::Make("$src\bronze-socket.png","$src\rail-reference.tga",$out)
if((Get-FileHash -LiteralPath $out).Hash -ne (Get-FileHash -LiteralPath "$src\..\runtime\!!!TwichUI\media\vitals\spearpoint\socket-left.tga").Hash){throw 'Rebuild differs'}
"Verified identical asset at $out"