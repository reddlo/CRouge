"""Rebuild from a fresh import: py -3 -X utf8 tools/trailer/cut.py"""
from stage import OUT, HERE, ROOT, prepare, run
import argparse
import json
import subprocess
from PIL import Image, ImageDraw, ImageFont
from mix import mix, GROUPS, RATE
from music import meter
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
    offsets = {0:.86,1:.68,2:.21,3:.16,4:.42,5:.8,6:.96,7:.6,8:.64,9:.74,
               10:.18,11:.18,12:.19,13:.53,14:.72,15:.28,16:.8,18:.75,
               19:.37,20:.42,21:.67,22:.57,23:.84,24:.24,25:.49,26:.25,
               27:.51,28:.26,29:.88,30:.22,31:.78,32:.21,33:.48,34:.32,35:.21,
               36:.78,37:.43,38:.69,41:.68,44:.25,45:.56,47:.84,48:.61,49:.33,
               50:.58,51:.85,52:.57,53:.86,54:.38,55:.86,57:.83,58:.55,59:.12}
    frames_at = [round((i+offsets.get(i,.26))*fps) for i in range(60)]
    select = "+".join(f"eq(n,{frame})" for frame in frames_at)
    shots = json.loads((HERE/"shots.json").read_text(encoding="utf8"))
    sheet_file = movie.with_suffix(".jpg")
    w,h = 448,252
    frames = subprocess.check_output([*FF, "-i", movie, "-vf",
        f"select='{select}',scale={w}:{h}:flags=lanczos", "-fps_mode","passthrough","-pix_fmt","rgb24","-f","rawvideo","-"])
    sheet = Image.new("RGB",(w*5,(h+54)*12),"#181926")
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(str(ROOT/"assets/font/Nunito-SemiBold.ttf"),16)
    big = ImageFont.truetype(str(ROOT/"assets/font/LilitaOne-Regular.ttf"),23)
    assert len(frames)==60*w*h*3
    for i in range(60):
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
    sheet.save(sheet_file, quality=94,subsampling=0)

def rough(folder, reuse):
    movie = folder/"reel.avi" if reuse else record(folder,"reel",0,1800)
    output = folder/"Heavy-End-v4.mp4"
    picture(movie,folder/"picture.mp4",rough=True)
    master = mix(folder, movie, ff)
    check_continuity(master)
    mux(folder/"picture.mp4", output, master)
    overview(output,30)


def check_cuts():
    shots = json.loads((HERE/"shots.json").read_text(encoding="utf8"))
    assert shots[0]["at"] == 0
    assert all(s["at"]*8 == int(s["at"]*8) for s in shots)
    captions = {s["text"] for s in shots if "text" in s and s["take"]!="title"}
    assert sum(len(c.split()) for c in captions) <= 32
    for i, shot in enumerate(shots):
        end = shots[i+1]["at"] if i+1<len(shots) else 60
        assert end>shot["at"] and ("say" not in shot or end-shot["at"]>=2.8)
        for x,y,z in [shot[key] for key in ("cam","end") if key in shot]:
            assert abs(x-960)+960/z<=960.01 and abs(y-540)+540/z<=540.01, shot
        clock = shot.get("clock", [])
        for (a,b),(c,d) in zip(clock,clock[1:]):
            assert a<c and 0<d-b<=4*(c-a)+.0001, shot


def streams(movie):
    result = subprocess.check_output(["ffprobe","-v","error","-of","json",
        "-show_entries","stream=codec_name,width,height,r_frame_rate,nb_frames,"
        "duration,pix_fmt,color_range,color_space,color_primaries,color_transfer,bit_rate,sample_rate,channels",movie])
    return json.loads(result)["streams"]


def check_take(movie):
    video, sound = streams(movie)
    assert video["width"] == 3840 and video["height"] == 2160
    assert video["r_frame_rate"] == "60/1" and int(video["nb_frames"]) in (3600,3601)
    assert sound["sample_rate"] == "48000"
    log = movie.with_suffix(".log").read_text(encoding="utf8")
    assert "PV_FRAME (3840.0, 2160.0)" in log
    assert "PV_OK 3600" in log and "PV Dummy 48000" in log and "ERROR:" not in log
    assert log.count("SHOP ") == 3 and '"do": "buy"' in log
    hits = [(float(line.split()[1]),line.split()[2])
            for line in log.splitlines() if line.startswith("SYNC ")]
    # Sync points in the actual combat log. Other secondary triggers are free
    # to fall between beats, including the very fast runs before the cut.
    expected = {"落":[.75,3,4,6,7.5,8,8.5,15.5,19.16,21.25,28.625,28.975,29.25,
                     29.55,30.75,31,31.25,31.5,33.5,34,34.25,49.5,50,50.5],
                "声":[10,11,12,35.625,36.5,37.125,53.25,53.75,54.25],
                "崩":[48.5,50,51,51.75],"沾":[16.5,34.75,52.25],
                "钉":[21.5],"口":[20.25],"减":[19.58,22.5]}
    sync = []
    for kind, times in expected.items():
        for t in times:
            nearest = min((u for u,k in hits if k==kind), key=lambda u: abs(t-u))
            error = round(60*(nearest-t),3)
            assert abs(error)<=2, (kind,t,error)
            sync.append(dict(kind=kind, target=t, frame_error=error))
    movie.with_suffix(".sync.json").write_text(json.dumps(sync,indent=2,ensure_ascii=False),encoding="utf8")


def picture(movie, output, rough=False):
    # Godot writes full-range MJPEG (BT.601), including a spare end frame.
    size = "960:540" if rough else "1920:1080"
    settings = ["-preset","veryfast","-crf","15"] if rough else [
        "-preset","fast","-b:v","24M","-maxrate","44M","-bufsize","60M"]
    ff("-i",movie,"-an","-vf",f"scale={size}:flags=lanczos:in_range=full:"
       "out_range=limited:in_color_matrix=bt601:out_color_matrix=bt709,format=yuv420p,"
       "setparams=range=limited:color_primaries=bt709:color_trc=bt709:colorspace=bt709",
       "-frames:v","1800" if rough else "3600","-c:v","libx264","-threads","3",
       *settings,"-pix_fmt","yuv420p","-color_range","tv","-colorspace","bt709",
       "-color_primaries","bt709","-color_trc","bt709","-x264-params",
       "colorprim=bt709:transfer=bt709:colormatrix=bt709",output)


def mux(video, output, master):
    ff("-i",video,"-i",master,"-map","0:v","-map","1:a","-c","copy",
       "-movflags","+faststart+write_colr",output)
    video, sound = streams(output)
    assert all(video.get(k)=="bt709" for k in ("color_primaries","color_transfer","color_space")), video
    return video,sound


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
    for group in GROUPS:
        for t,key in zip(group,("one","two","three")):
            mid, half, window = round(t*rate), round(.6*rate), round(.03*rate)
            # The last Rush count runs into an intentional cut to silence.
            # Use only complete 30 ms windows of uninterrupted playback.
            end = min(mid+half, round(37.5*rate)) if t==GROUPS[1][-1] else mid+half
            end -= (end-mid)%window
            frames = x[mid-half:end].reshape(-1,window)
            rms = 10*np.log10(1e-12+np.mean(frames**2,axis=1))
            dip = rms[20:].min()-np.median(rms[:19])
            levels.append(dict(time=t, dip_db=round(float(dip),2), **knock_head(x,rate,key,mid)))
    print("AAC wooden counts",levels)
    return levels


def check_continuity(sound):
    """Check the decoded AAC, including cuts, encoder padding excluded."""
    payload = subprocess.check_output([*FF, "-i", sound, "-vn", "-f", "f32le", "-"])
    y = np.frombuffer(payload, dtype="<f4").reshape(-1, 2)[:60*RATE]
    if y.shape != (60*RATE, 2) or not np.isfinite(y).all() or np.max(abs(y)) >= 1.:
        raise ValueError("Incomplete, non-finite or clipped AAC")
    # Reduce to 1 ms powers first. Check each adjacent pair of 100 ms
    # windows on every millisecond, not only at multiples of a tenth.
    power = np.mean(y.reshape(-1, RATE//1000, 2)**2, axis=(1,2), dtype=np.float64)
    levels = 10*np.log10(1.e-15 + power.reshape(-1,20).mean(axis=1))
    rest = levels[37500//20:38000//20]
    if rest.max() > -60.:
        raise ValueError(f"Leak in the Rush rest: {rest.max():.2f} dBFS")
    low, fall = (0., 0), (0., 0)
    for a,b in [(0,37500), (38000,59700)]:
        section = levels[a//20:b//20]
        quiet = section < -45.
        gaps = np.flatnonzero(quiet[1:] & quiet[:-1])
        if len(gaps):
            raise ValueError(f"40 ms below -45 dBFS at {(a+20*gaps[0])/1000:.3f}s")
        low = min(low, (float(section.min()), a+20*int(section.argmin())))
        energy = np.r_[0., power[a:b].cumsum()]
        windows = 10*np.log10(1.e-15 + (energy[100:]-energy[:-100])/100)
        drops = windows[:-100] - windows[100:]
        fall = max(fall, (float(drops.max()), a+100+int(drops.argmax())))
    if fall[0] >= 15.:
        raise ValueError(f"{fall[0]:.2f} dB drop at {fall[1]/1000:.3f}s")
    return dict(min_rms_dbfs=round(low[0], 2), min_at_s=low[1]/1000,
                max_drop_db=round(fall[0], 2), drop_at_s=fall[1]/1000,
                rest_max_rms_dbfs=round(float(rest.max()), 2))


def picture_hash(movie):
    value = subprocess.check_output([*FF, "-i", movie, "-an", "-c:v", "copy", "-f", "hash", "-"])
    return value.decode("ascii").strip()


def orange_hold(movie):
    # Verify the *encoded* third cell rather than inferring color from cue time.
    raw = subprocess.check_output([*FF,"-ss","54","-i",movie,"-an","-frames:v","45",
        "-vf","crop=300:260:1160:380","-pix_fmt","rgb24","-f","rawvideo","-"])
    cells = np.frombuffer(raw, np.uint8).reshape(45,260,300,3)
    r,g,b = cells.transpose(3,0,1,2)
    orange = ((r>195)&(g>65)&(g<165)&(b<100)).sum(axis=(1,2))
    start = int(np.argmax(orange>4000))
    count = 0
    for pixels in orange[start:]:
        if pixels<=4000:
            break
        count += 1
    assert abs(start-15)<=2 and count>=18, orange
    return dict(first_frame=54*60+start,frames=count,seconds=round(count/60,3))


def cover(movie, output):
    # The first marble is clear of the hook here. Take the original MJPEG
    # frame before the resize and AVC compression of the release.
    ff("-ss","57.833333","-i",movie,"-an","-frames:v","1",
       "-vf","scale=1920:1080:flags=lanczos:in_range=full:in_color_matrix=bt601:"
       "out_range=full,format=rgb24","-threads","2",output)
    with Image.open(output) as image:
        assert image.size==(1920,1080)


def validate(folder, output, v, a):
    assert v["codec_name"]=="h264" and v["pix_fmt"]=="yuv420p" and v["color_range"]=="tv"
    assert v["width"]==1920 and v["height"]==1080 and v["r_frame_rate"]=="60/1"
    assert v["nb_frames"]=="3600" and float(v["duration"])==60
    assert a["codec_name"]=="aac" and a["channels"]==2 and a["sample_rate"]=="48000"
    assert abs(float(a["duration"])-60)<.001
    ff("-i",output,"-vn","-c:a","copy",folder/"check.m4a")
    level, peak = meter(folder/"check.m4a")
    if level != -14. or peak > -1.:
        raise ValueError(f"Encoded AAC out of range: {level} LUFS, {peak} dBTP")
    counts = check_counts(folder,folder/"check.m4a")
    for c in counts:
        if c["dip_db"] < -12 or c["margin_db"] < 8 or abs(c["offset_ms"]) > 2000/60:
            raise ValueError(f"Wooden count out of range: {c}")
    return dict(video=v,audio=a,lufs=level,dbtp=peak,counts=counts,orange=orange_hold(output),
                continuity=check_continuity(output))


def deliver(folder, name, movie, audio_only=False):
    check_take(movie)
    output = folder/(name+".mp4")
    if audio_only:
        video = output  # Copy the approved stream, even if picture.mp4 has since changed.
    else:
        video = folder/"picture.mp4"
        picture(movie, video)
    master = mix(folder, movie, ff)
    # A failed audio gate must leave the last approved MP4 untouched.
    pending = output.with_suffix(".pending.mp4")
    try:
        v,a = mux(video, pending, master)
        report = validate(folder, pending, v, a)
        report["picture_hash"] = picture_hash(pending)
        if report["picture_hash"] != picture_hash(video):
            raise ValueError("Mux changed the approved picture")
        pending.replace(output)
    finally:
        pending.unlink(missing_ok=True)
    output.with_suffix(".json").write_text(json.dumps(report,indent=2))
    print(output,report,flush=True)
    if not audio_only:
        overview(output)
        cover(movie,folder/"Heavy-End-cover.png")


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--reuse-import",action="store_true")
    p.add_argument("--rough",action="store_true")
    p.add_argument("--review",action="store_true",help="Separate output folder for picture review")
    p.add_argument("--reuse-take",action="store_true",help="Re-encode the previous reel")
    p.add_argument("--audio-only",action="store_true",help="Reuse the approved MP4 picture and original reel audio")
    a = p.parse_args()
    if a.audio_only:
        if a.rough:
            p.error("--audio-only requires a 60 fps delivery")
        a.reuse_take = True
    check_cuts()
    if not a.reuse_import and not a.reuse_take:
        prepare()
    if a.rough:
        rough(OUT/"recut",a.reuse_take)
    else:
        folder = OUT/("review60" if a.review else "final")
        reel = folder/"reel.avi" if a.reuse_take else record(folder,"reel",0,3600,60,3840)
        deliver(folder, "Heavy-End-1080p60" if a.review else "Heavy-End-trailer", reel, a.audio_only)
