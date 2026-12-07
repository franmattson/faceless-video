"""Assemble rendered shot frames + narration into the final video.
usage: python3 assemble3d.py render_dir narr_dir out.mp4 [src_fps]"""
import sys, json, subprocess, os, glob
R, N, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
FPS = int(sys.argv[4]) if len(sys.argv) > 4 else 10
plan = json.load(open(f"{R}/plan.json")); dur = json.load(open(f"{N}/timing.json"))["dur"]
os.makedirs(f"{R}/clips", exist_ok=True)
lst = []
for i, (sid, a, b) in enumerate(plan):
    L = (plan[i + 1][1] if i + 1 < len(plan) else dur) - a
    out = f"{R}/clips/{sid}.mp4"
    fr = sorted(glob.glob(f"{R}/{sid}/f_*.jpg")); first = int(os.path.basename(fr[0])[2:6])
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-framerate", str(FPS), "-start_number", str(first), "-i", f"{R}/{sid}/f_%04d.jpg",
                    "-vf", "minterpolate=fps=30:mi_mode=mci:mc_mode=aobmc:vsbmc=1,scale=1080:1920:flags=lanczos,tpad=stop_mode=clone:stop_duration=2,eq=saturation=1.15:contrast=1.05",
                    "-t", f"{L:.3f}", "-c:v", "libx264", "-preset", "veryfast", "-crf", "16", "-pix_fmt", "yuv420p", out], check=True)
    lst.append(f"file '{os.path.abspath(out)}'")
open(f"{R}/clips/list.txt", "w").write("\n".join(lst))
subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "concat", "-safe", "0", "-i", f"{R}/clips/list.txt", "-i", f"{N}/mix.wav",
                "-vf", f"ass={N}/caps.ass", "-c:v", "libx264", "-preset", "medium", "-crf", "21", "-maxrate", "6M", "-bufsize", "12M",
                "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "160k", "-af", "loudnorm=I=-14:TP=-1.5", "-t", f"{dur:.2f}",
                "-movflags", "+faststart", OUT], check=True)
print("ok", OUT)
