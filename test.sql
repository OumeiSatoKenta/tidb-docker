-- TiDB動作確認スクリプト

-- 1. データベース作成
CREATE DATABASE IF NOT EXISTS test_tidb;
USE test_tidb;

-- 2. テストテーブル作成
CREATE TABLE IF NOT EXISTS products (
    id BIGINT PRIMARY KEY AUTO_INCREMENT,
    name VARCHAR(255) NOT NULL,
    description TEXT,
    price DECIMAL(10, 2) NOT NULL,
    stock INT NOT NULL DEFAULT 0,
    category VARCHAR(100),
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX idx_category (category),
    INDEX idx_price (price)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- 3. サンプルデータ挿入
INSERT INTO products (name, description, price, stock, category) VALUES
    ('ノートPC', '高性能ノートパソコン', 150000.00, 10, 'electronics'),
    ('マウス', 'ワイヤレスマウス', 3000.00, 50, 'electronics'),
    ('キーボード', 'メカニカルキーボード', 12000.00, 30, 'electronics'),
    ('モニター', '27インチ4Kモニター', 45000.00, 15, 'electronics'),
    ('デスク', '昇降式デスク', 35000.00, 5, 'furniture'),
    ('チェア', 'オフィスチェア', 28000.00, 8, 'furniture'),
    ('本棚', '5段本棚', 15000.00, 12, 'furniture'),
    ('ランプ', 'デスクランプ', 5000.00, 25, 'furniture');

-- 4. データ確認
SELECT * FROM products;

-- 5. カテゴリ別集計
SELECT 
    category,
    COUNT(*) as product_count,
    AVG(price) as avg_price,
    SUM(stock) as total_stock
FROM products
GROUP BY category;

-- 6. TiDBクラスタ情報確認
-- テーブル情報
SHOW TABLE STATUS LIKE 'products';

-- リージョン情報
SHOW TABLE products REGIONS;

-- 7. トランザクションテスト
START TRANSACTION;
UPDATE products SET stock = stock - 1 WHERE id = 1;
UPDATE products SET stock = stock + 1 WHERE id = 2;
SELECT * FROM products WHERE id IN (1, 2);
COMMIT;

-- 8. インデックス確認
SHOW INDEX FROM products;

-- 9. 実行計画確認
EXPLAIN SELECT * FROM products WHERE category = 'electronics' AND price > 10000;

-- 10. クリーンアップ（必要に応じて）
DROP TABLE IF EXISTS products;
DROP DATABASE IF EXISTS test_tidb;

SELECT 'TiDB動作確認完了！' as status;