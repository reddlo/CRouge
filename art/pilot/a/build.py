"""A · 剖面平涂。直接执行，输出到本文件所在目录。"""
from pathlib import Path
from io import BytesIO
from itertools import count
from functools import lru_cache
from os import environ
from xml.etree import ElementTree
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
import resvg_py
from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parent
A,D,I,B,W,O,G,P,C,Y,V = '#D6DDD4 #B9C4BC #2C2B36 #6E6256 #7FA0A8 #D98C5F #2F6F64 #C77F9B #F4F1E6 #D9C63F #5F659B'.split()
# 截面色与其对应的刻线墨
CUT = {C:'#C7CABC', O:'#A76249', B:'#514A46', G:'#255048', I:'#504E56', W:'#587C87'}
ids = count()

def shape(c,d):
    return f'<path fill="{c}" d="{d}"/>\n'
def r(c,x,y,w,h):
    return f'<rect fill="{c}" x="{x}" y="{y}" width="{w}" height="{h}"/>\n'
def ball(c,x,y,t):
    return f'<circle fill="{c}" cx="{x}" cy="{y}" r="{t}"/>\n'
def group(t,s):
    return f'<g transform="{t}">\n{s}</g>\n'
def place(x,y,s,k=1,angle=0):
    return group(f'translate({x} {y}) rotate({angle}) scale({k})',s)
def clip(d,s):
    uid=next(ids)
    return f'<defs><clipPath id="k{uid}"><path d="{d}"/></clipPath></defs>\n<g clip-path="url(#k{uid})">{s}</g>\n'
def cut(c,d,k,box=(0,0,256,256)):
    # 斜线垂直间距 8 px；仅在断面中裁出，不走轮廓。
    if k*256<96:
        return shape(c,d)
    x,y,w,h=box
    gap=11.314/k
    ink=''
    for j in range(int((w+h)/gap)+2):
        offset=round(x+j*gap,3)
        ink+=f'M{offset} {y}h{round(gap*.22,3)}l{-h} {h}h-{round(gap*.22,3)}Z'
    return shape(c,d)+clip(d,shape(CUT[c],ink))
def basin(d,water):
    return shape(I,d)+clip(d,r(W,-10,water,280,260))
def egg(k,heavy=False,water=118):
    shell='M91 211C42 202 24 159 40 108Q51 69 88 31Q111 9 132 10L128 23L146 15C185 33 213 112 211 147Q208 199 157 211L163 196L144 203L132 186L109 204L100 194Z'
    hollow=('M91 176C59 159 62 127 78 96Q98 56 125 45Q145 43 165 91C188 146 182 174 153 179L132 165L114 182Z' if heavy else
            'M91 202C51 191 32 156 48 110Q59 72 94 37Q111 21 121 21L115 39L146 25C178 44 205 111 203 147Q201 184 169 197L177 181L147 193L133 174L109 193L98 181Z')
    # 碎口后的远侧壳壁，珠子沿同一条铅垂线落出
    return (shape(I,'M71 156H182L149 199H106Z')
            +cut(C,shell,k)+basin(hollow,water)+ball(G,128,211,35))
def bench(k,water=91):
    left='M42 103L19 194L38 194L59 146L67 182L82 182L73 107Z'
    right='M174 107L167 182H182L190 146L210 194H231L205 103Z'
    tie='M48 139L204 136L206 147L46 151Z'
    # 空着也被压弯了，座面和两边榫肩共用一刀
    rim='M8 62Q91 72 217 62L244 55L247 108L227 113L223 121H196L193 114L64 118L62 124H34L32 116L9 114Z'
    cavity='M22 78Q125 86 231 72L232 97L206 100L23 102Z'
    return (shape(B,tie)+shape(I,left)+shape(I,right)
            +cut(O,rim,k,(5,52,245,75))+basin(cavity,water)
            +r(I,110,102,36,25)+r(O,116,104,24,19))
def boat(k,water=179):
    sail='M109 26Q42 87 31 146Q68 128 122 141L117 106L96 103L116 99Z'
    jib='M114 48L208 136L127 141Q136 97 114 48'
    hull='M5 137Q84 171 203 144L253 119L228 166L197 204L147 213L143 220H113L108 214L53 209Q19 188 5 137'
    cavity='M19 151Q102 180 207 151L232 138L219 161L193 197L139 206H108L56 201Q34 186 19 151'
    return (shape(I,'M105 17L111 16L134 167L123 168Z')
            +shape(O,'M109 16L63 12L76 21L61 30L111 27Z')
            +shape(G,sail)+shape(C,jib)
            +cut(B,hull,k,(4,118,250,104))+basin(cavity,water)
            +r(I,118,204,20,16))
def shallow(k,flipped=False):
    # 同一条浅弧。左边是敲扁的缺口，右边是兜不住水的卷边。
    rim='M6 96Q23 105 52 109Q161 124 232 89L241 78L250 83L241 101Q199 138 104 132Q34 129 6 96'
    inside='M22 102Q96 106 150 101L235 87Q174 130 60 115Q36 112 22 102'
    if not flipped:
        legs=('M57 119L67 120L55 152L33 152L33 148L47 145Z',
              'M110 124L122 124L122 146L139 170L132 172L111 150Z',
              'M185 115L198 111L190 153L207 185L186 185L185 180L195 178L179 153Z')
        body=''.join(shape(I,d) for d in legs)+shape(I,inside)+clip(inside,group('translate(128 121) rotate(12)',r(W,-140,1,260,50)))+cut(O,rim,k,(4,77,248,60))
        return (place(128,125,group('translate(-128 -121)',body),1,-12))
    legs=('M57 119L67 120L61 146L80 151L78 156L50 153Z',
          'M110 124L122 124L110 154L114 169L107 170L100 153Z',
          'M185 115L198 111L186 152L194 192L208 196L207 201L186 201L174 154Z')
    shell=shape(I,inside)+cut(O,rim,k,(4,77,248,60))
    return (place(128,165,group('translate(-128 -102)', ''.join(shape(I,d) for d in legs)+shell),1,184)
            +shape(W,'M12 182Q8 178 42 176L112 177Q105 173 152 173L184 172Q228 172 241 179Q238 185 172 183Q73 191 12 182')
            +shape(W,'M173 190Q190 184 212 190Q193 197 173 190ZM239 188Q246 184 253 187Q252 193 239 188'))
def save(name,s,sz=1024):
    wh='1024 1024' if sz==1024 else '1920 1080'
    w,h=wh.split()
    view='256 256' if sz==1024 else wh
    svg=f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {view}">\n{s}</svg>\n'
    ElementTree.fromstring(svg)
    (ROOT/f'{name}.svg').write_text(svg,encoding='utf8')
    (ROOT/f'{name}.png').write_bytes(resvg_py.svg_to_bytes(svg_string=svg))
def sprites():
    for name,s in [('shallow',shallow(4)),('overturned',shallow(4,True)),('egg',egg(4)),('egg-heavy',egg(4,True)),('bench',bench(4,92)),('boat',boat(4))]:
        save(name,s)

def mute(s):
    for c,d in {C:'#D4DCD2',O:'#996C55',W:'#617780',B:'#514A46',G:'#254F4B',P:'#98667D',Y:'#ABA04B',V:'#505678',CUT[C]:'#889A97',CUT[O]:'#755344',CUT[B]:'#403F40'}.items():
        s=s.replace(c,d)
    return s

def item(kind,x,y,width,water=None,dim=False):
    # y 为承重接点。肚内的水线只改变高度。
    k=width/256
    func,bottom={'egg':(egg,246),'boat':(boat,220),'bench':(bench,194)}[kind]
    s=func(k,**({} if water is None else dict(water=water)))
    return place(x-width/2,round(y-k*bottom,3),mute(s) if dim else s,k)

def shelf(x,y,n,pitch,c):
    w=n*pitch
    s=r(I,x,y+7,w,25)
    for j in range(n):
        a=x+j*pitch
        s+=r(B,a+2,y,pitch-4,19)+r(c,a+2,y+19,pitch-4,13)
    return s

def gas():
    # 压在板底的扁顶气团，虚边由独立实色短片围成
    s=shape(C,'M-68 0H57Q62 25 78 47C107 92 68 126 23 117Q1 159 -44 134Q-68 121 -62 95C-110 87 -109 38 -76 25Z')
    for x,y,a in [(-72,10,-70),(-89,35,-51),(-99,61,88),(-87,85,36),(-62,107,83),(-47,132,31),(-16,140,0),(14,128,-45),(45,118,0),(73,106,-41),(86,80,-83),(78,49,59),(63,22,64)]:
        s+=place(x,y,r(I,-9,-2.5,18,5),1,a)
    return s
def battle():
    s=r(D,0,0,1920,1080)
    # 稠雨在架子以上，粗头朝下。
    for x,y,w,h in [(34,83,5,157),(152,44,10,118),(208,115,7,80),(310,73,4,100),(458,138,9,181),(527,84,6,57),(643,128,10,148),(747,52,4,41),(944,101,5,140),(1004,145,7,57),(1096,54,9,84),(1158,93,4,44),(1330,51,6,68),(1412,70,6,92),(1560,99,8,140),(1580,166,4,45),(1681,73,5,88),(1801,113,11,92),(1882,166,5,75)]:
        s+=place(x,y,shape(A,f'M0 {-h}Q{w} -13 {w} 0C{w} {2*w} {-w} {2*w} {-w} 0Z'))
    for x,c in [(76,V),(990,Y)]:
        s+=shelf(x,319,7,122,c)
        a=x-48 if x==76 else x+853
        s+=r(I,a,0,8,319)+r(I,a+40,0,8,319)
        if c==V:
            s+=place(a,303,shape(c,'M-5 0H53V110L24 92L-5 110Z'))
        else:
            s+=place(a,303,shape(I,'M-5 0H53V89L24 114L-5 89Z')+shape(c,'M-5 0H53V62L24 87L-5 62Z'))
    # 1 + 3 + 1 + 2 / 2 + 1 + 3 + 1
    for kind,x,w,l in [('egg',137,118,75),('boat',381,330,183),('egg',625,118,149),
                       ('egg',1051,120,121),('bench',1234,230,88),('egg',1417,121,155),('boat',1661,332,169)]:
        s+=item(kind,x,319,w,l,True)
    # 脱离板面的落方和榫眼同轴
    s+=item('bench',808,319,257,102)
    s+=r(I,786,319,44,32)+r(D,794,319,28,32)
    s+=shape(C,'M683 172L654 151L662 143L689 165ZM718 152L699 111L712 108L726 149ZM765 145L768 94L781 99L773 145Z')
    s+=shape(C,'M780 355L788 418L793 355ZM827 366L833 450L841 366Z')
    s+=r(O,753,466,110,110)
    # 宽楔与板底相接，开一个计数孔
    s+=shape(I,'M701 976L920 830L960 817L998 824L1228 976Z')
    s+=cut(B,'M722 976L928 846L973 835L1182 976Z',1,(700,810,500,172))
    s+=r(C,951,866,18,46)
    board=shape(I,'M-885 0H885V54H-885Z')
    board+=cut(B,'M-885 10H885V50H-885Z',1,(-885,8,1770,46))
    board+=shape(V,'M-885 0H-740L-751 13H-885Z')+shape(Y,'M885 0H740L751 13H885Z')
    board+=r(O,-823,-183,183,183)+r(O,-610,-112,112,112)
    board+=ball(G,-306,-64,64)
    board+=shape(B,'M-228 -77L-130 -88L-227 -66ZM-217 -55L-165 -56L-220 -48Z')
    board+=ball(G,440,-62,62)
    board+=shape(P,'M300 0Q271 -6 308 -23Q343 -36 332 -71Q327 -120 365 -112Q391 -110 405 -83Q416 -58 395 -34Q387 -20 419 -14Q454 -8 447 0Z')
    board+=place(610,54,gas())
    s+=place(960,770,mute(board),1,-7)
    s+=r(W,0,926,1920,154)
    s+=shape(C,'M0 919L53 914Q73 909 81 882Q83 916 132 919L308 926L145 936L44 927L0 939ZM95 952L244 943L176 953Z')
    return s


@lru_cache(None)
def typeface():
    return TTFont(environ.get('NOTO_SC','C:/Windows/Fonts/NotoSansSC-VF.ttf'))
@lru_cache(None)
def glyph(ch,weight):
    f=typeface()
    gs=f.getGlyphSet(location={'wght':weight})
    g=gs[f.getBestCmap()[ord(ch)]]
    pen=SVGPathPen(gs)
    g.draw(pen)
    return pen.getCommands(),g.width
def text(t,x,y,size,c=I,wt=600,align='start',tracking=0):
    scale=size/typeface()['head'].unitsPerEm
    parts=[glyph(ch,wt) for ch in t]
    width=sum(v*scale for _,v in parts)+tracking*(len(t)-1)
    x-=width*{'start':0,'center':.5,'end':1}[align]
    s=f'<g aria-label="{t}">\n'
    for d,advance in parts:
        if d:
            s+=group(f'translate({round(x,3)} {y}) scale({scale} {-scale})',shape(c,d))
        x+=advance*scale+tracking
    return s+'</g>\n'

def shop():
    s=r(A,0,0,1920,1080)+r(D,0,0,1920,243)
    # 庖架从画面外伸进来。货位用承重榫隔开，选中者反扣到卡上。
    s+=r(I,0,234,1920,21)
    for j in range(5):
        x=290+j*330
        s+=r(Y if j==1 else B,x-157,228,314,21)
    s+=item('egg',290,228,162)+item('bench',620,228,270,92)+item('boat',950,228,238)
    # 两件未揭晓的货，带长嘴的壶和顶盖合不上的匣子
    s+=shape(I,'M1190 228L1180 122L1198 113L1171 84L1177 78L1225 108L1284 97L1308 146L1396 68L1408 78L1320 201L1316 228Z')
    s+=shape(I,'M1207 122C1194 16 1336 12 1305 141L1289 139C1315 39 1210 34 1224 127Z')
    s+=shape(I,'M1510 139H1717L1709 226H1518ZM1506 133L1512 102L1724 49L1729 84Z')
    s+=r(I,1546,118,41,28)+r(I,1660,111,22,33)
    s+=shape(C,'M118 300H576L620 255L664 300H1364L1396 332V771H118Z')
    s+=shape(D,'M118 300H543L509 771H118Z')
    s+=item('bench',337,606,365,92)
    s+=text('冷板凳',585,405,76,I,900,tracking=-2)
    s+=text('2 格 · 方 · 8 秒 · 厚',899,400,34,B,600)
    s+=r(I,585,437,748,4)
    s+=text('接满：落方 82 → 正下方',585,508,39)
    s+=text('己方高着时，每秒：下一块 +13',585,576,39)
    s+=text('肚里：空着',585,644,39)
    s+=text('越没人理，越有话说。',585,730,31,B,450)
    for t,y,bg,fg in [('买下 6 块',348,Y,I),('再看一眼 1 块',495,I,C),('走了',642,B,C)]:
        s+=place(1440,y,shape(bg,'M0 0H365V97L344 118H0Z'))
        s+=text(t,1623,y+73,38,fg,760,'center')
    s+=r(I,0,1013,1920,67)+shelf(118,992,7,168,Y)
    s+=item('boat',370,992,226)+item('egg',706,992,147)+item('bench',1042,992,245)
    s+=r(O,1466,956,57,57)+r(O,1530,956,57,57)+place(1484,905,r(O,0,0,52,52),1,-8)
    s+=text('18 块',1804,989,70,I,880,'end')
    return s


def far_end():
    # 封口家。只此一家，整个容器内部都不露出来。
    s=shape(W,'M0 0H404L392 16H12ZM167 49L194 16H222L250 49Z')
    for x,w,h in [(41,55,37),(108,88,72),(208,36,28),(274,77,51)]:
        s+=r(W,x,-h,w,h)+r(W,x-4,-h-6,w+8,9)
    return s+r(I,16,-9,8,32)+r(I,375,-9,8,32)

def floatpot(k):
    # 朝下的敞口，底上裂了一道。吹起来时勒住把儿。
    outer='M10 105L25 33Q28 17 47 17L80 17L75 34L93 17H131Q155 16 161 48L172 105Z'
    inner='M23 104L37 39Q39 29 51 29H65L64 50L99 29H126Q146 29 149 50L158 104Z'
    return (shape(I,'M63 30Q66 -12 91 -9Q119 -6 113 25L102 26Q111 4 89 3Q77 2 74 30Z')
            +cut(O,outer,k,(8,15,170,94))+shape(I,inner)
            +shape(B,'M2 101H179L177 116H0Z'))
def yard():
    s=r(A,0,0,1920,1080)+ball(C,389,194,513)
    # 没落水的板一块比一块斜，封口贴着水平水面
    s+=shape(D,'M0 807L532 762L617 758L866 776L1064 768L1308 788H1920V1080H0Z')
    s+=place(1384,739,far_end())
    s+=shape(D,'M964 528L1233 474L1227 487L1110 510L1144 548L1075 543L1092 514L978 537Z')
    s+=shape(D,'M1764 351L1952 401L1948 414L1871 394L1885 427L1828 411L1858 391L1770 365Z')
    # 一块干裂到只剩两层皮的长板，前端的断口直指远景。
    board=shape(I,'M-105 0H1224L1176 16L1244 21L1217 54L1120 61L1163 70L885 86H-105Z')
    board+=cut(B,'M-105 11H1008L982 24L1064 12H1177L1143 30L1217 31L1210 41L1037 59L1066 63L591 72L619 60L473 73H-105Z',1,(-110,8,1340,68))
    board+=shape(A,'M1258 -10L995 49L1198 25L1273 21Z')
    board+=shape(I,'M185 81L480 81L694 363H-50Z')
    s+=place(0,964,board,1,-16)
    # 晒架。撑杆的钉脚咬住板，绳在右边被一只空桶拽离竖直。
    s+=shape(I,'M897 714L779 119L802 105L932 700L945 715L901 728ZM745 750L877 541L885 570L773 741Z')
    s+=cut(B,'M806 187L922 693L905 699L801 188Z',1,(798,185,130,520))
    s+=shape(I,'M-40 98Q315 373 792 157L795 166Q301 389 -40 111Z')
    s+=shape(B,'M762 147L814 138L819 168L767 176Z')
    # 夹在晾绳上的两截空袋，吹过绳子上缘，开裂的袋底朝天。
    s+=shape(G,'M74 178Q117 93 36 -30H307L319 66L285 40L310 87Q302 164 252 243L164 226Z')
    s+=shape(I,'M74 178Q163 226 252 243L257 223Q154 209 82 159Z')
    s+=shape(O,'M95 153L108 159L95 205L81 197ZM229 202L243 205L233 252L219 249Z')
    s+=shape(W,'M486 242Q531 157 492 77L539 106L534 82L573 104L631 84Q694 152 625 219Z')
    s+=shape(I,'M483 244L493 223L635 198L629 219Z')
    s+=shape(B,'M498 211L513 208L517 256L501 257ZM599 194L615 190L621 236L604 239Z')
    # 一只更轻的空罐被系着，拖绳绷直。
    s+=shape(I,'M817 152L1050 172L1049 177L817 158Z')
    s+=place(1050,174,group('translate(-89 5)',floatpot(1)),1,-113)
    # 桶底几片被带起来，仍在同一条裂缝的延长线上。
    s+=shape(O,'M1126 601L1147 566L1149 593ZM1150 438L1160 412L1188 418ZM1235 337L1261 325L1254 342Z')
    # 下方的空桶，干缩后两道箍都滑到了底下。
    tub=shape(I,'M10 -317H391L349 0H60Z')
    tub+=cut(O,'M10 -317H48L87 -32H324L353 -317H391L349 0H60Z',1,(8,-320,390,323))
    tub+=shape(C,'M103 -330H209L180 -257L214 -264L147 -176L164 -237L133 -229Z')
    tub+=shape(B,'M-2 -329H112L96 -296H2ZM208 -329H402L398 -296H195Z')
    tub+=shape(B,'M24 -112L375 -82L369 -53L30 -80Z')
    tub+=shape(W,'M39 -52L360 -45L355 -18L45 -24Z')
    s+=place(358,862,tub,1,-16)
    s+=shape(I,'M979 692L963 635L978 631L992 691Z')+shape(B,'M953 624L985 615L989 630L956 639Z')
    s+=shape(I,'M970 632L996 391L1000 394L975 637Z')+place(998,392,group('translate(-89 5)',floatpot(.75)),.75,-136)
    # 画幅左缘最近的一只破斗，口朝外。
    s+=shape(I,'M-60 379L275 495L182 837L64 1081H-60Z')
    s+=cut(G,'M-25 414L248 512L166 791L127 841L138 856L39 1088H-25Z',1,(-26,401,279,691))
    s+=shape(I,'M-35 465L200 543L108 776L117 731L85 779L-23 1023Z')
    return s


def png(name):
    return Image.open(ROOT/(name+'.png')).convert('RGBA')
def overview():
    canvas=Image.new('RGB',(2304,2110),A)
    def insert(name,x,y,w):
        im=png(name)
        h=round(w*im.height/im.width)
        im=im.resize((w,h),Image.Resampling.LANCZOS)
        canvas.paste(im,(x,y),im)
    insert('yard',0,0,1472)
    canvas.paste(D,(1472,0,2304,828))
    insert('shallow',1540,-114,696)
    insert('overturned',1540,275,696)
    canvas.paste(I,(0,828,2304,840))
    for name,x,w in [('egg',87,378),('egg-heavy',502,378),('bench',969,514),('boat',1640,492)]:
        insert(name,x,(1100 if name=='boat' else 1080)-w//2,w)
    canvas.paste(I,(0,1320,2304,1332))
    insert('battle',0,1332,1144)
    insert('shop',1160,1332,1144)
    canvas.paste(I,(1144,1332,1160,1976))
    canvas.paste(C,(0,1976,2304,2110))
    for x,n in zip((992,1120,1248),('egg','bench','boat')):
        mask=png(n).getchannel('A').resize((64,64),Image.Resampling.LANCZOS)
        canvas.paste('#000000',(x,2011,x+64,2075),mask)
    canvas.save(ROOT/'sheet.png')

def audit():
    for name in ('shallow','overturned','egg','egg-heavy','bench','boat','yard','battle','shop'):
        im=png(name)
        if name in ('yard','battle','shop'):
            assert im.size==(1920,1080) and im.getchannel('A').getextrema()==(255,255)
        else:
            assert im.size==(1024,1024)
            x,y,u,v=im.getbbox()
            assert min(x,y,1024-u,1024-v)>0
        root=ElementTree.parse(ROOT/(name+'.svg'))
        fills=set()
        for elem in root.iter():
            assert elem.tag.split('}')[-1] in ('svg','g','path','rect','circle','defs','clipPath')
            assert not set(elem.attrib)&{'stroke','opacity','filter','style'}
            if 'fill' in elem.attrib:
                fills.add(elem.attrib['fill'])
        budget={'shallow':4,'overturned':4,'egg':5,'egg-heavy':5,'boat':7,'bench':5,'yard':11,'battle':21,'shop':12}
        assert len(fills)<=budget[name]
        assert fills<=set([A,D,I,B,W,O,G,P,C,Y,V,*CUT.values(),'#D4DCD2','#996C55','#617780','#514A46','#254F4B','#98667D','#ABA04B','#505678','#889A97','#755344','#403F40'])
        print(name,len(fills),im.getbbox())
    assert ImageChops.difference(png('egg').getchannel('A'),png('egg-heavy').getchannel('A')).getbbox() is None
    a,b=[png(n).getchannel('A').point(lambda x:255 if x>=128 else 0) for n in ('shallow','overturned')]
    print('IoU',ImageChops.darker(a,b).histogram()[255]/ImageChops.lighter(a,b).histogram()[255])

if __name__=='__main__':
    sprites()
    for name,scene in [('battle',battle),('shop',shop),('yard',yard)]:
        save(name,scene(),1920)
    audit()
    overview()
