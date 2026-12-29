"""Stereo mix in picture time. Measure the encoded AAC, not only the PCM input."""
import numpy as np
import soundfile as sf
from cue import compose, RATE
from music import meter


def ride(track, points):
    """Linearly interpolate a short list of fader moves, in seconds."""
    samples, levels = zip(*points)
    gain = np.interp(np.arange(len(track)), np.array(samples)*RATE, levels)
    return track * gain[:, None]


def balance(game, score):
    # Movie Maker delivers the beginnings of dry hits in the next mix block.
    # Keep the same fixed offset on the entire stem, including every interior cut.
    lead = round(.012*RATE)
    game = np.pad(game[lead:], ((0, lead), (0, 0)))
    game = ride(game, [
        (0,1.), (1.95,1.), (2.24,1.), (4.55,1.23), (5.25,1.23), (6,.94),
        (10.94,.94), (11.46,1.22), (13.76,1.22), (14,1.), (19.9,1.),
        (20,1.26), (26.55,1.26), (27,.89), (29.96,.89), (30.2,.68),
        (32,.78), (32.5,1.22), (34.5,1.22), (35,.82), (36.7,.82),
        (36.74,0), (36.97,0), (37,1.59), (47.8,1.59), (48,.88),
        (49.9,.88), (50,1.12), (54.65,1.12), (55,.69), (55.93,.69),
        (56,1.21), (56.17,1.), (56.22,0), (56.46,0), (56.495,1.14),
        (57.32,1.14), (57.5,1.45), (59.35,1.45), (59.5,1.38), (61.7,1.24),
        (62,0)])
    score = ride(score, [
        (0,0), (3.963,0), (4,1), (11,.88), (11.35,.69), (13.6,.69),
        (14,.93), (19.5,.97), (20,.78), (24,.78), (26.3,.83), (27,.95),
        (34.5,.97), (36.5,1), (36.73,0), (37,0), (37.2,1.04), (48,1.04),
        (50,.89), (55.9,.96), (56.14,.89), (56.21,0), (56.56,0), (57.45,.81),
        (58.5,.93), (60,.93)])
    # Match the volume envelope in docs/design/09-audio.md. Original game
    # rain and hit sounds are already ducked in the Movie Maker stem.
    envelope = [(0,1.)]
    for t, hold in [(11.5,.095),(12.5,.18),(13.5,.23)]:
        envelope.extend([(t,1.),(t+.03,.35),(t+hold,.35),(t+hold+.17,1.)])
    return game + ride(score, envelope)


def limit(x, cap):
    # Stereo-linked, 5 ms peak windows. Ramp into a transient before it arrives
    # and recover over ~90 ms. No resampling or change in programme duration.
    step = RATE//200
    peaks = np.max(np.abs(x).reshape(-1,step,2), axis=(1,2))
    gain = np.minimum(1., cap/np.maximum(1e-8,peaks))
    # Link the strokes within each call. The second or third stroke may be
    # louder, but it must not suddenly change the gain of the whole mix.
    for t, end in [(11.5,.095),(12.5,.18),(13.5,.23)]:
        a, b = round(t*200)-2, round((t+end)*200)
        gain[a:b] = np.minimum(gain[a:b], gain[a:b].min()*1.39)  # within 3 dB
        gain[a-5:a] = np.minimum(gain[a-5:a],np.linspace(1.,gain[a],5))
    for i in range(1,len(gain)):
        gain[i] = min(gain[i], 1-(1-gain[i-1])*.94)
    ahead = np.minimum(gain[:-1],gain[1:])
    return x * np.interp(np.arange(len(x)), np.arange(1,len(gain))*step, ahead)[:,None]


def mix(folder, movie, ff):
    path = folder/"effects.wav"
    ff("-i",movie,"-vn","-ar",str(RATE),"-ac","2","-t","62","-c:a","pcm_f32le",path)
    game, rate = sf.read(path, dtype="float32")
    score = compose()
    sf.write(folder/"One-marble-short.wav",score,RATE,subtype="FLOAT")
    assert rate == RATE and game.shape == score.shape == (62*RATE,2)
    track = balance(game, score)
    gain = -14.-meter(track)[0] + 1.25
    cap = .72
    aac = folder/"master.m4a"
    for _ in range(5):
        samples = limit(track * 10**(gain/20),cap)
        sf.write(folder/"master.wav", samples, RATE, subtype="PCM_24")
        ff("-i",folder/"master.wav","-c:a","aac","-b:a","320k","-ar","48000",aac)
        level, peak = meter(aac)
        print(f"AAC {level:.1f} LUFS, {peak:.1f} dBTP", flush=True)
        if level == -14. and peak <= -1.15:
            return aac
        gain += 1.5*(-14.-level)
        if peak > -1.15:
            cap *= 10**((-1.58-peak)/20)
    raise RuntimeError("Master out of range")
