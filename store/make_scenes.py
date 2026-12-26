"""Draws the pictures behind each duty, on the welcome page and on the widget.

One landscape at five times of day. File names match the DutyType enum.
Run from the repository root: python store/make_scenes.py
"""
import random
import re
import xml.etree.ElementTree as ET
from pathlib import Path

OUT=Path("assets/scenes")
W,H=1000,1132
def pill(x,y,w,h,c,o=1): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{h/2}" fill="{c}" opacity="{o}"/>'
def cloud(x,y,s,c,o=1): return pill(x,y,190*s,44*s,c,o)+pill(x+60*s,y+56*s,230*s,44*s,c,o)
def circ(x,y,r,c,o=1): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}" opacity="{o}"/>'
def path(d,c,o=1): return f'<path d="{d}" fill="{c}" opacity="{o}"/>'
def tree(x,y,s,leaf,shade,trunk):
    return (f'<g transform="translate({x} {y}) scale({s})"><rect x="-9" y="-110" width="18" height="125" rx="6" fill="{trunk}"/>'
      f'<rect x="-62" y="-290" width="124" height="210" rx="62" fill="{leaf}"/><path d="M0-290A62 62 0 0 1 62-228V-142A62 62 0 0 1 0-80Z" fill="{shade}"/></g>')
def birds(pts,c): return ''.join(f'<path d="M{x-26*s} {y-8*s}Q{x-12*s} {y-20*s} {x} {y}Q{x+12*s} {y-20*s} {x+26*s} {y-8*s}" fill="none" stroke="{c}" stroke-width="{6*s}" stroke-linecap="round"/>' for x,y,s in pts)
# x, width, wall top, gable
TOWN=[(470,92,690,1),(572,78,610,0),(660,110,700,1),(780,84,650,0),(874,100,715,1)]
def town(wall,side,roof,win,lit,pat):
    o='';n=0
    for x,w,t,g in TOWN:
        o+=f'<rect x="{x}" y="{t}" width="{w}" height="{900-t}" fill="{wall}"/><rect x="{x+w*.62}" y="{t}" width="{w*.38}" height="{900-t}" fill="{side}"/>'
        o+=f'<path d="M{x-12} {t+2}L{x+w/2} {t-52}L{x+w+12} {t+2}Z" fill="{roof}"/>' if g else f'<rect x="{x-7}" y="{t-14}" width="{w+14}" height="18" rx="6" fill="{roof}"/>'
        for r in range(3 if t<670 else 2):
            for k in (0,1):
                o+=f'<rect x="{x+w*(.17+.42*k):.0f}" y="{t+26+r*52}" width="{w*.24:.0f}" height="30" rx="5" fill="{lit if pat[n%len(pat)]=="1" else win}"/>';n+=1
    return o
FAR="M0 640C120 560 230 560 350 625S600 700 720 610S920 560 1000 600V1132H0Z"
MID="M0 740C160 660 300 690 450 760S800 820 1000 730V1132H0Z"
NEAR="M0 850C200 780 380 800 560 850S860 880 1000 835V1132H0Z"
FRONT="M0 1010C220 950 420 985 620 1025S880 1050 1000 1000V1132H0Z"
ROAD="M690 862C640 900 470 905 455 950S640 1010 560 1132H330C420 1030 330 1000 370 945S580 890 660 858Z"
S={}
S['morning']=dict(sky=('#FFF3D0','#FFB98C'),sun=(300,560,105,'#FFF9E6','#FFFFFF'),
 cl=[(560,190,1.1,'#FFFFFF',.8),(90,300,.8,'#FFFFFF',.6)],far='#F4A27C',mid='#C98A6B',near='#7E9A6B',front='#4F7355',road='#F6D9A8',
 town=('#FFF1DA','#F0CFAE','#B8583F','#D9A98A','#FFC857','0100001000'),tree=('#5F8A62','#4A7352','#6B4A35'),birds=('#8A5240',[(690,400,1),(770,440,.8),(620,460,.7)]))
S['day']=dict(sky=('#DFF3FD','#F7FCFF'),sun=(690,230,95,'#FFC857','#FFE9B0'),
 cl=[(110,190,1.25,'#FFFFFF',1),(640,430,1,'#FFFFFF',1),(90,480,.7,'#FFFFFF',.9)],far='#A9D6C8',mid='#7DBE9A',near='#58A678',front='#37845F',road='#F3E6C4',
 town=('#FFFFFF','#DCE9F0','#E0705A','#8FC1DC','#8FC1DC','0'),tree=('#3F9168','#2F7A57','#74533C'),birds=None)
S['evening']=dict(sky=('#7A3B69','#FFB56B'),sun=(590,560,125,'#FFDD8A','#FFD08A'),
 cl=[(100,230,1.1,'#F2896B',.75),(650,330,.9,'#F7A072',.7)],far='#A64D66',mid='#7B3B5C',near='#5A2F52',front='#3B2142',road='#E98F6E',
 town=('#8E4562','#6B3355','#3B2142','#4A2748','#FFC857','0110100110'),tree=('#48284A','#381F3E','#2B1733'),birds=('#4A2045',[(250,470,1),(330,430,.8),(180,500,.7)]))
S['night']=dict(sky=('#0E1338','#3A4690'),sun=None,
 cl=[(80,430,.9,'#59659F',.45),(620,470,.8,'#59659F',.4)],far='#2C3674',mid='#222A60',near='#1A2150',front='#10153A',road='#38438A',
 town=('#333D80','#283169','#10153A','#1A2150','#FFC857','1101011011'),tree=('#1B3350','#142743','#0C1130'),birds=None)
S['off']=dict(sky=('#FBF6E3','#F3EBCB'),sun=(560,330,90,'#FFD98A','#FFEFC4'),
 cl=[(330,170,.9,'#FFFFFF',.95),(620,470,.7,'#FFFFFF',.9)],far='#C9D9B0',mid='#A9C48E',near='#86AC73',front='#5F8C5A',road=None,town=None,tree=None,birds=None)
def hammock():
    t='';trunk='#7A5740'
    for x,sx in((130,1),(870,-1)):
        t+=f'<g transform="translate({x} 0) scale({sx} 1)"><path d="M-30 1060C-14 960-18 700-20 480H26C24 700 24 960 44 1060Z" fill="{trunk}"/><path d="M8 480H26C24 700 24 960 44 1060H22C12 960 10 700 8 480Z" fill="#634531"/></g>'
    t+='<g fill="#5B8F5E"><rect x="-190" y="250" width="470" height="150" rx="75"/><rect x="-120" y="130" width="330" height="150" rx="75"/><rect x="-160" y="370" width="380" height="140" rx="70"/><rect x="730" y="270" width="470" height="150" rx="75"/><rect x="800" y="150" width="330" height="150" rx="75"/><rect x="770" y="390" width="380" height="140" rx="70"/></g>'
    t+='<g fill="#477A50"><rect x="-190" y="330" width="380" height="80" rx="40"/><rect x="-160" y="440" width="300" height="70" rx="35"/><rect x="810" y="350" width="390" height="80" rx="40"/><rect x="860" y="460" width="290" height="70" rx="35"/></g>'
    t+='<ellipse cx="500" cy="1052" rx="250" ry="20" fill="#4B774B" opacity=".55"/>'
    t+='<g stroke="#FFF7E3" stroke-width="7" stroke-linecap="round"><path d="M148 735L262 815M148 735L250 838M852 735L738 815M852 735L750 838"/></g>'
    t+='<path d="M250 805C340 870 660 870 750 805C740 960 640 1000 500 1000S260 960 250 805Z" fill="#F2896B"/>'
    t+='<g fill="none" stroke="#FFC857" stroke-width="20"><path d="M262 868C350 925 650 925 738 868"/><path d="M300 935C390 972 610 972 700 935"/></g>'
    t+='<path d="M296 800Q300 768 336 780L432 812Q452 822 444 846Q360 846 296 822Z" fill="#FFF7E3"/>'
    t+='<path d="M560 838L622 792L700 806L640 846Z" fill="#27306B"/><path d="M566 830L624 786L694 799L634 838Z" fill="#FFFFFF"/>'
    return t
def scene(n,moon=660):
    s=S[n];g=f'<linearGradient id="s{n}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{s["sky"][0]}"/><stop offset=".62" stop-color="{s["sky"][1]}"/></linearGradient>'
    o=f'<defs>{g}</defs><rect width="{W}" height="{H}" fill="url(#s{n})"/>'
    if n=='night':
        r=random.Random(4)
        for _ in range(60):
            x,y,q,a=r.randint(20,980),r.randint(20,540),r.choice((2.5,3.5,5)),r.choice((.5,.75,1))
            if (x-moon)**2+(y-250)**2>170**2: o+=circ(x,y,q,'#FFFFFF',a)
        o+=circ(moon,250,230,'#9AD0F0',.07)+circ(moon,250,165,'#9AD0F0',.09)
        o+=f'<path transform="translate({moon-660} 0)" d="M640 145A108 108 0 1 0 762 285A88 88 0 0 1 640 145Z" fill="#FFE9B0"/>'
    if s['sun']:
        x,y,r,c,h=s['sun'];o+=circ(x,y,r*2.7,h,.22)+circ(x,y,r*1.8,h,.35)+circ(x,y,r,c)
    o+=''.join(cloud(*c) for c in s['cl'])
    o+=path(FAR,s['far'])+path(MID,s['mid'])
    if s['town']: o+=town(*s['town'])
    if n=='morning': o+=pill(-60,742,430,26,'#FFFFFF',.45)+pill(120,784,360,20,'#FFFFFF',.35)
    o+=path(NEAR,s['near'])
    if s['road']: o+=path(ROAD,s['road'])
    if n=='evening':
        for x,y,k in((150,905,1),(270,880,.7),(925,1075,1.05)): o+=path(f"M{x-9*k} {y}L{x-150*k} {y+60*k}Q{x-215*k} {y+100*k} {x-135*k} {y+84*k}L{x+9*k} {y+14}Z",'#2B1733',.4)
    if s['tree']:
        o+=tree(270,880,.7,*s['tree'])+tree(150,905,1,*s['tree'])
    o+=path(FRONT,s['front']) if not s['road'] else path("M0 1000C130 960 270 1000 325 1132H0Z",s['front'])+path("M590 1132C640 1040 860 1050 1000 985V1132Z",s['front'])
    if s['tree']: o+=tree(925,1075,1.05,*s['tree'])
    if s['birds']: o+=birds(s['birds'][1],s['birds'][0])
    if n=='off': o+=hammock()
    return o
def write(n,body):
    OUT.mkdir(parents=True,exist_ok=True)
    (OUT/f"{n}.svg").write_text(f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}">{body}</svg>\n',newline="\n")
for n in S: write(n,scene(n))
# Welcome: the same place cut into morning, evening and night. The cuts show the page's
# own colour.
CUTS=[(-200,-200),(425,295),(725,595),(1200,1200)]
o=''
for i,body in enumerate((scene('morning'),scene('evening'),scene('night',moon=825))):
    (a,b),(c,d)=CUTS[i],CUTS[i+1]
    o+=f'<clipPath id="cut{i}"><path d="M{a+7} 0H{c-7}L{d-7} {H}H{b+7}Z"/></clipPath><g clip-path="url(#cut{i})">{body}</g>'
write('welcome',o)

# The widget cannot show SVGs, so it gets the same scenes as Android vectors.
RES=Path("android/app/src/main/res/drawable")
def num(v): return f"{v:g}"
def oval(x,y,rx,ry): return f"M{num(x-rx)} {num(y)}a{num(rx)} {num(ry)} 0 1 0 {num(2*rx)} 0a{num(rx)} {num(ry)} 0 1 0 {num(-2*rx)} 0Z"
def shape(e,tag):
    f=lambda k:float(e.get(k,0))
    if tag=='path': return e.get('d')
    if tag=='circle': return oval(f('cx'),f('cy'),f('r'),f('r'))
    if tag=='ellipse': return oval(f('cx'),f('cy'),f('rx'),f('ry'))
    x,y,w,h=map(f,('x','y','width','height'));r=min(f('rx'),w/2,h/2)
    a=f"a{num(r)} {num(r)} 0 0 1 " if r else None
    if not r: return f"M{num(x)} {num(y)}h{num(w)}v{num(h)}h{num(-w)}Z"
    return f"M{num(x+r)} {num(y)}h{num(w-2*r)}{a}{num(r)} {num(r)}v{num(h-2*r)}{a}{num(-r)} {num(r)}h{num(2*r-w)}{a}{num(-r)} {num(-r)}v{num(2*r-h)}{a}{num(r)} {num(-r)}Z"
def convert(e,sky,style=None):
    tag=e.tag.split('}')[-1];style={**(style or {}),**{k:v for k,v in e.attrib.items() if k in('fill','stroke','stroke-width','stroke-linecap')}}
    if tag in('defs','svg','g'):
        if tag=='defs': return ''
        body=''.join(convert(c,sky,style) for c in e);t=e.get('transform')
        if not t: return body
        return group(t,body)
    a=[f'android:pathData="{shape(e,tag)}"'];fill=style.get('fill','none')
    if fill not in('none',) and not fill.startswith('url'):
        a.append(f'android:fillColor="{fill}"')
        if e.get('opacity') not in(None,'1'): a.append(f'android:fillAlpha="{e.get("opacity")}"')
    if style.get('stroke'):
        a+=[f'android:strokeColor="{style["stroke"]}"',f'android:strokeWidth="{style["stroke-width"]}"']
        if style.get('stroke-linecap'): a.append('android:strokeLineCap="round"')
    out='<path '+' '.join(a)
    if fill.startswith('url'):
        out+=(f'><aapt:attr name="android:fillColor"><gradient android:type="linear" android:startX="0" android:startY="0" android:endX="0" android:endY="{H}">'
              f'<item android:offset="0" android:color="{sky[0]}"/><item android:offset="0.62" android:color="{sky[1]}"/><item android:offset="1" android:color="{sky[1]}"/></gradient></aapt:attr></path>\n')
    else: out+='/>\n'
    return group(e.get('transform'),out) if e.get('transform') else out
def group(t,body):
    a=''
    m=re.search(r'translate\(([-\d.]+) ([-\d.]+)\)',t);k=re.search(r'scale\(([-\d.]+)(?: ([-\d.]+))?\)',t)
    if m: a+=f' android:translateX="{m[1]}" android:translateY="{m[2]}"'
    if k: a+=f' android:scaleX="{k[1]}" android:scaleY="{k[2] or k[1]}"'
    return f'<group{a}>\n{body}</group>\n'
for n in S:
    body=convert(ET.parse(OUT/f"{n}.svg").getroot(),S[n]['sky'])
    (RES/f"scene_{n}.xml").write_text('<?xml version="1.0" encoding="utf-8"?>\n<!-- Made by store/make_scenes.py -->\n'
        '<vector xmlns:android="http://schemas.android.com/apk/res/android" xmlns:aapt="http://schemas.android.com/aapt"\n'
        f'    android:width="{W/2:g}dp" android:height="{H/2:g}dp" android:viewportWidth="{W}" android:viewportHeight="{H}">\n{body}</vector>\n',newline="\n")
