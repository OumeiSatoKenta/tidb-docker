#!/bin/bash

# TiDB動作確認スクリプト
# 使用方法: chmod +x check_tidb.sh && ./check_tidb.sh

set -e

echo "========================================="
echo "TiDB クラスタ動作確認スクリプト"
echo "========================================="
echo ""

# 色の定義
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# .envファイルの読み込み
if [ -f .env ]; then
    export $(grep -v '^#' .env | xargs)
else
    echo -e "${RED}エラー: .envファイルが見つかりません${NC}"
    exit 1
fi

# 1. Dockerコンテナの状態確認
echo "1. Dockerコンテナの状態確認"
echo "-------------------------------------------"
if docker-compose ps | grep -q "Up"; then
    echo -e "${GREEN}✓ コンテナが起動しています${NC}"
    docker-compose ps
else
    echo -e "${RED}✗ コンテナが起動していません${NC}"
    echo "docker-compose up -d を実行してください"
    exit 1
fi
echo ""

# 2. PDのヘルスチェック
echo "2. PD (Placement Driver) ヘルスチェック"
echo "-------------------------------------------"
if curl -sf http://localhost:${PD0_CLIENT_PORT:-2379}/health > /dev/null; then
    echo -e "${GREEN}✓ PDは正常に動作しています${NC}"
    curl -s http://localhost:${PD0_CLIENT_PORT:-2379}/health | python3 -m json.tool
else
    echo -e "${RED}✗ PDに接続できません${NC}"
fi
echo ""

# 3. TiDBのヘルスチェック
echo "3. TiDB サーバー ヘルスチェック"
echo "-------------------------------------------"
if curl -sf http://localhost:${TIDB0_STATUS_PORT:-10080}/status > /dev/null; then
    echo -e "${GREEN}✓ TiDBは正常に動作しています${NC}"
    echo "TiDB Status:"
    curl -s http://localhost:${TIDB0_STATUS_PORT:-10080}/status | python3 -m json.tool | head -20
else
    echo -e "${RED}✗ TiDBに接続できません${NC}"
fi
echo ""

# 4. TiKVストアの状態確認
echo "4. TiKV ストア状態確認"
echo "-------------------------------------------"
STORES=$(curl -s http://localhost:${PD0_CLIENT_PORT:-2379}/pd/api/v1/stores)
STORE_COUNT=$(echo $STORES | python3 -c "import sys, json; print(json.load(sys.stdin)['count'])" 2>/dev/null || echo "0")

if [ "$STORE_COUNT" -ge 3 ]; then
    echo -e "${GREEN}✓ TiKVストア: ${STORE_COUNT}台が登録されています${NC}"
    echo $STORES | python3 -m json.tool | grep -A 5 "address"
else
    echo -e "${YELLOW}⚠ TiKVストア: ${STORE_COUNT}台しか登録されていません（推奨: 3台以上）${NC}"
fi
echo ""

# 5. MySQLクライアントでの接続テスト
echo "5. MySQL接続テスト"
echo "-------------------------------------------"

# パスワードオプションの設定
if [ -n "$TIDB_ROOT_PASSWORD" ]; then
    MYSQL_PWD_OPT="-p${TIDB_ROOT_PASSWORD}"
    export MYSQL_PWD="${TIDB_ROOT_PASSWORD}"
else
    MYSQL_PWD_OPT=""
fi

# MySQLクライアントがインストールされているか確認
if ! command -v mysql &> /dev/null; then
    echo -e "${YELLOW}⚠ MySQLクライアントがインストールされていません${NC}"
    echo "以下のコマンドでインストールできます:"
    echo "  macOS: brew install mysql-client"
    echo "  Ubuntu: sudo apt-get install mysql-client"
    echo ""
else
    # 接続テスト
    if mysql -h 127.0.0.1 -P ${TIDB0_PORT:-4000} -u root ${MYSQL_PWD_OPT} -e "SELECT VERSION();" 2>/dev/null; then
        echo -e "${GREEN}✓ TiDBへの接続に成功しました${NC}"
        echo ""
        echo "TiDBバージョン:"
        mysql -h 127.0.0.1 -P ${TIDB0_PORT:-4000} -u root ${MYSQL_PWD_OPT} -e "SELECT VERSION();"
        echo ""
        echo "データベース一覧:"
        mysql -h 127.0.0.1 -P ${TIDB0_PORT:-4000} -u root ${MYSQL_PWD_OPT} -e "SHOW DATABASES;"
    else
        echo -e "${RED}✗ TiDBへの接続に失敗しました${NC}"
        echo "パスワードを確認してください（.envのTIDB_ROOT_PASSWORD）"
    fi
fi
echo ""

# 6. クラスタ情報のサマリー
echo "6. クラスタ情報サマリー"
echo "-------------------------------------------"
echo "TiDBバージョン: ${TIDB_VERSION:-v8.5.0}"
echo "PD: http://localhost:${PD0_CLIENT_PORT:-2379}"
echo "TiDB Server 0: localhost:${TIDB0_PORT:-4000}"
echo "TiDB Server 1: localhost:${TIDB1_PORT:-4001}"
echo "TiDB Dashboard: http://localhost:${PD0_CLIENT_PORT:-2379}/dashboard"
echo ""

# 7. 接続情報
echo "7. Laravel/.env 設定例"
echo "-------------------------------------------"
echo "DB_CONNECTION=mysql"
echo "DB_HOST=127.0.0.1"
echo "DB_PORT=${TIDB0_PORT:-4000}"
echo "DB_DATABASE=your_database_name"
echo "DB_USERNAME=root"
echo "DB_PASSWORD=${TIDB_ROOT_PASSWORD}"
echo ""

echo "========================================="
echo -e "${GREEN}動作確認完了！${NC}"
echo "========================================="
echo ""
echo "次のステップ:"
echo "1. mysql -h 127.0.0.1 -P ${TIDB0_PORT:-4000} -u root -p でログイン"
echo "2. test.sql を実行してデータ投入テスト"
echo "3. Laravelから接続テスト"