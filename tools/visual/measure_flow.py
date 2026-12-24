"""Compare the same 1280-wide 24fps H.264 clips using OpenCV Farneback flow."""
from pathlib import Path
import sys
import cv2
import numpy as np

# Fixed crops, in pixels. Avoid mixing protected silhouettes into moving regions.
areas = {
    'scene_ferry': {'sky':(64,44,435,138), 'river':(853,377,1180,523)},
    'title_bg': {'sky':(64,44,435,218), 'river':(782,336,1160,391), 'grass':(568,518,643,563)},
    'scene_end_sail': {'sky':(96,34,388,96), 'reeds':(42,265,114,306)},
}
def measure(folder):
    print(folder)
    for key,crops in areas.items():
        reader = cv2.VideoCapture(str(folder/(key+'.mp4')))
        frames = []
        for i in range(192):
            ok, frame = reader.read()
            assert ok and frame.shape[:2]==(720,1280)
            if i%6==0:
                frames.append(cv2.cvtColor(frame,cv2.COLOR_BGR2GRAY))
        reader.release()
        for region,(x,y,r,b) in crops.items():
            images = [f[y-16:b+16,x-16:r+16] for f in frames]
            results = []
            for step in (1,9):
                samples = []
                for i,im in enumerate(images):
                    flow = cv2.calcOpticalFlowFarneback(im,images[(i+step)%32],None,.5,3,15,3,5,1.2,0)
                    samples.append(np.linalg.norm(flow[16:-16,16:-16],axis=2))
                results.append(round(float(np.median(samples)),3))
            print(key,region,'0.25s / 2.25s',*results,flush=True)
for directory in sys.argv[1:]:
    measure(Path(directory))
