#!/bin/bash
# Copies the finished loops into the app and makes the small previews and stills the interface uses. Needs ffmpeg.
cd "$(dirname "$0")/.."; L="../loops"; W=shared/www; mkdir -p shared/loops "$W/previews" "$W/posters"
put(){ [ -f "$L/$2" ] || { echo "missing: $2"; return; }; [ "$L/$2" -nt "shared/loops/$1.mp4" ] || return 0
  cp "$L/$2" "shared/loops/$1.mp4"
  ffmpeg -v error -y -i "$L/$2" -an -vf scale=640:-2 -c:v libx264 -preset medium -b:v 700k -maxrate 1M -bufsize 1M -pix_fmt yuv420p -g 60 -movflags +faststart "$W/previews/$1.mp4"
  ffmpeg -v error -y -ss "$3" -i "$L/$2" -frames:v 1 -vf scale=1280:-2 -q:v 4 "$W/posters/$1.jpg"; echo "updated: $1"; }
put logo "SDW Logo.mp4" 0; put sun "SDW Unconquered Sun.mp4" 4; put world "SDW Slow Down World.mp4" 8; put stand "SDW Last Stand.mp4" 2; put shield "SDW Shield.mp4" 8; put storm "SDW Storm.mp4" 5.8
