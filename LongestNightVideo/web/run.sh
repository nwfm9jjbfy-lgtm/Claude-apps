#!/bin/bash
# run.sh outdir chunk jobs [name-regex]
o=$1; mkdir -p $o; python3 plan.py $2 | grep -E "${4:-.}" > $o/q.txt
cat $o/q.txt | xargs -P $3 -L1 bash -c '[ -s '$o'/$0.mp4 ] || ONLY=$3 node render.js range $1 $2 '$o'/$0.mp4 > '$o'/$0.log 2>&1 || echo FAIL $0'
python3 plan.py $2 | awk '{print "file \x27"$1".mp4\x27"}' > $o/list.txt; echo finished
