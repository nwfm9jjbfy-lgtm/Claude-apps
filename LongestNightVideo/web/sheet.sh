#!/bin/bash
# sheet.sh dir out cols
n=$(ls $1/*.jpg|wc -l); c=${3:-2}; ffmpeg -v error -y -pattern_type glob -i "$1/*.jpg" -vf "scale=${4:-960}:-1,tile=${c}x$(((n+c-1)/c)):padding=4" -frames:v 1 -q:v 3 $2
