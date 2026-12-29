"""《差一颗》 — 31 bars of original music, in picture time, 120 bpm."""
from stage import OUT
from foley import RATE
from instruments import Band
from music import meter
import numpy as np
import soundfile as sf


def compose():
    band = Band("One marble short", 31, 2., .022)

    def play(t, voice, pitch=0, gain=1., beats=.65):
        bar = int(t//2)
        band.add(bar, (t-bar*2)*8, voice, pitch, gain, beats*4)

    def phrase(t, voice, notes, gain=1.):
        # Beat, pitch, length in beats, accent.
        for offset, note, span, velocity in notes:
            play(t+.5*offset, voice, note, velocity*gain, span)

    # A squeak up, a long step down. The plucked answer keeps missing a beat.
    question = [(0,50,.64,.94), (.5,51,.45,.63), (2,43,1.22,1.03),
                (3.25,45,.5,.65), (4,46,.69,.82), (5.5,50,.4,.68)]
    phrase(4, "reed", question)
    phrase(6, "pluck", [(0,58,.4,.67), (1,57,.5,.65), (2,55,.6,.83),
                        (2.5,54,.35,.55), (3.5,57,.4,.8)])
    play(4, "bucket", gain=.87)
    play(4.5, "brush", gain=.65)
    play(5, "heel", gain=1.18)
    play(5, "bass", 31, 1.08, 1.64)
    play(6, "bass", 34, .77)
    play(6.75, "rim", gain=.52)
    play(7, "bucket", gain=.77)
    play(7.5, "bass", 33, .82)
    phrase(8, "reed", [(0,55,.46,.69), (.75,54,.45,.71), (2,50,.66,.93),
                       (3,45,.52,.79), (4,38,1.55,1.)])
    phrase(8, "bass", [(0,43,1,.83), (2,38,.79,.75), (3,33,.5,.55), (4,38,1.3,.96)])
    band.beat(4, "bucket", "8.....3.6...7...", .82)
    play(10, "heel")
    # The three loud wooden counts on 11.5 / 12.5 / 13.5 belong to the game.
    for j, pitch in enumerate([50, 55, 62]):
        play(10.75+j, "pluck", pitch, .68)
        play(10.81+j, "air", [45,46,50][j], .46, 2.65)
        play(11+j, "bass", [38, 43, 45][j], .82, .71)
        play(11.25+j, "bean", gain=.45)
    # Two shop shutters, an off-beat tag for the sale, a busier answer at night.
    phrase(14, "pluck", [(0,62,.7,.9), (.5,63,.42,.66), (1,58,.5,.78),
                         (2.5,53,.38,.68), (3,57,.62,.9)])
    phrase(14, "bass", [(0,34,.85,.8), (1.5,41,.76,.56), (3,45,.8,.72)])
    band.beat(7, "rim", "5...3......2..3.", .69)
    phrase(16, "reed", [(0,50,.87,.94), (1,51,.39,.79), (2,43,.8,.84),
                        (2.75,46,.42,.53), (3.5,45,.42,.6)])
    for bar, root in [(8,38), (9,43)]:
        band.beat(bar, "bucket", "8.....5.6..3....", .74)
        band.beat(bar, "brush", "....7.......4...", .72)
        play(2*bar, "bass", root, .92, .9)
        play(2*bar+1, "bass", root+7, .62)
    phrase(18, "pluck", [(i*.5, p, .36, .55+.06*i) for i,p in enumerate([50,53,55,57,58,61])])
    play(19.5, "clap", gain=1.13)
    play(19.5, "reed", 50, 1.03)
    # Call on each cut. Leave the response to the specific item on the offbeat.
    for i,pitch in enumerate([38,50,45,46,43,55,40,33]):
        t = 20+i*.5
        play(t, "bass" if i%2 == 0 or i==7 else "reed", pitch, .85, .64)
        play(t, ["bucket","bean","cloth","clap"][i%4], gain=.59)
    # Three joins in 1.2 s, then the egg disappears back into the chicken.
    for i, p in enumerate([50,55,58,62]):
        play(24+.4*i, "pluck", p, .74+i*.06, .57)
    play(24, "bass", 38, .91, 1.54)
    play(25.5, "hinge", gain=.45)
    play(25.5, "reed", 51, .68, .45)
    play(25.75, "reed", 50, .64, .64)
    play(26.25, "bass", 31, 1.04, 1.12)

    # Four five-beat phrases. Change the register, subdivision and orchestration.
    for j, root in enumerate([38, 34, 43, 33]):
        t = 27+2.5*j
        play(t, "clap", gain=.96)
        play(t, "heel", gain=1.)
        for beat in range(5):
            play(t+beat*.5, "bass", root + [0,0,7,0,7][beat], [.97,.63,.84,.69,.75][beat])
            play(t+beat*.5, "bucket", gain=.76 if beat%2==0 else .43)
        for beat in (1.5,3.5):
            play(t+beat*.5, "rim", gain=.52+.09*j)
    phrase(27, "pluck", [(i*.5,p,.44,.72 if i%2 else .9)
                           for i,p in enumerate([62,63,57,55,53,50,53,55,57,53])])
    for i,p in enumerate([41,46,50,53]):
        play(30.25+i*.5,"reed",p,.92)
        play(30.25+i*.5,"cloth",gain=.65)
    play(32, "air", 50, .95, 2.42)
    play(33.25, "air", 55, .81, 2.15)
    phrase(32.5,"pluck",[(0,50,.55,.64),(1,55,.4,.74),(1.5,58,.4,.76),
                          (2,62,.55,.85),(3,65,.77,.97)])
    for i, pitch in enumerate([45,46,52,53,57,58,57,53,52,50,46,45]):
        t = 34.5+i*.25 if i<4 else 35.5+(i-4)*.125
        play(t,"pluck" if i%2 else "reed",pitch,.78,.34 if i>=4 else .47)
        play(t,"bean",gain=.56+.03*i)
    play(36.5, "heel", gain=1.07)
    play(36.5, "reed", 38, 1.05, .48)

    # After each resident's own sound, one spare pizzicato aside.
    for t, a, b in [(38.5,57,56),(41.5,53,60),(44.5,62,50)]:
        play(t, "pluck", a, .61, .7)
        play(t+.375, "pluck", b, .49, .68)
    play(45.25,"bass",38,.52,.88)
    # Jar. The game owns the cracks. The drum answers get closer each time.
    for t,p in [(46.5,43),(47,44),(48,38),(49,41),(50,43),(52.5,44),(54.5,45)]:
        play(t,"air",p,.71 if t<48 else .93,1.66 if t<50 else 2.85)
    play(47.75,"hinge",gain=.46)
    for i, t in enumerate([48,48.5,49,49.5,50,51,51.5,52,52.5,53.5,54,54.5,55,55.25,55.5,55.75,56]):
        accent = t in (50,52.5,54.5,56)
        play(t,"heel" if accent else "bucket",gain=1.04 if accent else .54+.018*i)
        if accent:
            play(t, "bass", [31,34,33,38][(50,52.5,54.5,56).index(t)], 1.04, .72)
            play(t, "clap", gain=.78)
        elif t>=51:
            play(t, "pluck", [50,51,55,57][i%4], .69, .43)
    play(57.5, "bass", 38, 1.21, 3.3)
    play(57.5, "heel", gain=1.08)
    play(57.5, "air", 45, .83, 2.)
    play(57.5, "reed", 50, .94, 1.17)
    play(58.5, "pluck", 62, .6, 1.6)
    # Answer the first roll with two quiet taps, then let the marble land alone.
    play(60, "pluck", 57, .42, .45)
    play(60.5, "pluck", 50, .48, .49)
    lead = round(.065*RATE)
    y = np.pad(band.mix()[lead:], ((0,lead),(0,0)))
    return y * 10**((-18.-meter(y)[0])/20)


if __name__ == "__main__":
    x = compose()
    print("Score", meter(x))
    sf.write(OUT/"One-marble-short.wav",x,RATE,subtype="FLOAT")
