# Subsets the OFL font files from @fontsource packages to Arabic / Latin + digits + punctuation, WOFF2.
import sys, os, io
from fontTools.ttLib import TTFont
from fontTools import subset
from fontTools.varLib import instancer
NM = sys.argv[1]; OUT = sys.argv[2]
AR = "U+0600-061F,U+0621-0652,U+0660-066D,U+0670,U+067E,U+0686,U+06A4,U+06AF,U+06CC,U+200C-200F,U+FD3E-FD3F,U+FEFF,U+0020,U+00A0,U+00AB,U+00BB,U+2010-2014,U+2026"
LA = "U+0020-007E,U+00A0-00BB,U+00D7,U+00F7,U+2013-2014,U+2018-201E,U+2022,U+2026,U+2032-2033,U+20AC,U+2122,U+2190-2193,U+2212,U+2605,U+FEFF"
def parse(r):
    out=[]
    for p in r.split(','):
        a=p[2:].split('-'); s=int(a[0],16); e=int(a[1],16) if len(a)>1 else s; out+=range(s,e+1)
    return out
JOBS = [
 # (src, out, ranges, axis-limits)
 ("@fontsource-variable/readex-pro/files/readex-pro-arabic-wght-normal.woff2","readex-ar.woff2",AR,{"wght":(400,600)}),
 ("@fontsource-variable/readex-pro/files/readex-pro-latin-wght-normal.woff2","readex-la.woff2",LA,{"wght":(400,600)}),
 ("@fontsource-variable/alexandria/files/alexandria-arabic-wght-normal.woff2","alexandria-ar.woff2",AR,{"wght":(200,900)}),
 ("@fontsource-variable/alexandria/files/alexandria-latin-wght-normal.woff2","alexandria-la.woff2",LA,{"wght":(200,900)}),
 ("@fontsource-variable/noto-naskh-arabic/files/noto-naskh-arabic-arabic-wght-normal.woff2","naskh-ar.woff2",AR,{"wght":(500,700)}),
 ("@fontsource-variable/baloo-bhaijaan-2/files/baloo-bhaijaan-2-arabic-wght-normal.woff2","baloo-ar.woff2",AR,{"wght":(500,800)}),
 ("@fontsource-variable/baloo-bhaijaan-2/files/baloo-bhaijaan-2-latin-wght-normal.woff2","baloo-la.woff2",LA,{"wght":(500,800)}),
 ("@fontsource-variable/rubik/files/rubik-arabic-wght-normal.woff2","rubik-ar.woff2",AR,{"wght":(400,600)}),
 ("@fontsource-variable/rubik/files/rubik-latin-wght-normal.woff2","rubik-la.woff2",LA,{"wght":(400,600)}),
 ("@fontsource-variable/fraunces/files/fraunces-latin-wght-normal.woff2","fraunces-la.woff2",LA,{"wght":(300,600)}),
 ("@fontsource/instrument-serif/files/instrument-serif-latin-400-normal.woff2","instrument-la.woff2",LA,None),
 ("@fontsource/instrument-serif/files/instrument-serif-latin-400-italic.woff2","instrument-la-italic.woff2",LA,None),
]
for w in (300,400,500,600):
    JOBS.append((f"@fontsource/ibm-plex-sans-arabic/files/ibm-plex-sans-arabic-arabic-{w}-normal.woff2",f"plex-ar-{w}.woff2",AR,None))
    JOBS.append((f"@fontsource/ibm-plex-sans-arabic/files/ibm-plex-sans-arabic-latin-{w}-normal.woff2",f"plex-la-{w}.woff2",LA,None))
for src,out,rng,ax in JOBS:
    f=TTFont(os.path.join(NM,src))
    o=subset.Options(); o.flavor='woff2'; o.layout_features=['*']; o.name_IDs=['*']; o.name_languages=['*']; o.notdef_outline=True; o.hinting=False; o.desubroutinize=True
    s=subset.Subsetter(o); s.populate(unicodes=parse(rng)); s.subset(f)
    if ax and 'fvar' in f:
        f=instancer.instantiateVariableFont(f,ax)
    p=os.path.join(OUT,out); f.flavor='woff2'; f.save(p)
    print(f"{out:28s} {os.path.getsize(p)/1024:6.1f} KB")
