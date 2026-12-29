"""Stereo mix in picture time. Measure the encoded AAC, not only the PCM input."""
import numpy as np
import soundfile as sf
from cue import compose, RATE
from music import meter
from render import SFX
from space import room_tail, rms, shoreline


GROUPS = [(10,11,12), (35.625,36.5,37.125), (53.25,53.75,54.25)]
COUNTS = [(t, hold) for group in GROUPS for t,hold in zip(group,(.095,.18,.23))]


def ride(track, points):
    """Linearly interpolate a short list of fader moves, in seconds."""
    samples, levels = zip(*points)
    gain = np.interp(np.arange(len(track)), np.array(samples)*RATE, levels)
    return track * gain[:, None]


def waterside():
    rain, rate = sf.read(SFX / "rain.ogg", dtype="float32")
    assert rate == RATE
    rain = np.tile(rain, (4, 1))[:60*RATE]
    water = shoreline(60)
    return rain*(10**(-38/20)/rms(rain)) + water*(10**(-37/20)/rms(water))


def balance(game, score):
    # Movie Maker delivers the beginnings of dry hits in the next mix block.
    # Keep the same fixed offset on the entire stem, including every interior cut.
    lead = round(.012*RATE)
    game = np.pad(game[lead:], ((0, lead), (0, 0)))
    game = ride(game, [
        (0,1.), (1.95,1.), (2.55,1.39), (3.26,1.39), (4,.94),
        (9.44,.94), (9.96,1.22), (12.26,1.22), (12.5,1.), (18.9,1.),
        (19,1.26), (25.55,1.26), (26,.89), (28.45,.89), (28.6,.68),
        (30,.78), (30.5,1.22), (31.5,1.22), (32,.82), (35.2,.82),
        (35.56,1.26), (37.46,1.26), (38,1.59),
        (47.3,1.59), (47.5,.88), (48.4,.88), (48.5,1.12), (51.9,1.12),
        (52.03,.15), (52.18,.15), (52.245,1.16), (52.8,1.16), (53,1.38),
        (54.67,1.38), (55,1.45), (57.35,1.45), (57.5,1.38), (59.7,1.24),
        (60,1.)])
    # Send dry Foley to the same room as the score. The reflections stay
    # audible once a clip has ended, including the last crack over the water.
    room = room_tail(game.copy()) - game
    ambience = waterside()
    score = ride(score, [
        (0,.84), (1.95,.84), (2,1), (9.5,.88), (9.85,.69), (12.1,.69),
        (12.5,.93), (18.5,.97), (19,.78), (23,.78), (25.3,.83), (26,.95),
        (32,.97), (35.3,1), (35.6,.86), (37.46,.86), (38,.85),
        (38.2,1.04), (47.5,1.04), (48.5,.89), (51.7,.96), (51.9,.89),
        (52.02,.21), (52.34,.21), (52.49,.97), (53,.72), (54.4,.72),
        (54.5,1.), (55.5,.93), (60,.93)])
    # Match the volume envelope in docs/design/09-audio.md. Original game
    # rain and hit sounds are already ducked in the Movie Maker stem.
    envelope = [(0,1.)]
    for t, hold in COUNTS:
        envelope.extend([(t,1.),(t+.03,.35),(t+hold,.35),(t+hold+.17,1.)])
    # Ease down the preceding drops and percussion to leave space for
    # Rush's second count and the last sprint. Keep the knocks at unity.
    background = ride(score + room*.65 + ambience, envelope)
    # The last two Rush strokes overlap a drop and the ringing low string.
    # Let the reflections bow out just before the stroke, then hand back to
    # the regular 35% sustain. The recorded wood is never boosted.
    background = ride(background, [
        (36.37,1.), (36.48,.20), (36.52,.20), (36.557,1.),
        (37.04,1.), (37.12,.5), (37.16,.5), (37.205,1.)])
    mix = ride(game + background, [
        (35.80,1.), (35.955,.75), (36.025,.42), (36.37,.42), (36.49,1.),
        (52.40,1.), (52.65,.76), (53.12,.76), (53.24,1.)])
    # Gate after all reverbs. Keep a single deliberate half-second rest.
    return ride(mix, [(0,0), (.009,1.), (37.478,1.), (37.5,0), (38,0),
                      (38.008,1.), (59.70,1.), (60,0)])


def limit(x, cap):
    # Stereo-linked, 5 ms peak windows. Ramp into a transient before it arrives
    # and recover over ~90 ms. No resampling or change in programme duration.
    step = RATE//200
    peaks = np.max(np.abs(x).reshape(-1,step,2), axis=(1,2))
    gain = np.minimum(1., cap/np.maximum(1e-8,peaks))
    # Link the strokes within each call. The second or third stroke may be
    # louder, but it must not suddenly change the gain of the whole mix.
    for t, end in COUNTS:
        a, b = round(t*200)-2, round((t+end)*200)
        # At the second Rush count a block hits at the same time. Keep the
        # limiter within 1 dB across both taps so its release cannot bring
        # the block back up between them. This only adds attenuation.
        # A slightly looser link leaves room for the closely spaced finale.
        link = {GROUPS[1][1]:1.1, GROUPS[2][1]:1.26}.get(t,1.39)
        gain[a:b] = np.minimum(gain[a:b], gain[a:b].min()*link)
        gain[a-5:a] = np.minimum(gain[a-5:a],np.linspace(1.,gain[a],5))
    for i in range(1,len(gain)):
        gain[i] = min(gain[i], 1-(1-gain[i-1])*.94)
    ahead = np.minimum(gain[:-1],gain[1:])
    return x * np.interp(np.arange(len(x)), np.arange(1,len(gain))*step, ahead)[:,None]


def mix(folder, movie, ff):
    path = folder/"effects.wav"
    ff("-i",movie,"-vn","-ar",str(RATE),"-ac","2","-t","60","-c:a","pcm_f32le",path)
    game, rate = sf.read(path, dtype="float32")
    score = compose()
    sf.write(folder/"One-marble-short.wav",score,RATE,subtype="FLOAT")
    assert rate == RATE and game.shape == score.shape == (60*RATE,2)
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
