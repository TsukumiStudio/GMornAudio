# GMornAudio

## 概要

IntroからLoopへ継ぎ目なく繋ぎ、BGM・SEの再生と音量保存をまとめて扱うGodotアドオン。

Intro終了時に別の再生ノードへ切り替えず、連結済みOGG一枚の`loop_offset`へ同じ音声ストリーム内で戻る。

## 動作環境

- Godot 4.x（4.7で確認）
- 連結ツールを使う場合はffmpeg / ffprobe

## 何ができるか

- Intro付きBGMを、フレームや別プレイヤーを跨がずLoopへ接続する。
- Webでも`loop_offset`が効くStream再生へ固定する。
- Intro無しの`<名前>_loop.ogg`も先頭から循環できる。
- BGM・SE・ジングルを分けて再生し、BGMとSEの音量をJSONへ保存する。
- 複数SEを同時再生し、BGMや全音声をフェードアウトする。
- 必要なBGM/SEバスが無い場合は実行時に用意する。

## 使い方

### 1. 取り込む

```sh
git submodule add https://github.com/TsukumiStudio/GMornAudio.git addons/gmorn_audio
```

Godotの「プロジェクト設定 → プラグイン」で`GMornAudio`を有効にする。`GMornAudio`というautoloadが登録される。

音源別音量のドックだけを使う場合は、プラグインを有効にする前に `gmorn_audio/autoload_enabled` を `false` にする。既定は `true`。既に自動読み込みを使っている作品では、再生や設定保存を呼び出していないことを確かめてから、Editor を閉じて `[autoload]` の `GMornAudio` 登録も外す。設定だけでは既存の登録を削除しない。次回起動時もドックは使え、再生ノードとバスは作られない。

### 2. IntroとLoopを連結する

```sh
python3 addons/gmorn_audio/tools/build_intro_loop.py \
  sound/title_intro.wav sound/title_loop.wav sound/title.ogg \
  --key title --manifest sound/loops.json
```

境界に既定3msの微小フェードを入れ、`loops.json`へIntroの長さを`loop_offset`として記録する。原本の拍の長さは変えない。

### 3. BGMとSEを鳴らす

```gdscript
GMornAudio.bgm("title")
GMornAudio.play("decision")
GMornAudio.jingle("day_change")
```

既定では`res://sound/title.ogg`と`res://sound/loops.json`を読む。同じ曲を再度指定しても頭から鳴らし直さない。

### 4. 音量とフェードを操作する

```gdscript
GMornAudio.set_volumes(0.8, 0.6)
GMornAudio.bgm_fade_out()
GMornAudio.fade_out_all(0.5)
```

音量は既定で`user://settings.json`へ保存される。

### 5. 設定を変える

`project.godot`の`[gmorn_audio]`で変更する。環境変数`GMORN_AUDIO_SOUND_ROOT`などを指定すると、プロジェクト設定より優先する。

```ini
[gmorn_audio]

sound_root="res://audio"
loop_info_path="res://audio/loops.json"
settings_path="user://audio_settings.json"
bgm_bus="Music"
se_bus="SFX"
voices=8
bgm_db=-6.0
fade_out=0.8
fade_in=1.2
```

### 6. 単体確認する

```sh
./verify.sh
./verify_mutation.sh
```

## ライセンス

Unlicense（パブリックドメイン）。


### 画面ごとに音を持つ

`gmorn_audio_channels.gd` を木に入れ、必要に応じて music_bus、voice_bus、effect_bus、effect_limit を初回再生前に指定する。自動読み込み、バスの作成、音量保存は行わない。
`effect(stream, gain)` は順番に再利用する再生器、`speak(stream)` は音声の長さを秒で返す。`loop_music(stream, seconds)` と `stop_bgm(seconds)` は秒数を渡すとフェードする。音源自体がループしない場合は終了通知で再開する。
再生前に `native_loop` を有効にすると、WAV・MP3・Ogg Vorbis のループを音源側で処理する。`looping(stream)` は有効なループ範囲を維持する。ループが無効な WAV は複製して全体を繰り返す。`music_playing()` で再生中か確認できる。
`play_sequence(streams, gap)` は専用の効果音チャンネルで、音の間に指定秒数を空けて順に鳴らす。新しい列の再生または `stop_sequence()` で待ち時間も取り消す。
画面を破棄する前に `release()` を呼び、音声ミキサーの更新を待つ。

## 音源別の音量

エディタの「音源別音量」ドックで `sound_root` の音源を選び、dBを調整して試聴・保存する。
入力欄でファイル名やフォルダー名を絞り込める。0 dBで補正を解除する。
保存先は `gmorn_audio/source_volume_path`（既定は `res://gmorn_audio_source_volumes.cfg`）。
配布物でも反映するには、選んだCFGをエクスポート設定の非リソースファイルに加える。
GMornAudioが再生するとき、既存の再生音量に補正を加える。実行中のゲームは次回起動時に設定を読み直す。
独自のプレイヤーでは `GMornAudio.source_volume_db(音源のリソースパス)` で補正値を取得できる。

## シーンが再生を管理する場合

シーンに置いたプレイヤーや音量設定を使う場合は、必要なスクリプトだけを読み込む。下記の3本は自動読み込み、バスの作成、設定の保存を行わない。

- `gmorn_bgm_players.gd` は手持ちのプレイヤーと消音時のdBを受け取る。曲の先頭に戻る場合は `prepare()` で待機し、`take_standby()` と `fade_out()` で引き継ぐ。旧プレイヤーで淡出するため、拍や画面の参照は `changed` で新しいプレイヤーへ切り替える。`set_loop()` は渡した音源を変更する。共有音源の設定を保つには複製を渡す。
- `gmorn_loop_clock.gd` は曲の切り替えで `reset()` する。フレーム更新で `advance()` を呼び、同じ周回を別の処理から参照するときは `peek()` で読む。
- `gmorn_one_shot_pool.gd` は親ノード、AudioStreamPlayer のシーン、バス名、待機数の上限を受け取る。再生中の効果音を切らず、終了したものだけを再利用する。同時発音数を固定する用途には `gmorn_audio_channels.gd` の `effect()` が使える。
