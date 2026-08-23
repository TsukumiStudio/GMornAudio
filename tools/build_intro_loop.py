# -*- coding: utf-8 -*-
"""IntroとLoopを一枚のOGGへ連結し、Godot用loop_offsetを書き出す。"""
import argparse
import json
import os
import shutil
import subprocess


def encoder():
    output = subprocess.run(
        ["ffmpeg", "-hide_banner", "-encoders"], capture_output=True, text=True, check=True
    ).stdout
    if "libvorbis" in output:
        return ["-c:a", "libvorbis"]
    return ["-c:a", "vorbis", "-strict", "-2"]


def audio_info(path):
    output = subprocess.run(
        [
            "ffprobe", "-v", "error", "-select_streams", "a:0", "-show_entries",
            "stream=duration,duration_ts,time_base,sample_rate,channels", "-of", "json", path,
        ],
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    stream = json.loads(output)["streams"][0]
    if stream.get("duration_ts") is not None and stream.get("time_base"):
        numerator, denominator = (int(value) for value in stream["time_base"].split("/"))
        duration = int(stream["duration_ts"]) * numerator / denominator
    else:
        duration = float(stream["duration"])
    return duration, int(stream["sample_rate"]), int(stream["channels"])


def build_pair(intro, loop, output, fade_seconds=0.003, quality="6", codec=None):
    intro_duration, intro_rate, intro_channels = audio_info(intro)
    loop_duration, loop_rate, loop_channels = audio_info(loop)
    if (intro_rate, intro_channels) != (loop_rate, loop_channels):
        raise ValueError("intro と loop の音声形式が違う")
    fade = min(fade_seconds, intro_duration / 4.0, loop_duration / 4.0)
    filters = (
        "[0:a]afade=t=out:st=%.9f:d=%.9f[i];"
        "[1:a]afade=t=in:st=0:d=%.9f,afade=t=out:st=%.9f:d=%.9f[l];"
        "[i][l]concat=n=2:v=0:a=1[out]"
    ) % (intro_duration - fade, fade, fade, loop_duration - fade, fade)
    os.makedirs(os.path.dirname(os.path.abspath(output)), exist_ok=True)
    subprocess.run(
        ["ffmpeg", "-y", "-loglevel", "error", "-i", intro, "-i", loop,
         "-filter_complex", filters, "-map", "[out]"]
        + (codec or encoder())
        + ["-q:a", str(quality), output],
        check=True,
    )
    return {
        "loop_offset": round(intro_duration, 9),
        "sample_rate": intro_rate,
        "channels": intro_channels,
        "seam_fade": fade,
        "file": os.path.basename(output),
    }


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("intro")
    parser.add_argument("loop")
    parser.add_argument("output")
    parser.add_argument("--key", required=True)
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--fade-ms", type=float, default=3.0)
    parser.add_argument("--quality", default="6")
    args = parser.parse_args()
    if shutil.which("ffmpeg") is None or shutil.which("ffprobe") is None:
        raise SystemExit("ffmpeg と ffprobe が必要")
    info = build_pair(
        args.intro, args.loop, args.output, args.fade_ms / 1000.0, args.quality
    )
    manifest = {}
    if os.path.exists(args.manifest):
        with open(args.manifest, encoding="utf-8") as file:
            manifest = json.load(file)
    manifest[args.key] = info
    os.makedirs(os.path.dirname(os.path.abspath(args.manifest)), exist_ok=True)
    with open(args.manifest, "w", encoding="utf-8") as file:
        json.dump(manifest, file, ensure_ascii=False, indent=2, sort_keys=True)
        file.write("\n")
    print("%s: loop_offset %.9f 秒" % (args.key, info["loop_offset"]))


if __name__ == "__main__":
    main()
