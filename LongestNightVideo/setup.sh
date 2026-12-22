#!/bin/bash
# Fetch libraries, fonts and textures used by the renderer.
set -e
cd "$(dirname "$0")"
mkdir -p npm web/tex web/fonts
(cd npm && npm init -y >/dev/null && npm i three@0.188.0 @fontsource/noto-sans-sc @fontsource/montserrat)
F=npm/node_modules/@fontsource
cp $F/noto-sans-sc/files/noto-sans-sc-{chinese-simplified,latin}-{500,700,900}-normal.woff2 $F/montserrat/files/montserrat-latin-{500,600,700,800}-normal.woff2 web/fonts/
for n in earth_nightmap earth_daymap earth_clouds stars_milky_way; do
  curl -fsSL -A Mozilla/5.0 -o web/tex/8k_$n.jpg https://www.solarsystemscope.com/textures/download/8k_$n.jpg
done
curl -fsSL -A Mozilla/5.0 -o web/tex/monochrome_studio_02_2k.hdr https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/monochrome_studio_02_2k.hdr
pip install numpy scipy soundfile pyloudnorm
# picture printed on the jigsaw puzzle is rendered from the same Earth shader
(cd web && ONLY=pic node render.js still 0.5 ../pic && cp ../pic/t00.50.jpg tex/puzzle.jpg)
