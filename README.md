# docker-dnscrypt-proxy

[DNSCrypt/dnscrypt-proxy](https://github.com/DNSCrypt/dnscrypt-proxy) をソースからビルドして実行するための最小構成のマルチステージ Docker イメージです。

- **ビルダー**: `golang`（Alpine ベース）上で `CGO_ENABLED=0` の静的バイナリをビルド
- **ランタイム**: `alpine`（`ca-certificates` のみ追加）
- **デフォルト起動コマンド**: `/usr/local/bin/dnscrypt-proxy -config /config/dnscrypt-proxy.toml`

ベースイメージや `DNSCRYPT_PROXY_VERSION` のバージョンは [Dockerfile](./Dockerfile) で定義しており、[renovate.json](./renovate.json) によって自動更新します。

## Pi-hole 連携構成例

### ディレクトリ構成

```text
docker-pi-hole/
├── compose.yaml
├── etc-pihole/
├── etc-dnsmasq.d/
└── dnscrypt-proxy/          # このリポジトリを clone
    ├── Dockerfile
    └── dnscrypt-proxy.toml  # 独自の設定ファイルを配置
```

### `compose.yaml`

```yaml
services:
  pihole:
    container_name: pihole
    image: pihole/pihole:latest
    network_mode: host
    environment:
      TZ: Asia/Tokyo
    volumes:
      - ./etc-pihole/:/etc/pihole/
      - ./etc-dnsmasq.d/:/etc/dnsmasq.d/
    restart: unless-stopped
  doh-quad9:
    container_name: doh-quad9
    build:
      context: ./dnscrypt-proxy
      dockerfile: Dockerfile
    network_mode: host
    volumes:
      - ./dnscrypt-proxy/dnscrypt-proxy.toml:/config/dnscrypt-proxy.toml:ro
    restart: unless-stopped
```

### `dnscrypt-proxy.toml` 最小例（Quad9 DoH）

`network_mode: host` で Pi-hole と共存させるため、`listen_addresses` は Pi-hole が使うポート `53` 以外（例: `5053`）を指定します。

```toml
listen_addresses = ['127.0.0.1:5053']
server_names = ['quad9-doh-ip4-port443-filter-pri']

ipv4_servers = true
ipv6_servers = false
dnscrypt_servers = false
doh_servers = true

require_dnssec = true
require_nolog = true
require_nofilter = false
```

全設定項目は上流の [example-dnscrypt-proxy.toml](https://github.com/DNSCrypt/dnscrypt-proxy/blob/master/dnscrypt-proxy/example-dnscrypt-proxy.toml) を参照してください。

### Pi-hole 側の設定

Pi-hole 管理画面の **Settings → DNS** で Custom Upstream DNS に `dnscrypt-proxy.toml` の `listen_addresses` と同じアドレス・ポート（上記例の場合は `127.0.0.1#5053`）を指定します。

## 運用手順（起動・更新・動作確認）

### 起動（初回ビルド含む）

```bash
cd docker-pi-hole
docker compose up -d --build
```

### 更新

`dnscrypt-proxy/` を `git pull` したあとにリビルドして再起動します。

```bash
git -C dnscrypt-proxy pull
docker compose build --pull --no-cache doh-quad9 && docker compose up -d
```

### `dnscrypt-proxy` バージョンの上書き

`Dockerfile` を編集せずにビルド引数 `DNSCRYPT_PROXY_VERSION` でバージョンを指定できます。

```yaml
# compose.yaml の doh-quad9
    build:
      context: ./dnscrypt-proxy
      dockerfile: Dockerfile
      args:
        DNSCRYPT_PROXY_VERSION: <version>
```

### 動作確認

```bash
# ログ確認
docker compose logs -f doh-quad9

# バージョン確認
docker exec doh-quad9 dnscrypt-proxy -version

# 名前解決テスト（ポートは listen_addresses に合わせる）
dig @127.0.0.1 -p 5053 example.com
```

## 単体での利用（`docker build` / `docker run`）

```bash
# ビルド
docker build -t dnscrypt-proxy .

# 別バージョンを指定してビルド
docker build --build-arg DNSCRYPT_PROXY_VERSION=<version> -t dnscrypt-proxy .

# 起動
docker run -d --name dnscrypt-proxy --network host \
  -v "$(pwd)/dnscrypt-proxy.toml:/config/dnscrypt-proxy.toml:ro" \
  --restart unless-stopped \
  dnscrypt-proxy
```
