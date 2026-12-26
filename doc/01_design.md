# 01. 設計

共通のDocker環境を、なぜこの構成にしたかと、確認した範囲をまとめる。使い方は [README](../README.md) にある。

---

## 1. バージョン

| 項目 | 選んだもの | 理由 |
|---|---|---|
| ROS 2 | Lyrical | 長期サポート版で、期限は2031年5月 |
| OS | Ubuntu 26.04 | Lyricalが正式に対応する |
| シミュレータ | Gazebo Jetty | Lyrical用のパッケージがaptで配られている |

元のイメージは、Docker公式の `ros:lyrical-ros-base` をダイジェストで固定している。aptで入れるパッケージは、ビルドした日の最新版になる。

---

## 2. ファイルの構成

| ファイル | 役割 |
|---|---|
| `Dockerfile` | 共通イメージ `ros-dev:lyrical` |
| `compose.yaml` | 基本の設定。画面もGPUも使わない |
| `compose.gui.yaml` | 画面を使うときに加える |
| `compose.gpu.yaml` | GPUで描画するときに加える |
| `compose.restricted.yaml`、`firewall/` | 内部ネットワークへの接続を止めるときに使う（[02](02_network-restriction.md)） |
| `ros-env` | ROS 2とワークスペースの設定を読んでから、コマンドを実行する |
| `ws-deps` | `package.xml` に書かれた依存パッケージを入れる |

画面とGPUを分けたのは、CIのように、どちらもない環境でも同じイメージを使うためである。

---

## 3. 設計の方針

**ソースコードと鍵をイメージに入れない。** ワークスペースは `/ws` として渡す。1つのイメージを、複数のプロジェクトで使える。

**管理者ではないユーザーで動かす。** コンテナの中のユーザーの番号を、PCのユーザーに合わせる。`/ws` に作ったファイルを、PC側でそのまま編集できる。管理者の権限は、`ws-deps` を実行するときだけ使う。

**画面はX11で表示する。** RVizがX11を必要とするため、Qtのアプリはすべて `QT_QPA_PLATFORM=xcb` で動かす。

**GPUは、描画用のデバイスだけを渡す。** `--privileged` は使わない。設定を誤ってもエラーにならず、CPUでの描画に切り替わるため、`glxinfo -B` で確かめる。

**`vcstool` を `vcs2l` に入れ替える。** 元のイメージに入っている `vcstool` の後継で、コマンド名は同じ `vcs` である。

---

## 4. PythonとROS 2の使い分け

`rclpy` などのROS 2のライブラリはaptで配られ、Ubuntu標準のPythonで動く。uvだけでは管理できない。

| 対象 | 使うもの |
|---|---|
| ROS 2のパッケージ | apt（`package.xml` に書き、`ws-deps` で入れる） |
| ROS 2以外のPythonパッケージ | uv（`uv venv --system-site-packages` で、ROS 2も読める仮想環境を作る） |
| ビルド、テスト、実行 | `colcon` と `ros2` |

---

## 5. 注意点

- **`network_mode: host` は使わない。** ROS 2とGazeboは、同じネットワークにいる相手を自動で見つけて通信する。同じネットワークで2つのGazeboを動かすと、混信してエラーになった。Composeのプロジェクト名（`docker compose -p <名前>`）を変えると、ネットワークが分かれる。
- 同じネットワークで複数のシステムを動かすときは、`ROS_DOMAIN_ID` と `GZ_PARTITION` を変える。
- **同じデスクトップに表示したアプリ同士は、互いの画面や入力を読める。** これはX11の仕様である。信用できないコードを動かすときは、`compose.gui.yaml` を使わない。
- CPUとメモリの上限は設けていない。必要なら `compose.override.yaml` などで `cpus` と `mem_limit` を加え、`COMPOSE_FILE` に並べる。

---

## 6. 画面のないサーバで使う

Swayを画面なしのモードで動かすと、Xwaylandを通してX11のアプリを表示し、画像で確認できる。

```bash
sudo apt-get install sway xwayland foot grim
WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 sway -c /dev/null &
ls /tmp/.X11-unix                               # X0 なら DISPLAY=:0
WAYLAND_DISPLAY=wayland-1 grim screenshot.png   # 画面を画像で保存する
```

`XDG_RUNTIME_DIR` が設定されている必要がある。`DISPLAY` は、`.env` に書くこともできる。

---

## 7. 確認した範囲

2026年12月に、Ubuntu 26.04、x86_64、AMDの内蔵GPUのPCで確認した。

| 確認したこと | 結果 |
|---|---|
| 画面もGPUも使わない構成で、C++のパッケージをビルドして実行する | 成功 |
| Pythonのパッケージのビルドと、`colcon test` | 成功 |
| 画面とGPUを使う構成で、RVizとGazeboを同時に動かす | 成功。コンテナの中のOpenGLはAMDのGPUを認識した |
| vcs2lで2つのリポジトリを取得する | 成功 |
| `ws-deps` で依存パッケージを入れる | 成功 |
| 2つのコンテナの間で、ROS 2のメッセージを送る | 成功 |
| uvの仮想環境から、`rclpy` とuvで入れたパッケージの両方を読む | 成功 |

画面は、Sway（画面なしのモード）のXwaylandで確認した。

**確認していないこと**

- 一般的なデスクトップ（GNOMEなど）への表示と、`xhost` の手順
- IntelのGPU、arm64
- 実機やUSB機器、別のPCで動くROS 2との通信
- `ros2 run` で起動したノードから、uvで入れたパッケージを読むこと
