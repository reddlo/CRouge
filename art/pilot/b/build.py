"""在本目录运行 python build.py [NotoSansSC-VF.ttf] [可选的外部校样目录]。"""
import sys,math,re,io
from pathlib import Path
from html import escape
from PIL import Image,ImageChops
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
import resvg_py
font=TTFont(sys.argv[1] if len(sys.argv)>1 else 'C:/Windows/Fonts/NotoSansSC-VF.ttf')
proof=Path(sys.argv[2]) if len(sys.argv)>2 else None
P,A,B,X='#F7F4EE','#613454','#19B599','#EC4A23'
D='#'+''.join('%02X'%round(int(A[i:i+2],16)*int(B[i:i+2],16)/int(P[i:i+2],16)) for i in (1,3,5))
defs=[]
def path(d,c=A):return f'<path fill="{c}" fill-rule="evenodd" d="{d}"/>'
def line(d,c=A,w=6):return f'<path stroke="{c}" stroke-width="{w}" fill="none" d="{d}"/>'
def rect(x,y,w,h,c=A):return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{c}"/>'
def dot(x,y,r,c=A):return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>'
def group(s,t='',a=''):return f'<g transform="{t}" {a}>{s}</g>'
def at(s,x,y,k=1,r=0):return group(s,f'translate({x} {y}) rotate({r}) scale({k})')
def clip(s,shape):
    key='c'+str(len(defs))
    defs.append(f'<clipPath id="{key}">{shape.replace("fill-rule","clip-rule")}</clipPath>')
    return group(s,'',f'clip-path="url(#{key})"')
def screen(c,k=1,dense=False):
    if k<.25:return c
    u=12/k
    key='h'+str(len(defs))
    defs.append(f'<pattern id="{key}" width="{u}" height="{u}" patternUnits="userSpaceOnUse">'+dot(u/2,u/2,(4.5 if dense else 3)/k,c)+'</pattern>')
    return f'url(#{key})'
def text(s,x,y,size,c=A,w=600,align='l'):
    gs=font.getGlyphSet(location={'wght':w})
    t='';n=0
    for ch in s:
        g=gs[font.getBestCmap()[ord(ch)]]
        pen=SVGPathPen(gs,ntos=lambda a:str(round(a)))
        g.draw(pen)
        if pen.getCommands():t+=at(f'<path d="{pen.getCommands()}" fill="{c}"/>',round(n),0)
        n+=g.width
    k=size/font['head'].unitsPerEm
    x-=k*n*dict(l=0,m=.5,r=1)[align]
    return group(t,f'translate({x:.3f} {y}) scale({k} {-k})',f'aria-label="{escape(s)}"')
def svg(s,w=1920,h=1080):
    used=set(re.findall(r'url\(#(\w+)\)',s))
    head=''
    for el in reversed(defs):
        if el.split('"')[1] in used:
            used.update(re.findall(r'url\(#(\w+)\)',el))
            head=el+'\n'+head
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">\n<defs>{head}</defs>\n{s}</svg>'
def render(src,k=1):return Image.open(io.BytesIO(resvg_py.svg_to_bytes(svg_string=src,zoom=k,skip_system_fonts=True))).convert('RGBA')
def save(name,s,w=1920,h=1080):
    src=svg(s,w,h)
    assert not set(re.findall('#[0-9A-F]{6}',src))-{P,A,B,D,X}
    assert not set(re.findall(r'stroke-width="(\d+)"',src))-{'3','6','12'}
    Path(name+'.svg').write_text(src,encoding='utf8')
    im=render(src)
    im.save(name+'.png',compress_level=7)
    if proof:
        flat=re.sub(r'url\(#h\d+\)',P,src)
        render(flat,.5).save(proof/(name+'-flat.png'))
        if w==1920:
            render(src,2/3).save(proof/(name+'-720.png'))
            render(src,2).save(proof/(name+'-4k.png'))
            im.convert('L').resize((960,540)).save(proof/(name+'-gray.png'))
    return im
def wet(shell,water,body=''):
    over=water.replace(B,D)
    for key in sorted(set(re.findall(r'url\(#h(\d+)\)',water))):
        new='h'+str(len(defs))
        defs.append(defs[int(key)].replace('id="h'+key+'"','id="'+new+'"').replace(B,D))
        over=over.replace('#h'+key+')','#'+new+')')
    return body+shell+water+clip(over,shell)
def pool(d,k,top,h):
    # 同一水版留一段网点。湿壁的实地与网点都按原壳裁切。
    if k<.25:return path(d,B)
    return clip(rect(-200,top-5,1600,h+5,screen(B,k,True))+rect(-200,top+h,1600,1200,B),path(d))
def egg(k=1,heavy=False,fired=False):
    outer='M382 803 C242 759 146 639 185 438 C211 302 334 65 486 54 C642 43 799 271 839 476 C868 620 804 743 654 800 L668 736 L590 756 L612 680 L523 724 L472 674 L435 749 L366 718 Z'
    inside=('M341 532 C343 398 430 212 499 209 C573 206 671 386 679 504 Q688 569 664 606 L628 566 L552 620 L450 563 L407 631 Q340 603 341 532 Z' if heavy else 'M242 469 C254 366 368 114 489 108 C611 102 747 333 783 483 C806 595 750 669 703 702 L722 634 L665 679 L683 579 L537 656 L461 595 L415 681 L305 641 L327 688 Q221 628 242 469 Z')
    s=path(outer+inside)
    water=pool('M191 465 Q246 449 313 465 T474 465 Q527 450 592 465 T830 465 C855 618 802 731 658 781 L668 736 L590 756 L612 680 L523 724 L472 674 L435 749 L366 718 L382 796 Q156 709 191 465Z',k,445,80)
    if fired:
        water=path('M128 172 Q356 136 470 163 T901 158 V848 H128Z',B)
    ball='' if fired else dot(515,824,124,B)
    return wet(s,clip(water,path(outer))+ball,path(outer,P))
def bench(k=1,empty=False):
    legs=path('M165 393 L300 408 L216 817 L91 826 Z M713 391 L831 367 L948 791 L807 801 Z')
    brace=path('M103 592 L927 568 L936 620 L101 653 Z M177 610 L232 608 L227 630 L173 631 Z M807 593 L862 591 L867 612 L813 614Z')
    legs+=brace+path('M116 818 L202 813 L195 851 L108 858 Z M830 795 L927 786 L932 829 L838 837Z')
    legs+=path('M177 610 L232 608 L227 630 L173 631 Z M807 593 L862 591 L867 612 L813 614Z',P)
    outside='M42 181 L172 176 L177 153 L260 153 L267 177 L734 171 L735 144 L820 142 L826 169 L976 164 L962 450 L598 469 L565 507 L445 511 L415 473 L54 486Z'
    inside='M105 236 L917 223 L907 393 L111 418 Z'
    s=path(outside+inside)
    water=pool('M50 309 L456 309 Q490 305 537 309 L966 309 L958 435 L593 453 L557 488 L453 492 L426 457 L54 471 Z',k,302,45)
    return legs+wet(s,'' if empty else water,path(outside,P))
def boat(k=1):
    rig=path('M380 554 L438 74 L461 70 L427 552 Z')+path('M448 96 L319 75 L341 111 L303 148 L446 153Z')
    sail='M485 133 Q592 306 851 407 Q687 404 455 480 Q523 309 485 133Z'
    rig+=path(sail)+clip(path('M445 232 Q578 392 853 408 Q693 419 438 487Z',P)+path('M445 232 Q578 392 853 408 Q693 419 438 487Z',screen(A,k,True)),path(sail))
    rig+=line('M440 138 L98 509 M749 399 L835 501',A,12)
    outer='M33 459 Q381 584 874 460 L914 378 L1001 362 Q938 655 728 765 L593 779 L555 815 L461 816 L425 788 L263 795 Q107 690 33 459 Z'
    inside='M139 561 Q496 632 891 514 Q823 655 705 701 L280 725 Q202 668 139 561 Z'
    shell=path(outer+inside)
    water=pool('M106 611 L887 611 Q819 705 717 745 L585 759 L551 797 L471 798 L432 768 L266 774 Q161 707 99 611Z',k,609,37)
    return rig+wet(shell,clip(water,path(outer)),path(outer,P))+path('M805 630 H864 L850 644 H793Z M767 667 H820 L805 681 H753Z M704 702 H769 L747 716 H679Z',P)

rim='M34 344 C221 401 638 517 979 335 L988 360 C717 561 213 470 34 379Z'
def shallow(flip=False):
    if not flip:
        s=path(rim).replace('<path ','<path transform="rotate(-12 512 400)" ')
        legs=path('M221 474 L260 479 L211 685 L121 703 L111 677 L179 655Z M448 472 L484 474 L536 587 L492 607 L459 554Z M705 413 L740 400 L770 564 L845 650 L906 630 L919 660 L827 697 L733 578Z')
        water=path('M48 440 Q92 435 153 440 L479 440 Q264 508 53 475Z',B)
        return legs+wet(s,water)
    s=path(rim).replace('<path ','<path transform="translate(1024 1060) rotate(180) rotate(-3 512 400)" ')
    legs=path('M782 643 L741 638 L807 436 L899 423 L905 452 L838 461 Z M566 619 L532 619 L517 484 L558 476 L570 542Z M301 630 L260 632 L175 463 L286 313 L226 266 L245 243 L337 306 L221 467Z')
    puddle=path('M58 753 Q112 724 235 727 L790 721 Q833 723 850 739 L643 759 L357 754 L188 775Z',B)+path('M108 708 Q65 691 64 625 Q117 663 133 705 Z M40 706 L87 723 Q42 728 40 706Z M872 738 Q920 709 985 726 Q956 744 872 738Z',B)
    return legs+wet(s,puddle)+path('M167 369 Q124 405 139 478 Q104 411 167 369Z M117 374 L88 447 Q84 405 117 374Z')
icons=[('shallow',shallow()),('overturned',shallow(True)),('egg',egg()),('egg-heavy',egg(1,True)),('bench',bench()),('boat',boat())]
ims=[save(n,s,1024,1024) for n,s in icons]
def black(im,n):
    a=im.getchannel('A').resize((n,n),Image.Resampling.LANCZOS)
    b=Image.new('RGBA',(n,n),'black');b.putalpha(a);return b
if proof:
    test=Image.new('RGB',(1200,1000),P)
    for i,im in enumerate(ims):
        for j,t in enumerate([im.resize((360,360),Image.Resampling.LANCZOS),black(im,156),black(im,64)]):
            test.paste(t,(i%3*400+5+[0,90,0][j],i//3*500+[0,340,380][j]),t)
    test.save(proof/'icons.png')
print(D)
def yard():
    # 远端板的上沿固定在 y=659，水平。下面是接到水的住户。
    s=rect(0,0,1920,1080,P)
    s+=path('M1337 721 H1920 V794 L1711 784 L1768 769 L1485 767 L1536 751 L1240 742Z',screen(B))
    s+=path('M1487 720 L1562 665 H1669 L1747 720Z',screen(A,1,True))
    s+=rect(1223,659,745,21)+path('M1251 680 H1920 V696 L1441 696 L1457 689 H1251Z',D)
    s+=rect(1311,652,44,7)+rect(1391,652,81,7)+rect(1482,653,24,6)+rect(1679,652,134,7)+rect(1833,654,87,5)
    s+=path('M1311 654 V624 H1355 V652 Z M1391 652 L1396 587 H1465 L1472 652Z M1482 654 L1474 604 H1506 V654Z M1679 653 L1670 568 H1819 L1813 653Z M1833 654 V603 H1917 L1920 654Z',A)
    s+=path('M1381 575 H1476 V584 H1381 Z M1657 553 H1831 L1829 564 H1657Z M1826 588 H1920 V599 H1826Z')
    s+=path('M1274 649 H1297 V656 H1290 V690 H1281 V656 H1274 Z M1604 643 H1636 V653 H1625 V694 H1617 V653 H1604Z',D)
    s+=path('M1267 703 L1450 702 L1423 713 L1236 715Z M1621 706 H1920 V728 L1580 721Z',B)
    # 板的腹面和剥离的薄片
    s+=path('M-50 1023 L1106 566 L1080 661 L842 745 L891 749 L409 923 L498 905 L-37 1130Z',screen(A,1,True))
    s+=path('M-50 959 L1117 534 L1106 591 L958 638 L1037 621 L897 673 L912 680 L588 779 L674 763 L-32 1037Z')
    s+=path('M-30 928 L495 761 L477 773 L1082 539 L1117 534 L0 952Z M762 654 L887 592 L965 583Z')
    s+=path('M1039 570 L1116 536 L1098 571Z M524 778 L795 671 L707 711Z M51 961 L332 850 L301 870Z',P)
    # 把一只裂掉的双耳大壶捆在板上
    j='M244 266 L474 217 L492 263 L464 274 L477 352 C612 345 659 465 630 594 L582 690 L339 782 Q168 730 153 552 Q151 469 293 398 L286 308 L252 318Z'
    hole='M310 290 L421 264 L441 390 Q622 381 581 565 L544 664 L340 738 Q210 682 201 549 Q196 483 333 420Z'
    ears='M217 443 Q10 365 53 614 Q75 713 244 656 L225 618 Q102 669 91 560 Q80 444 190 486Z M585 392 Q712 270 746 406 Q765 525 615 537 L611 503 Q722 476 708 409 Q691 337 598 438Z'
    s+=path(ears)+path(j,P)+path(j+hole)
    s+=clip(path('M124 527 Q291 605 638 414 L641 804 H110Z',screen(A)),path(hole))
    s+=path('M288 249 L319 280 L349 266 L390 351 L361 250 L328 264 L312 226Z M616 441 L561 491 L574 529 L490 665 L594 532 L585 494 L641 462Z M355 803 L370 684 L381 724 L411 660 L391 761Z',P)
    s+=path('M298 364 L320 378 L333 425 L294 448Z M231 478 L204 545 L230 540 L211 613 L246 522 L221 527Z')
    s+=path('M376 710 Q405 696 441 702 L391 720Z',B)
    s+=line('M84 905 L191 600 M626 476 L706 707 M601 496 L680 715',A,6)
    s+=path('M62 885 L97 875 L109 930 L74 940Z M664 679 L709 665 L732 727 L695 739Z')
    # 小住户的底已经离开地面，绳还绷着
    g='M0 0 Q96 45 257 3 L205 176 Q140 202 56 184Z'
    gap='M39 37 Q108 65 217 37 L183 153 Q124 171 76 160Z'
    s+=line('M784 361 L816 653 M965 328 L1008 589',A,6)
    s+=at(path(g,P)+path(g+gap)+path('M80 7 L97 54 L126 65 L132 132 L147 56 L113 44 L104 15Z',P)+path('M165 180 L199 159 L229 167 L225 179 L192 171Z'),735,304,1,-19)
    s+=path('M800 629 L836 615 L840 659 L808 674Z M982 560 L1012 553 L1029 596 L995 606Z')
    # 掀起来的薄壳、索结与脱落的壶口
    s+=path('M168 200 L440 138 L487 154 L209 230Z M235 172 L337 145 L317 160Z')
    s+=path('M685 224 Q769 156 825 152 Q899 145 940 100 Q921 185 847 191 Q736 186 685 224 Z',screen(A,1,True))
    s+=path('M671 230 Q765 181 840 184 Q904 186 953 83 Q933 184 864 199 Q740 202 671 230Z M984 114 L1067 26 L1047 71Z M1091 204 L1149 159 L1123 198Z M1176 113 L1235 41 L1226 78Z')
    s+=path('M-64 116 Q123 171 169 308 Q11 209 -62 266Z',screen(A))
    s+=path('M-81 113 Q108 149 169 308 Q96 188 -71 142Z M-14 297 L92 363 L-13 326Z')
    return s
yardim=save('yard',yard())
def rack(x,y,u):
    s=''
    for i in range(7):
        a=x+i*u
        s+=rect(a+3,y,u-6,17)+rect(a+u*.5-12,y,24,12,P)
    return s+path(f'M{x} {y+22} h{u*7} l-18 10 h{-u*7+34}Z',screen(A,1,True))
def piece(kind,x,y,k,muted=False):
    f={'e':egg,'s':boat,'b':bench,'h':lambda k:egg(k,True),'f':lambda k:egg(k,False,True)}[kind]
    b={'e':948,'h':948,'s':816,'b':850,'f':805}[kind]
    g=f(k)
    if muted:
        g=g.replace(B,D)
        for key in sorted(set(re.findall(r'url\(#h(\d+)\)',g))):
            if B not in defs[int(key)]:continue
            new='h'+str(len(defs))
            defs.append(defs[int(key)].replace('id="h'+key+'"','id="'+new+'"').replace(B,D))
            g=g.replace('#h'+key+')','#'+new+')')
    return at(g,x-512*k,y-b*k,k)
def fight():
    s=rect(0,0,1920,1080,P)
    # 只在架子上方下稠雨
    drops=''
    for x,y,l in [(96,51,87),(135,110,53),(320,-20,73),(379,98,43),(452,8,104),(506,57,49),(642,-15,82),(719,50,66),(1020,15,61),(1198,-20,64),(1289,36,78),(1452,12,49),(1591,39,109),(1684,-32,85),(1759,43,96),(1820,118,61)]:
        drops+=path(f'M{x} {y} l6 {l} q-7 18 -13 0Z',D)
    s+=drops
    s+=rack(70,352,124)+rack(982,352,124)
    for kind,x,k in [('s',256,.343),('b',566,.229),('e',752,.148),('b',1106,.229),('e',1292,.144),('s',1540,.341),('h',1788,.148)]:
        s+=piece(kind,x,345,k,True)
    s+=piece('f',876,334,.185)
    s+=path('M799 186 L743 138 L767 128Z M831 163 L796 95 L820 98Z M926 172 L954 101 L977 114Z M952 205 L983 154 L997 170Z',X)
    s+=path('M844 431 L856 511 L863 431Z M883 408 L886 487 L895 409Z M912 453 L914 534 L924 458Z',X)+dot(876,577,59,X)
    # 宽楔、海水
    wedge='M682 937 L929 788 L1000 778 L1243 936 Z'
    s+=path(wedge)+path('M720 929 L956 811 L1084 931Z',P)+path('M720 929 L956 811 L1084 931Z',screen(A,1,True))
    s+=path('M0 896 L380 896 L456 903 L639 896 H1920 V1080 H0Z',B)+clip(rect(0,896,1920,110,D),path(wedge))
    s+=path('M425 930 L723 931 L627 942 L400 942Z M1300 913 H1783 L1762 924 H1259Z M1114 999 L1471 993 L1411 1004 L1011 1008Z',P)
    s+=path('M0 994 L726 997 L629 1036 L0 1089Z M1557 1067 L1920 980 V1080Z',screen(D))
    # 斜板的局部坐标，顶面 y=0
    plank=path('M-899 0 H900 L894 58 H-894Z')+path('M-895 44 L-474 44 L-509 51 H-891Z M50 39 L617 36 L583 45 L73 46Z',D)
    # 方块
    for x,y,n in [(-825,-174,172),(-647,-133,131),(-793,-311,132),(663,-104,102)]:
        plank+=rect(x,y,n,n,D)
    # 正在滚的圆
    plank+=dot(-353,-88,86,D)+path('M-257 -99 L-116 -107 L-145 -91Z M-249 -69 L-151 -67 L-201 -59Z',A)
    plank+=line('M-387 -125 Q-328 -165 -301 -101',P,12)+path('M-405 -105 L-397 -151 L-368 -120Z',P)
    # 被黏住：软块上翻，越过圆的一部分
    plank+=dot(365,-99,96,D)
    goo='M128 -1 C96 -29 172 -41 159 -82 C143 -139 210 -171 246 -133 C265 -109 302 -145 313 -114 C324 -82 272 -78 315 -52 Q333 -40 372 -41 Q416 -35 426 -3Z'
    plank+=path(goo,A)+clip(dot(365,-99,96,screen(D)),path(goo))
    # 下面是被压扁的气
    air='M429 59 H642 Q686 84 637 132 C609 164 589 140 562 175 C517 223 490 149 461 155 Q375 139 429 59Z'
    plank+=path(air,screen(A,1,True))+line(air,A,6)+path('M494 118 L533 71 L574 118 L545 109 L545 150 H520 L520 109Z')
    s+=at(plank,960,745,1,-7)
    s+=path('M0 873 Q44 887 76 894 Q108 890 146 841 L129 889 Q171 878 230 883 L184 904 L0 932Z',B)
    s+=path('M10 826 L58 875 Q9 864 10 826Z M165 865 Q184 824 225 820 Q206 850 165 865Z',B)
    s+=path('M86 896 L167 888 L111 916 L81 913Z',D)
    return s
battleim=save('battle',fight())
def market():
    s=rect(0,0,1920,1080,P)
    s+=text('摊子',69,125,75,A,900)
    s+=path('M76 155 L223 151 L202 171 L80 170Z',screen(A,1,True))
    s+=piece('e',387,245,.187)+piece('b',733,245,.264)+piece('s',1149,245,.283)
    # 空位只保留轮廓：长嘴壶、夹子
    s+=path('M1412 242 L1396 165 L1357 117 L1388 118 L1438 153 L1444 125 H1558 L1561 147 Q1645 130 1627 197 Q1616 223 1554 222 L1550 242Z M1564 171 L1558 202 Q1604 202 1606 182 Q1609 162 1564 171Z M1433 114 H1566 L1551 97 L1523 96 V79 H1486 V97 H1444Z',D)
    s+=path('M1705 243 L1744 151 L1720 85 L1748 75 L1774 125 L1781 65 L1814 69 L1807 155 L1842 243 H1791 L1771 190 L1758 243Z',D)
    s+=path('M273 262 H594 V271 H273Z M883 262 H1863 V271 H883Z M607 257 H870 V273 H762 L734 300 L706 273 H607Z')
    # 卡片以一道剖面分成样品和文字
    s+=path('M70 321 L1439 309 L1441 484 Q1382 509 1441 538 L1441 759 L70 766Z')
    s+=path('M87 339 L660 334 L655 745 L87 751Z',P)
    s+=piece('b',367,713,.479)
    s+=text('冷板凳',719,432,78,P,900)+text('2 格 · 方 · 8 秒 · 厚',1011,428,34,P,600)
    s+=line('M718 467 H1378',P,3)
    s+=text('接满：落方 82 → 正下方',719,531,39,P,700)
    s+=text('己方高着时，每秒：下一块 +13',719,593,39,P,700)
    s+=text('肚里：空着',719,655,39,P,700)
    s+=text('越没人理，越有话说。',719,720,30,P,400)
    s+=path('M1494 337 L1851 330 V458 L1494 465Z',D)+text('买下 6 块',1674,416,49,P,900,'m')
    s+=line('M1495 519 H1851 V619 H1495Z',A,6)+text('再看一眼 1 块',1673,583,37,A,700,'m')
    s+=text('走了',1666,713,37,A,700,'m')+path('M1769 692 H1821 L1803 673 L1814 673 L1842 695 L1815 718 L1804 718 L1822 699 H1769Z')
    s+=text('我的架子',72,935,34,A,800)
    s+=rack(276,976,154)
    s+=piece('s',507,968,.22)+piece('e',815,967,.149)+piece('b',1200,969,.20)
    s+=rect(1483,851,39,39,D)+rect(1483,897,39,39,D)+rect(1529,897,39,39,D)
    s+=text('14',1599,943,108,X,900)+text('块',1744,938,47,D,800)
    return s
shopim=save('shop',market())
def sheet():
    page=Image.new('RGB',(2320,1936),P)
    def paste(im,x,y,w):
        it=im.resize((w,round(w*im.height/im.width)),Image.Resampling.LANCZOS)
        page.paste(it,(x,y),it)
    def cut(i,x,y,w):
        im=ims[i]
        paste(im.crop(im.getbbox()),x,y,w)
    cut(0,65,34,544)
    cut(1,474,332,566)
    paste(yardim,1154,28,1120)
    cut(2,126,714,296)
    cut(3,532,714,296)
    cut(4,989,743,455)
    cut(5,1621,715,548)
    for y in [678,1164,1821]:
        page.paste(A,(52,y,2268,y+3))
    paste(battleim,52,1185,1088)
    paste(shopim,1180,1185,1088)
    for j,i in enumerate([2,4,5]):
        m=black(ims[i],64)
        page.paste(m,(984+j*144,1847),m)
    page.save('sheet.png')
    if proof:page.resize((1160,968),Image.Resampling.LANCZOS).save(proof/'page.png')
sheet()
def check():
    mask=lambda t:t.getchannel('A').point(lambda a:255 if a>=128 else 0)
    p,q=map(mask,ims[:2])
    area=lambda a:a.histogram()[255]
    iou=area(ImageChops.darker(p,q))/area(ImageChops.lighter(p,q))
    print('两姿势剪影交并比',round(iou,4))
    assert iou<.8 and not ImageChops.difference(mask(ims[2]),mask(ims[3])).getbbox()
    for i,im in enumerate(ims):
        assert im.size==(1024,1024) and im.getchannel('A').getextrema()==(0,255)
        assert all(n>0 for n in im.getbbox()[:2]) and max(im.getbbox()[2:])<1024
        print(icons[i][0],im.getbbox())
    for im in [yardim,battleim,shopim]:
        assert im.size==(1920,1080) and im.getchannel('A').getextrema()==(255,255)
    for t in ['冷板凳','2 格 · 方 · 8 秒 · 厚','接满：落方 82 → 正下方','己方高着时，每秒：下一块 +13','肚里：空着','越没人理，越有话说。','买下 6 块','再看一眼 1 块','走了']:
        assert f'aria-label="{t}"' in Path('shop.svg').read_text(encoding='utf8')
check()
