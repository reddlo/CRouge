"""Rebuild from a fresh import: py -3 -X utf8 tools/trailer/cut.py"""
from stage import OUT, HERE, ROOT, prepare, run
import argparse
import json
import subprocess
from PIL import Image, ImageDraw, ImageFont
from mix import mix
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

def overview(movie, fps=60):
    # A fixed offset from the cut for each second, including half-second cards.
    # Use the reveal frame for a bucket, the dialogue swap, and the title splash.
    offsets = {2:.22,5:.12,8:.5,9:.67,10:.38,11:.67,12:.67,13:.67,14:.22,
               15:.08,19:.75,20:.12,21:.32,22:.21,23:.76,25:.92,26:.45,
               29:.74,34:.76,36:.73,38:.81,41:.81,44:.81,50:.15,52:.66,53:.68,
               54:.67,56:.77,57:.86,59:.87,60:.53,61:.16}
    frames_at = [round((i+offsets.get(i,.26))*fps) for i in range(62)]
    select = "+".join(f"eq(n,{frame})" for frame in frames_at)
    shots = json.loads((HERE/"shots.json").read_text(encoding="utf8"))
    png = movie.with_suffix(".jpg")
    w,h = 448,252
    frames = subprocess.check_output([*FF, "-i", movie, "-vf",
        f"select='{select}',scale={w}:{h}:flags=lanczos", "-fps_mode","passthrough","-pix_fmt","rgb24","-f","rawvideo","-"])
    sheet = Image.new("RGB",(w*5,(h+54)*13),"#181926")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(ROOT/"assets/font/Nunito-SemiBold.ttf"),16)
    big = ImageFont.truetype(str(ROOT/"assets/font/LilitaOne-Regular.ttf"),23)
    assert len(frames)==62*w*h*3
    for i in range(62):
        x,y = i%5*w, i//5*(h+54)
        frame = Image.frombytes("RGB",(w,h),frames[i*w*h*3:(i+1)*w*h*3])
        sheet.paste(frame,(x,y))
        shot = [s for s in shots if s["at"] <= frames_at[i]/fps][-1]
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
    overview(output,30)


def check_cuts():
    shots = json.loads((HERE/"shots.json").read_text(encoding="utf8"))
    assert shots[0]["at"] == 0
    assert all(s["at"]*2 == int(s["at"]*2) for s in shots)
    captions = {s["text"] for s in shots if "text" in s and s["take"]!="title"}
    assert sum(len(c.split()) for c in captions) <= 32
    for i, shot in enumerate(shots):
        end = shots[i+1]["at"] if i+1<len(shots) else 62
        assert end>shot["at"] and ("say" not in shot or end-shot["at"]>=2.8)
        for x,y,z in [shot[key] for key in ("cam","end") if key in shot]:
            assert abs(x-960)+960/z<=960.01 and abs(y-540)+540/z<=540.01, shot
        clock = shot.get("clock", [])
        for (a,b),(c,d) in zip(clock,clock[1:]):
            assert a<c and 0<d-b<=4*(c-a)+.0001, shot


def streams(movie):
    result = subprocess.check_output(["ffprobe","-v","error","-of","json",
        "-show_entries","stream=codec_name,width,height,r_frame_rate,nb_frames,"
        "duration,pix_fmt,color_range,color_space,bit_rate,sample_rate,channels",movie])
    return json.loads(result)["streams"]


def check_take(movie):
    video, sound = streams(movie)
    assert video["width"] == 3840 and video["height"] == 2160
    assert video["r_frame_rate"] == "60/1" and int(video["nb_frames"]) in (3720,3721)
    assert sound["sample_rate"] == "48000"
    log = movie.with_suffix(".log").read_text(encoding="utf8")
    assert "PV_FRAME (3840.0, 2160.0)" in log
    assert "PV_OK 3720" in log and "PV Dummy 48000" in log and "ERROR:" not in log
    assert log.count("SHOP ") == 3 and '"do": "buy"' in log
    hits = [(float(line.split()[1]),line.split()[2])
            for line in log.splitlines() if line.startswith("SYNC ")]
    # Sync points in the actual combat log. Other secondary triggers are free
    # to fall between beats, including the very fast runs before the cut.
    expected = {"落":[2,5,6,7.5,9,9.5,10,16.5,17,23.25,30.25,30.75,31.25,
                    31.75,33,33.25,33.5,34,51,51.5,52,53.5],
                "声":[11.5,12.5,13.5],"崩":[50,52.5,54.5,56],"沾":[56.5],
                "挡":[20],"钉":[20.75],"口":[21.25],"变":[21.75],
                "减":[22.25,23.75],"移":[22.75]}
    sync = []
    for kind, times in expected.items():
        for t in times:
            nearest = min((u for u,k in hits if k==kind), key=lambda u: abs(t-u))
            error = round(60*(nearest-t),3)
            assert abs(error)<=2, (kind,t,error)
            sync.append(dict(kind=kind, target=t, frame_error=error))
    movie.with_suffix(".sync.json").write_text(json.dumps(sync,indent=2,ensure_ascii=False),encoding="utf8")


def picture(movie, output):
    # Godot writes full-range MJPEG (BT.601), including a spare end frame.
    ff("-i",movie,"-an","-vf","scale=1920:1080:flags=lanczos:in_range=full:"
       "out_range=limited:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p",
       "-frames:v","3720","-c:v","libx264","-threads","3","-preset","fast",
       "-b:v","24M","-maxrate","44M","-bufsize","60M","-pix_fmt","yuv420p","-color_range","tv","-colorspace","bt709",
       "-color_primaries","bt709","-color_trc","bt709",output)


def knock_head(mono, rate, key, mid):
    # stutter_wav's test uses a known playback volume and 8-sample steps.
    # An encoded, mastered track has a different gain on each transient.
    # Fit the loudest matching variant at single-sample resolution instead.
    import stutter_wav
    span, radius = round(.12*rate), round(.04*rate)
    excerpt = mono[mid-radius:mid+radius+span]
    best = -1
    for i in (1,2,3):
        clip = stutter_wav.knock_clip(f"{key}-{i}",1.,rate)[:span]
        norm = float(clip@clip)**.5
        corr = np.correlate(excerpt,clip,"valid")/norm
        at = int(np.argmax(corr))
        if corr[at] > best:
            best = corr[at]
            onset = at-radius
            strike = clip * (best/norm)
    background = mono[mid+onset:mid+onset+span]-strike
    window = round(.03*rate)
    k = max(range(0,round(.06*rate),round(.005*rate)),
            key=lambda a: np.mean(strike[a:a+window]**2))
    head = np.mean(strike[k:k+window]**2)
    bed = np.mean(background[k:k+window]**2)
    return dict(margin_db=round(float(10*np.log10(head/max(1e-12,bed))),2),
                offset_ms=round(1000*onset/rate,2))


def check_counts(folder, sound):
    ff("-i",sound,"-ac","1","-c:a","pcm_f32le",folder/"mono.wav")
    x, rate = sf.read(folder/"mono.wav",dtype="float32")
    levels = []
    for t, key in zip((11.5,12.5,13.5),("one","two","three")):
        mid, half, window = round(t*rate), round(.6*rate), round(.03*rate)
        frames = x[mid-half:mid+half].reshape(-1,window)
        rms = 10*np.log10(1e-12+np.mean(frames**2,axis=1))
        dip = rms[20:].min()-np.median(rms[:19])
        levels.append(dict(time=t, dip_db=round(float(dip),2), **knock_head(x,rate,key,mid)))
    print("AAC wooden counts",levels)
    return levels


def deliver(folder, name, movie, audio_movie=None, reuse_video=False):
    check_take(movie)
    if audio_movie is not None:
        assert streams(audio_movie)[0]["r_frame_rate"]=="60/1"
        def events(path):
            log = path.with_suffix(".log").read_text(encoding="utf8")
            return [line for line in log.splitlines() if line.startswith(("SHOP ","SYNC ","PV_OK "))]
        assert events(movie) == events(audio_movie), "Audio and picture event times differ"
    video = folder/"picture.mp4"
    if not reuse_video:
        picture(movie, video)
    master = mix(folder, audio_movie or movie, ff)
    output = folder/(name+".mp4")
    ff("-i",video,"-i",master,"-map","0:v","-map","1:a","-c","copy",
       "-movflags","+faststart",output)
    v,a = streams(output)
    assert v["codec_name"]=="h264" and v["pix_fmt"]=="yuv420p" and v["color_range"]=="tv"
    assert v["width"]==1920 and v["height"]==1080 and v["r_frame_rate"]=="60/1"
    assert v["nb_frames"]=="3720" and float(v["duration"])==62
    assert a["codec_name"]=="aac" and a["channels"]==2 and a["sample_rate"]=="48000"
    assert abs(float(a["duration"])-62)<.001
    ff("-i",output,"-vn","-c:a","copy",folder/"check.m4a")
    level, peak = meter(folder/"check.m4a")
    assert level == -14. and peak<=-1
    counts = check_counts(folder,folder/"check.m4a")
    assert all(c["dip_db"]>=-12 and c["margin_db"]>=8 and abs(c["offset_ms"])<=2000/60 for c in counts)
    report = dict(video=v,audio=a,lufs=level,dbtp=peak,counts=counts)
    output.with_suffix(".json").write_text(json.dumps(report,indent=2))
    print(output,report,flush=True)
    overview(output)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--reuse-import",action="store_true")
    p.add_argument("--rough",action="store_true")
    p.add_argument("--review",action="store_true",help="Separate output folder for picture review")
    p.add_argument("--reuse-take",action="store_true",help="Re-encode the previous 4K reel")
    p.add_argument("--retake-audio",action="store_true",
                   help="Use the adjacent 60 fps live.avi only if every logged cue matches")
    a = p.parse_args()
    if a.retake_audio and (not a.reuse_take or a.rough):
        p.error("--retake-audio requires a 4K --reuse-take")
    check_cuts()
    if not a.reuse_import and not a.reuse_take:
        prepare()
    if a.rough:
        rough(OUT/"draft")
    else:
        folder = OUT/("polish" if a.review else "final")
        reel = folder/"reel.avi" if a.reuse_take else record(folder,"reel",0,3720,60,3840)
        deliver(folder, "Heavy-End-review" if a.review else "Heavy-End", reel,
                folder/"live.avi" if a.retake_audio else None)
