"""py -3 -X utf8 tools/trailer/cut.py --rough"""
from stage import OUT, HERE, ROOT, prepare, run
import argparse
import json
import subprocess
from PIL import Image, ImageDraw, ImageFont
from music import meter
from instruments import Band
import soundfile as sf
import numpy as np

FF = ["ffmpeg","-nostdin","-hide_banner","-loglevel","error","-y","-threads","2","-filter_threads","2"]

def ff(*args):
    subprocess.run([*FF,*args],check=True)

def record(folder, name, start, frames, fps=30, width=960, samples=None):
    folder.mkdir(exist_ok=True, parents=True)
    job = dict(start=start, frames=frames, fps=fps)
    if samples is not None:
        job.update(samples=samples)
    path = folder/(name+".job.json")
    path.write_text(json.dumps(job))
    movie = folder/(name+".avi")
    run(name, "film.gd", path.as_posix(), movie=movie, fps=fps, width=width, folder=folder)
    return movie

def overview(movie):
    shots = json.loads((HERE/"shots.json").read_text(encoding="utf8"))
    png = movie.with_suffix(".jpg")
    w,h = 448,252
    frames = subprocess.check_output([*FF, "-i", movie, "-vf",
        f"fps=1,scale={w}:{h}:flags=lanczos", "-pix_fmt","rgb24","-f","rawvideo","-"])
    sheet = Image.new("RGB",(w*5,(h+54)*13),"#181926")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(ROOT/"assets/font/Nunito-SemiBold.ttf"),16)
    big = ImageFont.truetype(str(ROOT/"assets/font/LilitaOne-Regular.ttf"),23)
    assert len(frames)==62*w*h*3
    for i in range(62):
        x,y = i%5*w, i//5*(h+54)
        frame = Image.frombytes("RGB",(w,h),frames[i*w*h*3:(i+1)*w*h*3])
        sheet.paste(frame,(x,y))
        shot = [s for s in shots if s["at"] <= i+.48][-1]
        label = shot.get("text") or " ".join(shot.get("say",[])) or "–"
        if font.getlength(label)>370:
            k = label.rfind(" ",0,35)
            label = label[:k]+"\n"+label[k+1:]
        draw.text((x+8,y+h+8),f"{i:02}s",font=big,fill="#ff722e")
        draw.text((x+65,y+h+5),label,font=font,fill="#fffcf3")
    sheet.save(png, quality=94,subsampling=0)

def temp():
    band = Band("first cut",31,2.,.02)
    for b in range(2,30):
        if b == 19:
            continue
        root = [50,50,53,48,43,50,45,45][b%8]
        if b < 19 or b >= 24:
            band.add(b,0,"bass",root-12,.87,5)
            band.add(b,8,"bass",root-5,.56,3)
            band.beat(b,"bucket","7.......4....3..",.6)
        if b < 19:
            band.line(b,"reed" if b%2==0 else "pluck",root+12*(b%2),
                       [(0,0,2,.78),(4,1,2,.68),(6,-5,3,.78),(12,-4,2,.59)])
            if b>=11:
                band.beat(b,"rim","....5..2....6...",.7)
        elif b < 24:
            band.add(b,8,"pluck",root+12,.67,3)
    y = band.mix()[3120:]
    y = np.pad(y,((0,3120),(0,0)))
    y[round(36.68*48000):40*48000]=0
    for t in (50.,52.5,54.5,56.,57.5):
        b = Band("guide",2,2.,0)
        b.add(0,0,"heel",0,1,4)
        j = round((t-.065)*48000)
        y[j:j+48000]+=b.mix()[:48000]
    y[round(56.15*48000):round(57.48*48000)]=0
    return y*10**((-19-meter(y)[0])/20)

def rough(folder):
    movie = record(folder,"reel",0,1860)
    score = folder/"guide.wav"
    sf.write(score,temp(),48000)
    output = folder/"Heavy-End-v2.mp4"
    ff("-i",movie,"-i",score,"-vf","scale=in_range=full:out_range=limited,format=yuv420p","-filter_complex","[0:a][1:a]amix=inputs=2:normalize=0,alimiter=limit=0.8:level=0[a]",
       "-map","0:v","-map","[a]","-t","62","-c:v","libx264","-threads","3","-preset","veryfast","-crf","15",
       "-pix_fmt","yuv420p","-c:a","aac","-b:a","256k","-ar","48000","-movflags","+faststart",output)
    overview(output)

if __name__ == "__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--reuse-import",action="store_true")
    p.add_argument("--rough",action="store_true")
    a=p.parse_args()
    if not a.reuse_import:
        prepare()
    if a.rough:
        rough(OUT/"rough2")
