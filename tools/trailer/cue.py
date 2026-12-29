"""《差一颗》 — 30 bars of original music, in picture time, 120 bpm."""
from stage import OUT
from foley import RATE
from instruments import Band
from music import meter
from space import breath, rms
import numpy as np
import soundfile as sf


def compose():
    band = Band("One marble short", 30, 2., .022)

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
    phrase(2, "reed", question)
    phrase(4, "pluck", [(0,58,.4,.67), (1,57,.5,.65), (2,55,.6,.83),
                        (2.5,54,.35,.55), (3.5,57,.4,.8)])
    play(2, "bucket", gain=.87)
    play(2.5, "brush", gain=.65)
    play(3, "heel", gain=1.38)
    play(3, "bass", 31, 1.33, 1.64)
    play(3, "bucket", gain=1.07)
    play(4, "bass", 34, .77)
    play(4.75, "rim", gain=.52)
    play(5, "bucket", gain=.77)
    play(5.5, "bass", 33, .82)
    phrase(6, "reed", [(0,55,.46,.69), (.75,54,.45,.71), (2,50,.66,.93),
                       (3,45,.52,.79), (4,38,1.55,1.)])
    phrase(6, "bass", [(0,43,1,.83), (2,38,.79,.75), (3,33,.5,.55), (4,38,1.3,.96)])
    band.beat(3, "bucket", "8.....3.6...7...", .82)
    play(8.5, "heel")
    # Leave the downbeats at 10, 11 and 12 to the bucket.
    for j, pitch in enumerate([50, 55, 62]):
        play(9.25+j, "pluck", pitch, .68)
        play(9.31+j, "air", [45,46,50][j], .46, 2.65)
        play(9.5+j, "bass", [38, 43, 45][j], .82, .71)
        play(9.75+j, "bean", gain=.45)
    # Shop shutters answer the sale. Switch registers at nightfall.
    phrase(12.5, "pluck", [(0,62,.7,.9), (.5,63,.42,.66), (1,58,.5,.78),
                          (2.5,53,.38,.68), (3,57,.62,.9),(4,50,.4,.54)])
    phrase(12.5, "bass", [(0,34,.85,.8), (1.5,41,.76,.56), (3,45,.8,.72)])
    band.beat(6, "rim", "....5...3......2", .69)
    phrase(15, "reed", [(0,50,.87,.94), (1,51,.39,.79), (2,43,.8,.84),
                        (2.75,46,.42,.53), (3.5,45,.42,.6)])
    for t, root in [(15,38), (17,43)]:
        play(t, "bucket", gain=.78)
        play(t+.5, "brush", gain=.6)
        play(t+.75, "bucket", gain=.46)
        play(t+1, "bucket", gain=.65)
        play(t, "bass", root, .92, .9)
        play(t+1, "bass", root+7, .62)
    phrase(17, "pluck", [(i*.5, p, .36, .55+.06*i) for i,p in enumerate([50,53,55,57,58,61])])
    play(18.5, "clap", gain=1.13)
    play(18.5, "reed", 50, 1.03)
    for i,pitch in enumerate([38,50,45,46,43,55,40,33]):
        t = 19+i*.5
        play(t, "bass" if i%2 == 0 or i==7 else "reed", pitch, .85, .64)
        play(t, ["bucket","bean","cloth","clap"][i%4], gain=.59)
    for i, p in enumerate([50,55,58,62]):
        play(23+.4*i, "pluck", p, .74+i*.06, .57)
    play(23, "bass", 38, .91, 1.54)
    play(24.5, "hinge", gain=.45)
    play(24.5, "reed", 51, .68, .45)
    play(24.75, "reed", 50, .64, .64)
    play(25.25, "bass", 31, 1.04, 1.12)

    # Four contrasts. The last one breaks out of its bar and accelerates.
    for j, root in enumerate([38, 34, 43, 33]):
        t = 26+2*j
        play(t, "clap", gain=.96)
        play(t, "heel", gain=1.)
        for beat in range(4):
            play(t+beat*.5, "bass", root + [0,0,7,0][beat], [.97,.63,.84,.69][beat])
            play(t+beat*.5, "bucket", gain=.76 if beat%2==0 else .43)
        for beat in (1.5,3.5):
            play(t+beat*.5, "rim", gain=.52+.09*j)
    phrase(26, "pluck", [(i*.5,p,.44,.72 if i%2 else .9)
                          for i,p in enumerate([62,63,57,55,53,50,53,55])])
    for t,p in zip([28.625,28.975,29.25,29.55],[41,46,50,53]):
        play(t,"reed",p,.92)
        play(t,"cloth",gain=.65)
    play(30, "air", 50, .95, 2.42)
    play(31, "air", 55, .81, 2.15)
    phrase(30.5,"pluck",[(.5,50,.55,.64),(1,55,.4,.74),(1.5,58,.4,.76),
                        (2,62,.55,.85),(2.5,65,.45,.97)])
    for i, pitch in enumerate([45,46,52,53,57,58,57,53,52,50,46,45]):
        t = 32+i*.5 if i<4 else 34+(i-4)*.25 if i<6 else 34.5+(i-6)*.125
        play(t,"pluck" if i%2 else "reed",pitch,.78,.34 if i>=6 else .47)
        play(t,"bean",gain=.55+.03*i)
    # Play the answer to each knock in the rests. They keep getting shorter.
    for i,(t,p) in enumerate([(34,33),(34.75,38),(35.25,43),(36,46),(36.875,50)]):
        play(t, "bass", p, 1.02, .85)
        play(t, "heel", gain=.87 + .055*i)
        play(t, "reed", p+12, .83, .58)
        play(t+.12, "pluck", p+19, .65, .4)
    play(37.36,"clap",gain=.92,beats=.24)
    # After each resident's own sound, one spare pizzicato aside.
    for t, a, b in [(39.5,57,56),(42.5,53,60),(46.25,50,38)]:
        play(t, "pluck", a, .61, .7)
        play(t+.375, "pluck", b, .49, .68)
    play(44,"bass",31,.96,1.68)
    play(44,"hinge",gain=.56)
    # Jar. Each drum response is shorter. Leave a rest after the last crack.
    for t,p in [(44,43),(45,44),(47.5,38),(48.5,41),(50,43),(51,45)]:
        play(t,"air",p,.71 if t<47 else .93,1.66 if t<47 else 2.85)
    cracks = (48.5,50,51,51.75)
    for i, t in enumerate([47.5,48,48.5,49,49.5,49.75,50,50.25,50.5,50.75,51,51.25,51.5,51.625,51.75]):
        accent = t in cracks
        play(t,"heel" if accent else "bucket",gain=1.04 if accent else .54+.018*i)
        if accent:
            play(t, "bass", [31,34,33,38][cracks.index(t)], 1.04, .72)
            play(t, "clap", gain=.78)
        elif t>=49:
            play(t, "pluck", [50,51,55,57][i%4], .69, .43)
    # Splash. The three final strikes resolve on the full view of the board.
    play(52.5, "bass", 31, 1.05, 1.26)
    play(52.5, "reed", 43, .93, 1.06)
    play(52.75, "pluck", 50, .87)
    for t,p in [(53,50),(53.5,55),(54,58),(54.5,62)]:
        play(t, "air", p-12, .73, 1.18)
        play(t, "pluck", p, .86, .43)
        play(t, "bucket", gain=.65)
    play(54.5, "heel", gain=.92)
    play(54.5, "bass", 38, 1.04, 1.45)
    play(55.5, "bass", 38, 1.21, 2.25)
    play(55.5, "heel", gain=1.08)
    play(55.5, "air", 45, .83, 2.)
    play(55.5, "reed", 50, .94, 1.17)
    play(56.5, "pluck", 62, .6, 1.6)
    # Answer the first roll with two quiet taps, then let the marble land alone.
    play(58, "pluck", 57, .42, .45)
    play(58.5, "pluck", 50, .48, .49)
    # Let each recorded voice speak first. Three low answers and a rising
    # line lead back into Jar's first drum, without restarting the rhythm.
    for t, notes in [(38.5, (38,45,41)), (41.5, (34,41,38)), (45.5, (31,38,33))]:
        for dt, p in zip((0., .5, 1.75), notes):
            play(t+dt, "bass", p, .19 if dt==0 else .13, 1.2)
    play(40.75, "pluck", 50, .24, .65)
    play(43.5, "pluck", 53, .23, .8)
    # The open fifth carries on after the plucked bass has died away.
    play(56.625, "air", 38, .53, 6.42)
    play(57, "air", 45, .33, 5.45)
    lead = round(.065*RATE)
    y = np.pad(band.mix()[lead:], ((0,lead),(0,0)))
    y *= 10**((-18.-meter(y)[0])/20)
    # Follow the roots of the six sections, keeping a single quiet reed
    # underneath the rests. The last chord recedes behind the rolling ball.
    roots = [38,31,34,43,38,43,34,38,43,38,45,38,31,
             38,34,43,33,33,38,38,38,34,31,31,38,43,31,38,38,38]
    air = breath("one-marble-short", roots, 2.)
    y += air * (10**(-34/20)/rms(air))
    tail = round(3.25*RATE)
    y[-tail:] *= np.exp(-np.linspace(0, 2.25, tail))[:,None]
    return y


if __name__ == "__main__":
    x = compose()
    print("Score", meter(x))
    sf.write(OUT/"One-marble-short.wav",x,RATE,subtype="FLOAT")
