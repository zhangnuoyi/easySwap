-- 初始化索引状态表，设置起始区块号
-- 建议设置为部署合约的区块号或当前最新区块号
INSERT INTO ob_indexed_status (chain_id, last_indexed_block, last_indexed_time, index_type, create_time, update_time)
VALUES 
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 0, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- activity
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 1, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- trade info
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 2, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- listing
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 3, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- sale
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 4, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- exchange
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 5, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000), -- floor price
    (11155111, 4900000, UNIX_TIMESTAMP() * 1000, 6, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000); -- orderbook event

-- 插入测试NFT集合信息到全局集合表
INSERT INTO ob_global_collection_sepolia (collection_address, token_standard, import_status, create_time, update_time)
VALUES ('0x507f7ed7a0dA2A0d27cB793b7d0642f2B5a1f144', 721, 1, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000);

-- 插入详细的NFT集合信息
INSERT INTO ob_collection_sepolia (symbol, chain_id, auth, token_standard, name, creator, address, owner_amount, item_amount, description, website, twitter, discord, instagram, floor_price, sale_price, volume_total, image_uri, banner_uri, opensea_ban_scan, is_syncing, history_sale_sync, history_overview, floor_price_status, create_time, update_time)
VALUES ('TESTNFT', 11155111, 0, 721, 'Test NFT Collection', '0x1acc1B0343a612Fc7E1763932269eA78a465A2A9', '0x507f7ed7a0dA2A0d27cB793b7d0642f2B5a1f144', 1, 3, 'Test NFT collection for EasySwap market', '', '', '', '', 0, 0, 0, '', '', 0, 1, 0, 0, 0, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000);

-- 插入集合导入记录
INSERT INTO ob_collection_import_record_sepolia (collection_address, msg, finished_stage, create_time, update_time)
VALUES ('0x507f7ed7a0dA2A0d27cB793b7d0642f2B5a1f144', 'Initial import', 1, UNIX_TIMESTAMP() * 1000, UNIX_TIMESTAMP() * 1000);
