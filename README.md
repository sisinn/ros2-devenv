# ros2-devenv

ROS 2 Lyricalの開発環境を、Docker上に作る

PCに直接ROS 2を入れずに、ビルド、テスト、シミュレーション、可視化ができる。
どのプロジェクトでも共通に使えるように、イメージには開発環境だけを入れ、ソースコードは外から渡す。

| 含まれるもの | 用途 |
|---|---|
| ROS 2 Lyrical（`ros-base`） | ROS 2の本体。Ubuntu 26.04で動く |
| Gazebo Jetty、`ros_gz` | シミュレーション |
| RViz、rqt | 可視化 |
| colcon、rosdep | ビルド、依存パッケージの導入 |
| vcs2l | 複数のGitリポジトリの管理 |
| uv | ROS以外のPythonパッケージの管理 |

## 必要なもの

- Linux（x86_64）
- Docker Engine と Docker Compose
- 空き容量 約10GB
- 画面を使う場合：X11のデスクトップ（WaylandのデスクトップではXwayland）
- GPUで描画する場合：Mesaで動くAMDまたはIntelのGPU。NVIDIAのドライバには対応していない

画面とGPUは、なくても使える。

## 準備

```bash
cp .env.example .env
```

`.env` の値を、次のコマンドの結果に合わせる。

| 項目 | 確認するコマンド |
|---|---|
| `HOST_UID`、`HOST_GID` | `id -u`、`id -g` |
| `RENDER_GID` | `stat -c %g /dev/dri/renderD128` |
| `COMPOSE_FILE` | 画面がなければ `compose.gui.yaml` を、GPUがなければ `compose.gpu.yaml` を外す |

```bash
docker compose build      # 数分かかる
docker compose up -d
```

## 使い方

コマンドの前に `ros-env` を付けると、ROS 2とワークスペースの設定が読み込まれる。

```bash
docker compose exec dev ros-env ros2 topic list
docker compose exec dev bash                       # 中で作業する（ros-env は不要）
docker compose down                                # 終わったら片付ける
```

### ビルドとテスト

`ws/src/` にパッケージを置く。ほかの場所のワークスペースを使うときは、`.env` の `ROS_WS` を変える。

```bash
docker compose exec -u root dev ws-deps            # 依存パッケージを入れる
docker compose exec dev ros-env colcon build
docker compose exec dev ros-env colcon test
docker compose exec dev ros-env colcon test-result --verbose
```

`ws-deps` で入れたパッケージは、コンテナを作り直すと消える。いつも使うものは、下の「プロジェクトごとの環境を作る」の方法でイメージに入れる。

### 複数のリポジトリを使う

使うリポジトリの一覧を `ws/ws.repos` に書く。

```yaml
repositories:
  examples:
    type: git
    url: https://github.com/ros2/examples.git
    version: lyrical
```

まとめて取得する。非公開のリポジトリの鍵をコンテナに渡さずに済むように、コンテナの外で実行する（`uvx` には [uv](https://docs.astral.sh/uv/) が必要）。

```bash
cd ws
uvx --from vcs2l vcs import src < ws.repos
uvx --from vcs2l vcs status src
```

### 画面を表示する

```bash
docker compose exec dev ros-env rviz2
docker compose exec dev ros-env gz sim shapes.sdf
```

- `Authorization required` などのエラーで表示できないときは、PC側で `xhost +si:localuser:$USER` を実行する。
- GPUを使っているかは、`docker compose exec dev ros-env glxinfo -B` で分かる。`renderer` が `llvmpipe` ならCPUで描画している。

画面がなくても、Gazeboは `gz sim -s --headless-rendering` でカメラなどのセンサーを含めて動く。

### 内部ネットワークへの接続を止める

生成AIが書いたコードなどを動かすときに、PCと内部ネットワークへの接続を止められる。インターネットには接続できる。
設定の方法は [doc/02_network-restriction.md](doc/02_network-restriction.md) にある。

## プロジェクトごとの環境を作る

必要なパッケージを加えたイメージを、別のリポジトリに作る。

```dockerfile
FROM ros-dev:lyrical
USER root
RUN apt-get update \
    && apt-get install -y --no-install-recommends ros-lyrical-navigation2 \
    && rm -rf /var/lib/apt/lists/*
USER ubuntu
```

画面やGPUの設定は、Composeの `extends` でこのリポジトリのファイルから読み込める。
実例は、TurtleBot3の自律移動を試す `ros2-devenv-turtlebot3-nav2` リポジトリにある。

## 設計

構成の理由、注意点、確認した範囲は [doc/01_design.md](doc/01_design.md) にある。

## ライセンス

[Apache License 2.0](LICENSE)

対象は、このリポジトリのファイルである。イメージに入るROS 2やGazeboなどのソフトウェアには、それぞれのライセンスが適用される。
