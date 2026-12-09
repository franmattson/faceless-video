#!/bin/bash
# usage: run_one.sh story_module out_mp4_name
set -e; cd /tmp/work; S=$1; F=$2
mkdir -p r_$S; python3 narrate.py $S n_$S
/tmp/bvenv/bin/python3 -u render_story.py n_$S/timing.json r_$S all $S > r_$S.log 2>&1
for i in 1 2 3; do
  BAD=$(python3 - <<P
from PIL import Image,ImageStat;import glob,json
p=json.load(open('r_$S/plan.json'));bad=[]
for sid,a,b in p:
  fs=sorted(glob.glob(f'r_$S/{sid}/*.jpg'))
  if not fs or min(ImageStat.Stat(Image.open(f).convert('L')).mean[0] for f in fs[::2])<8: bad.append(sid)
print(','.join(bad))
P
)
  [ -z "$BAD" ] && break; echo "rerender $BAD"
  /tmp/bvenv/bin/python3 -u render_story.py n_$S/timing.json r_$S $BAD $S >> r_$S.log 2>&1
done
python3 - <<P
from PIL import Image;import glob,json
p=json.load(open('r_$S/plan.json'));ims=[]
for sid,a,b in p:
  fs=sorted(glob.glob(f'r_$S/{sid}/*.jpg')); ims.append(Image.open(fs[len(fs)//2]).resize((120,213)))
W=Image.new('RGB',(120*12,213*2))
for i,im in enumerate(ims): W.paste(im,((i%12)*120,(i//12)*213))
W.save('sheet_$S.png')
P
python3 assemble3d.py r_$S n_$S /tmp/work/video_$S.mp4 >/dev/null
cd /tmp/fvv; git pull -q origin videos; cp /tmp/work/video_$S.mp4 $F; git add $F
git -c user.name=franmattson -c user.email=franmattson@users.noreply.github.com commit -qm "Add $F

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01MLfozpB6GkkS9HMuxeJz9w"; git push -q origin videos
cp /tmp/work/$S.py /tmp/fvp/stories/; cp /tmp/work/run_one.sh /tmp/fvp/pipeline/; cd /tmp/fvp; git add -A
git -c user.name=franmattson -c user.email=franmattson@users.noreply.github.com commit -qm "Add $S story

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
Claude-Session: https://claude.ai/code/session_01MLfozpB6GkkS9HMuxeJz9w" || true; git push -q origin pipeline
echo DONE $F
