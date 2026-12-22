#!/bin/bash
# batch.sh name only times
rm -rf ../q_$1; ONLY=$2 timeout 95 node render.js still $3 ../q_$1 2>&1 | grep -v "ms$"; ./sheet.sh ../q_$1 ../q_$1.jpg 3 760
