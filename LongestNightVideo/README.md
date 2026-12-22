# 《最长的一夜》

2026 年冬至夜科技事件短片，1920×1080 / 30fps / 67 秒，全部画面由代码逐帧渲染（three.js + GLSL），剪辑点对齐音乐小节与节拍。

## 重新渲染

```bash
./setup.sh                      # 下载 three.js、字体、地球贴图、HDRI
cd web
S=0.5 NS=1 ./run.sh ../pv 80 4  # 半分辨率预览
./run.sh ../fin 60 3            # 正式渲染（约 1.5–2 小时，4 核 CPU，无需 GPU）
cd .. && python3 audio.py       # 生成 mix.wav；需要自备 ref.wav（配乐所在视频的音轨，未入库）
ffmpeg -f concat -safe 0 -i fin/list.txt -i mix.wav -af "adelay=18|18" -c:v copy -c:a aac -b:a 320k -movflags +faststart final.mp4
python3 sync.py final.mp4       # 检查每个剪辑点与鼓点的偏差
```

依赖：Node + Playwright（Chromium）、Python 3、ffmpeg。

- `web/film.js`：剪辑表、字幕、每个镜头的调色
- `web/scenes/`：各镜头的模型与动画
- `web/plan.py`：镜头到帧号的对应
- 封面：`ONLY=cover node render.js still 1 ../cover`
- 只重渲一个镜头：`./run.sh ../fin 60 3 vault`（先删掉旧的 `vault_*.mp4`）

## 素材来源

- 地球与星空贴图：Solar System Scope（CC BY 4.0，基于 NASA 数据）
- HDRI：Poly Haven（CC0）
- 字体：Noto Sans SC、Montserrat（SIL OFL）
