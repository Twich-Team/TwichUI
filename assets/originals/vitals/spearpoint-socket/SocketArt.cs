using System;
using System.IO;
using System.Drawing;

// Compile the square master into the existing 26-unit left slice. Output is straight-alpha BGRA.
public static class SocketArt {
 static int Byte(double x){return (int)Math.Round(Math.Max(0,Math.Min(255,x)));}
 static double Limit(double x){return Math.Min(1,Math.Max(0,x));}
 static double Edge(double c,double r,double cut){return Math.Min(r,(2*r-cut)/c);}
 static Color Sample(Bitmap b,double x,double y){
    double u=x-11,v=y-13, a=Math.Abs(u),d=Math.Abs(v),n=Math.Max(a,d);
    if(n<7||n>11)return Color.Transparent;
    double c=(a+d)/n,outer=Edge(c,11,2.75),inner=Edge(c,8.48,1.75);
    double t=(outer-n)/(outer-inner);
    if(t<0||t>1)return Color.Transparent;
    double or=Edge(c,587,201),ir=Edge(c,508,161);
    double r=or+(ir-or)*t;
    Color p=b.GetPixel((int)(627+u*r/n),(int)(625+v*r/n));
    double k=Limit((double)p.A/238);
    return Color.FromArgb(255,Byte(22+k*(p.R*.90-22)),Byte(13+k*(p.G*.91-13)),Byte(7+k*(p.B*.92+p.R*.044-7)));
 }
 public static void Make(string master,string rail,string output){
    var m=File.ReadAllBytes(rail);
    if(m.Length!=131090||m[2]!=2||m[17]!=40||m[16]!=32||m[13]!=2)throw new InvalidDataException("Expected Spearpoint rail v1");
    const int ss=10;
    byte[] z=new byte[18+64*64*4];
    z[2]=2;z[12]=64;z[14]=64;z[16]=32;z[17]=40;
    using(Bitmap art=new Bitmap(master)){
      if(art.Width!=1254||art.Height!=1254)throw new InvalidDataException("Unexpected source");
      for(int j=0;j<64;j++)for(int i=0;i<64;i++){
        int pos=18+(64*j+i)*4,src=18+512*4*j;
        if(i>=55){Buffer.BlockCopy(m,src+4*(i-55),z,pos,4);continue;}
        double a=0,r=0,g=0,b=0;
        for(int yy=0;yy<ss;yy++)for(int xx=0;xx<ss;xx++){
           double x=(i+(xx+.5)/ss)*26/64,y=(j+(yy+.5)/ss)*26/64;
           Color p=Sample(art,x,y);
           if(p.A>0){r+=p.R;g+=p.G;b+=p.B;a++;}
           else if(x>=20.55){
              double q=m[src+3]/255.0; a+=q; r+=q*m[src+2];g+=q*m[src+1];b+=q*m[src];
           }
        }
        if(a>0){
          z[pos]=(byte)Byte(b/a);z[pos+1]=(byte)Byte(g/a);z[pos+2]=(byte)Byte(r/a);z[pos+3]=(byte)Byte(a*255/(ss*ss));
        }
      }
    }
    for(int j=0;j<64;j++)for(int i=0;i<55;i++){
       int p=18+4*(i+j*64);if(z[p+3]!=0)continue;
       int best=100,from=-1;
       for(int v=Math.Max(0,j-3);v<Math.Min(64,j+4);v++)for(int u=Math.Max(0,i-3);u<Math.Min(64,i+4);u++){
         int ds=(v-j)*(v-j)+(u-i)*(u-i),k=18+4*(v*64+u);
         if(z[k+3]!=0&&ds<best){best=ds;from=k;}
       }
       if(from>=0)Buffer.BlockCopy(z,from,z,p,3);
    }
    for(int j=0;j<64;j++){
       for(int i=0;i<3;i++)Buffer.BlockCopy(m,18+512*4*j,z,18+4*(j*64+63-i),4);
       for(int n=0;n<4;n++)if(z[18+4*(64*j+63)+n]!=m[18+512*4*j+n])throw new Exception("Seam");
    }
    File.WriteAllBytes(output,z);
 }
}