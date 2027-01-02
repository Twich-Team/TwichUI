using System;
using System.IO;
using System.Drawing;

// Compile the supplied bronze painting into three native texture regions.
// x and y are in logical UI units. A fixed clip prevents halo in the opening.
public static class Spearpoint {
 static double Clamp(double x){return Math.Max(0,Math.Min(1,x));}
 static byte B(double x){return (byte)Math.Max(0,Math.Min(255,Math.Round(x)));}
 static Color[,] paint;
 static Color Sample(double x,double y){
    double dy=Math.Abs(y-13);
    // Overscan the track by 0.1 on each edge. The casting layers sit behind this lip.
    double r=5.90, h=8.22;
    double outer=Math.Min(h,(x-.16)*h/12.6);
    double inset= Math.Min(1,Math.Min((outer-dy)/.34, (x-.16)/.34));
    double inner=11.1+4.8*(1-Math.Sqrt(Math.Max(0,1-dy*dy/(r*r))));
    double cover=Math.Max(dy-r,(inner-x)*.8);
    if(inset<0 || cover<0)return Color.Transparent;
    // Exact registration with the source bevels at the two horizontal rails.
    double sy=519+(y-13)*(270.0/h);
    double sx=x<11.1 ? 154+(x-.16)*465/10.94 : x<15.9?619+(x-11.1)*193/4.8:812+(x-15.9)*23.2;
    if(x>=26) sx=1040+(x-26)*1.76;
    Color c=paint[Math.Min(1420,(int)sx),(int)sy];
    double edge=Clamp(Math.Min(inset,cover/.5));
    double f=.60+.4*edge;
    double u=c.R, v=c.G, b=c.B;
    // Antique bronze with dark copper shadows and pale brass rims.
    return Color.FromArgb(255,B((u*.92+2)*f),B((v*.89+u*.018)*f),B((b*.89+u*.065)*f));
 }
 static byte[] Pack(int width,double units,bool center) {
    const int height=64, ss=10;
    byte[] a=new byte[18+width*height*4]; a[2]=2;a[12]=(byte)width;a[13]=(byte)(width>>8);a[14]=height;a[16]=32;a[17]=40;
    for(int j=0;j<height;j++)for(int i=0;i<width;i++){
        double n=0,r=0,g=0,b=0;
        for(int yy=0;yy<ss;yy++) for(int xx=0;xx<ss;xx++){
            double x=(i+(xx+.5)/ss)*units/width;
            double y=(j+(yy+.5)/ss)*26/height;
            Color c=Sample(center?26+x:x,y);
            if(c.A>0){n++;r+=c.R;g+=c.G;b+=c.B;}
        }
        int p=18+4*(j*width+i);
        if(n!=0){a[p]=B(b/n);a[p+1]=B(g/n);a[p+2]=B(r/n);a[p+3]=B(255*n/(ss*ss));}
    }
    return a;
 }
 static void Copy(byte[] s,int sw,int x,byte[] d,int dw,int t) {
    for(int j=0;j<64;j++) Buffer.BlockCopy(s,18+4*(sw*j+x),d,18+4*(dw*j+t),4);
 }
 static void Bleed(byte[] a,int w){
   // Keep straight-alpha filtering free of dark transparent fringes.
   byte[] tmp=(byte[])a.Clone();
   for(int y=0;y<64;y++)for(int x=0;x<w;x++){
     int pos=18+4*(x+y*w);if(a[pos+3]!=0)continue;
     int best=100, n=-1;
     for(int k=Math.Max(y-3,0);k<Math.Min(y+4,64);k++)for(int j=Math.Max(0,x-3);j<Math.Min(w,x+4);j++){
        int q=18+4*(j+k*w);int ds=(x-j)*(x-j)+(y-k)*(y-k);
        if(tmp[q+3]>0 && ds<best){best=ds;n=q;}
     }
     if(n>=0)Buffer.BlockCopy(tmp,n,a,pos,3);
   }
 }
 public static void Export(string source,string output) {
   Directory.CreateDirectory(output);
   using(Bitmap art=new Bitmap(source)){
      if(art.Width!=1536||art.Height!=1024)throw new InvalidDataException("Wrong source dimensions.");
      paint=new Color[1536,1024];
      for(int y=245;y<795;y++)for(int x=150;x<1425;x++)paint[x,y]=art.GetPixel(x,y);
   }
   byte[] l=Pack(64,26,false),m=Pack(512,204,true),r=(byte[])l.Clone();
   Bleed(l,64);Bleed(m,512);
   for(int i=0;i<64;i++)Copy(l,64,i,r,64,63-i);
   for(int i=0;i<3;i++){Copy(l,64,63,m,512,i);Copy(l,64,63,m,512,511-i);}
   File.WriteAllBytes(Path.Combine(output,"left.tga"),l);
   File.WriteAllBytes(Path.Combine(output,"rail.tga"),m);
   File.WriteAllBytes(Path.Combine(output,"right.tga"),r);
 }
}