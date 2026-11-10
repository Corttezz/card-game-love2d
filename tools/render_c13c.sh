set -e
cd "$(dirname "$0")/.."
B=build/trailer
N13=${N13:-runemoire_trailer_c13}
N=${N:-runemoire_trailer_c13c}
export TRAILER_SRC="${TRAILER_SRC:-$APPDATA/LOVE/card-game-trailer-c11/trailer}"
if [ ! -f "$B/${N13}_raw.mp4" ]; then
  TRAILER_CUT=trailer_c13_cut C13_SHOP=1 TRAILER_NO_LOUDNORM=1 TRAILER_NO_REVIEW=1 TRAILER_STEM=$B/${N13}_music.f32 python tools/trailer_v3.py "$N13"
  mv -f "$B/$N13.mp4" "$B/${N13}_raw.mp4"
fi
python - "$B" "$N13" <<'EOF'
import os, sys, subprocess
import numpy as np
B, N13 = sys.argv[1], sys.argv[2]
sys.path.insert(0, 'tools')
import trailer_v3 as v
import trailer_c13c_cut as c
spec = c.CUTS[c.NAME]
st, tot = v.plan(spec['edl'])
os.environ['TRAILER_STEM'] = os.path.join(B, c.NAME + '_music.f32')
a = v.mix_audio(spec, st, tot)
f32 = os.path.join(B, c.NAME + '.f32')
a.astype(np.float32).tofile(f32)
out = os.path.join(B, c.NAME + '_raw.mp4')
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', os.path.join(B, N13 + '_raw.mp4'), '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', f32,
                '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-c:a', 'aac', '-b:a', '320k', '-shortest', '-movflags', '+faststart', out], check=True)
os.remove(f32)
print('[ok]', out, round(tot, 3))
EOF
ffmpeg -v error -y -i $B/${N}_raw.mp4 -vn -c:a pcm_f32le $B/${N}_raw.wav
lim="aresample=192000,alimiter=limit=0.85:attack=1:release=60:level=disabled,aresample=48000"
meas() { ffmpeg -nostats -i "$1" -af ebur128=peak=true -f null - 2>&1 | grep -E "^\s+I:" | tail -1 | awk '{print $2}'; }
I0=$(meas $B/${N}_raw.wav)
G=$(python -c "print(round(-14.0-($I0),2))")
for k in 1 2 3; do
  ffmpeg -v error -y -i $B/${N}_raw.wav -af "volume=${G}dB,$lim" -c:a pcm_f32le $B/${N}_fin.wav
  I=$(meas $B/${N}_fin.wav)
  G=$(python -c "print(round($G+(-14.0-($I)),2))")
  echo "pass $k I=$I next G=$G"
done
ffmpeg -v error -y -i $B/${N}_raw.wav -af "volume=${G}dB,$lim" -c:a pcm_f32le $B/${N}_fin.wav
echo "$G" > $B/${N}_gain.txt
ffmpeg -v error -y -i $B/${N}_raw.mp4 -i $B/${N}_fin.wav -map 0:v -map 1:a -c:v copy -c:a aac -b:a 320k -movflags +faststart $B/$N.mp4
ffmpeg -v error -y -i $B/$N.mp4 -vf "scale=1280:720:flags=lanczos" -c:v libx264 -preset slow -crf 14 -pix_fmt yuv420p -tune animation -c:a copy -movflags +faststart $B/${N}_720p.mp4
rm -f "${B:?}/${N}_raw.wav" "${B:?}/${N}_fin.wav"
echo "[ok] $N gain $G"
