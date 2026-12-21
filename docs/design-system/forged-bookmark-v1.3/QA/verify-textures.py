"""Offline asset verification; requires Python 3 and ImageMagick."""
from pathlib import Path
import hashlib, json, struct, subprocess
root=Path(__file__).resolve().parents[1]
textures={}
for state in ("outline","filled"):
    for n in (16,32,64):
        stem=f"list_marker_{state}_{n}"
        p=root/"Textures"/"Controls"/f"{stem}.tga"
        png=root/"PNG"/"Controls"/f"{stem}.png"
        d=p.read_bytes()
        header=struct.unpack("<BBBHHBHHHHBB",d[:18])
        assert header==(0,0,2,0,0,0,0,0,n,n,32,40), (p,header)
        assert len(d)==18+4*n*n
        raw=d[18:]
        alpha=raw[3::4]
        assert all(alpha[i]==0 for i in (0,n-1,n*(n-1),n*n-1))
        assert min(alpha)==0 and max(alpha)>=240
        center=alpha[(n//2)*n+n//2]
        assert (center<16 if state=="outline" else center>230)
        def pixels(path):
            return subprocess.check_output(["magick",str(path),"-alpha","on","-depth","8","RGBA:-"])
        assert pixels(p)==pixels(png), stem
        textures[f"Controls/{stem}"]={
            "file":p.relative_to(root).as_posix(),"png":png.relative_to(root).as_posix(),
            "width":n,"height":n,"format":"uncompressed 32-bit straight-alpha TGA (8-bit alpha, top-left)",
            "alphaMin":min(alpha),"alphaMax":max(alpha),"centerAlpha":center,
            "sha256":hashlib.sha256(d).hexdigest(),"bytes":len(d)
        }
        print(f"PASS {stem}: {n}x{n}; 32bpp RGBA; center alpha={center}; exact PNG/TGA pixel parity")
manifest={
    "name":"TwichUI Forged Bookmark","version":"1.3",
    "supplements":["TwichUI Design System v1.0","Component Refinement Textures v1.1","Design System Expansion v1.2"],
    "status":"Offline format, alpha, silhouette and decoded pixel parity verified; native rendering pending.",
    "runtimeBytes":sum(x["bytes"] for x in textures.values()),"textures":textures,
    "membership":{"notListed":"Controls/list_marker_outline_{16,32,64}","inList":"Controls/list_marker_filled_{16,32,64}"},
    "interaction":"Use shared hover/focus/pressed/disabled states independently of membership.",
    "sourceSelection":"Choose size based on effective physical pixel extent; 16 compact, 32 ordinary, 64 large. Use square aspect ratio."
}
(root/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("PASS all six textures; native client verification not performed.")
