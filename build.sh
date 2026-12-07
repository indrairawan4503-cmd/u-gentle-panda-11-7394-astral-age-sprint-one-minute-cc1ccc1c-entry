#!/usr/bin/env bash
# Build video.mp4 (1080x1920, 60 s, H.264 + AAC) and keyframes.jpg
# for variant B — "The Star Cartographer".
# 8 shots x ~8.17 s, 0.75 s crossfades -> 60.08 s total.
# Soundtrack is synthesised with ffmpeg only (layered sine pads).
set -euo pipefail
cd "$(dirname "$0")"

FRAMES="assets/frames"
TITLED="assets/titled"
WORK="assets/work"
mkdir -p "$TITLED" "$WORK"

# --- 1. Normalise frames to 1080x1920 JPEG -------------------------------
python3 - "$FRAMES" <<'PY'
import glob, os, sys
from PIL import Image
frames = sorted(glob.glob(os.path.join(sys.argv[1], "media-generation-shot*.webp")))
assert len(frames) == 8, f"expected 8 frames, found {len(frames)}"
for i, f in enumerate(frames, 1):
    img = Image.open(f).convert("RGB")
    # 1152x2048 -> 1080x1920 centre crop (same 9:16 ratio, exact size)
    img = img.resize((1080, 1920), Image.LANCZOS)
    img.save(os.path.join(sys.argv[1], f"shot{i}.jpg"), quality=92)
    print(f"shot{i}.jpg from {os.path.basename(f)}")
PY

# --- 2. Title overlay on shot 1 ------------------------------------------
python3 assets/make_titles.py
cp "$TITLED/shot1.jpg" "$WORK/shot1.jpg"
for i in 2 3 4 5 6 7 8; do cp "$FRAMES/shot$i.jpg" "$WORK/shot$i.jpg"; done

# --- 3. Animate each shot: slow zoom (245 frames @ 30 fps = 8.1667 s) -----
for i in 1 2 3 4 5 6 7 8; do
  ffmpeg -v error -y -loop 1 -i "$WORK/shot$i.jpg" \
    -vf "zoompan=z='min(zoom+0.00035,1.085)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=245:s=1080x1920:fps=30,format=yuv420p" \
    -t 8.1667 -c:v libx264 -preset medium -crf 30 "$WORK/clip$i.mp4"
done

# --- 4. Crossfade chain (0.75 s fades) -> 60.08 s -------------------------
ffmpeg -v error -y \
  -i "$WORK/clip1.mp4" -i "$WORK/clip2.mp4" -i "$WORK/clip3.mp4" -i "$WORK/clip4.mp4" \
  -i "$WORK/clip5.mp4" -i "$WORK/clip6.mp4" -i "$WORK/clip7.mp4" -i "$WORK/clip8.mp4" \
  -filter_complex "\
[0:v][1:v]xfade=transition=fade:duration=0.75:offset=7.4167[x1];\
[x1][2:v]xfade=transition=fade:duration=0.75:offset=14.8333[x2];\
[x2][3:v]xfade=transition=fade:duration=0.75:offset=22.25[x3];\
[x3][4:v]xfade=transition=fade:duration=0.75:offset=29.6667[x4];\
[x4][5:v]xfade=transition=fade:duration=0.75:offset=37.0833[x5];\
[x5][6:v]xfade=transition=fade:duration=0.75:offset=44.5[x6];\
[x6][7:v]xfade=transition=fade:duration=0.75:offset=51.9167[vout]" \
  -map "[vout]" -c:v libx264 -preset medium -crf 30 -pix_fmt yuv420p \
  "$WORK/video_silent.mp4"

# --- 5. Original ambient synth-pad soundtrack (ffmpeg only) --------------
# Four 15 s chords: Am - F - C - G. Each chord = 3 sine voices + a soft
# high shimmer, slow fades in/out, gentle tremolo, echo for space.
make_chord() { # freq1 freq2 freq3 out
  ffmpeg -v error -y \
    -f lavfi -i "sine=frequency=$1:duration=15" \
    -f lavfi -i "sine=frequency=$2:duration=15" \
    -f lavfi -i "sine=frequency=$3:duration=15" \
    -f lavfi -i "sine=frequency=$(python3 -c "print($1*4)"):duration=15" \
    -f lavfi -i "sine=frequency=$(python3 -c "print($1/2)"):duration=15" \
    -filter_complex "[0:a]volume=0.30[a0];[1:a]volume=0.26[a1];[2:a]volume=0.22[a2];[3:a]volume=0.08,tremolo=f=0.12:d=0.6[a3];[4:a]volume=0.20,lowpass=f=160[a4];[a0][a1][a2][a3][a4]amix=inputs=5:normalize=0,afade=t=in:st=0:d=3,afade=t=out:st=12:d=3,lowpass=f=2400[aout]" \
    -map "[aout]" -c:a pcm_s16le "$4"
}
make_chord 110.00 130.81 164.81 "$WORK/chord1.wav"
make_chord  87.31 110.00 130.81 "$WORK/chord2.wav"
make_chord 130.81 164.81 196.00 "$WORK/chord3.wav"
make_chord  98.00 123.47 146.83 "$WORK/chord4.wav"
printf "file '%s/chord1.wav'\nfile '%s/chord2.wav'\nfile '%s/chord3.wav'\nfile '%s/chord4.wav'\n" "$PWD/$WORK" "$PWD/$WORK" "$PWD/$WORK" "$PWD/$WORK" > "$WORK/chords.txt"
ffmpeg -v error -y -f concat -safe 0 -i "$WORK/chords.txt" \
  -af "aecho=0.8:0.7:60|110:0.28|0.18,volume=1.5,afade=t=out:st=57:d=3" \
  -c:a pcm_s16le "$WORK/pad.wav"

# --- 6. Mux video + audio -------------------------------------------------
ffmpeg -v error -y -i "$WORK/video_silent.mp4" -i "$WORK/pad.wav" \
  -map 0:v -map 1:a -c:v copy -c:a aac -b:a 128k -shortest -movflags +faststart \
  video.mp4

# --- 7. keyframes.jpg — EXACT commands from the refpack -------------------
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 video.mp4)
for i in 0 1 2 3 4 5 6 7; do T=$(awk -v i=$i -v d="$D" 'BEGIN { printf "%.3f", (i + 0.5) * d / 8 }'); ffmpeg -v error -y -ss "$T" -i video.mp4 -frames:v 1 -vf "scale=248:441:force_original_aspect_ratio=decrease,pad=248:441:(ow-iw)/2:(oh-ih)/2:black" still-$i.png; done
ffmpeg -v error -y -i still-%d.png -vf "tile=4x2:padding=4:color=black" -frames:v 1 -q:v 3 keyframes.jpg
rm -f still-*.png
echo "duration: $D"
ffprobe -v error -show_entries stream=codec_name,width,height -show_entries format=duration,size -of default=noprint_wrappers=1 video.mp4
ls -la video.mp4 keyframes.jpg
