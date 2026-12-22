-- Loads all 33 clean CSV files from data\processed\truth\ into DF_ERP in FK-safe order.
-- Before running in SSMS:
--   1. Scripts 01 through 04 in sql\erp\ must have succeeded.
--   2. Generate the data first: `uv run dfgen generate --profile full --out data`
--      (data\ is not in Git, so every team member generates it locally).
--   3. Edit the ONE line marked "EDIT THIS" below: the folder you cloned the repo into,
--      for example C:\Users\you\DataForge. A trailing backslash is fine.
--   4. Press F5. Takes about 1 to 3 minutes.
-- Safe to re-run: it first checks that all 33 files can be read (a wrong path changes nothing),
-- then deletes existing rows (children before parents), reloads every table, and validates all
-- foreign keys and CHECK constraints so they are marked trusted. A re-run takes longer (about
-- 5 to 7 minutes) because of the deletes.
-- BULK INSERT reads the files as the SQL Server service account, not as you. SQL Server must run
-- on the same machine as the files, and that account needs read access to the repo folder (see
-- the error message below if it does not).
-- Note: data\raw\extracts\ holds the intentionally dirty CSVs (DQ01-DQ17) for Phase 4 ETL practice.

USE DF_ERP;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @repo NVARCHAR(400) = N'C:\PATH_TO_REPO';   -- EDIT THIS: your local clone path

IF @repo LIKE N'%PATH_TO_REPO%'
    THROW 50001, N'Edit the @repo line near the top of 05_load_truth_data.sql to your local clone path, then run again.', 1;
IF RIGHT(@repo, 1) = N'\' SET @repo = LEFT(@repo, LEN(@repo) - 1);

-- FK-safe load order: every parent before its children.
DECLARE @tables TABLE (seq INT NOT NULL PRIMARY KEY, table_name SYSNAME NOT NULL);
INSERT INTO @tables (seq, table_name) VALUES
    ( 1, N'ref.state'),
    ( 2, N'ref.location'),
    ( 3, N'ref.product_department'),
    ( 4, N'ref.item_category'),
    ( 5, N'ref.item'),
    ( 6, N'ref.item_price_history'),
    ( 7, N'ref.department'),
    ( 8, N'ref.reason_code'),
    ( 9, N'ref.service_area'),
    (10, N'ref.freight_rate'),
    (11, N'proc.supplier'),
    (12, N'proc.supplier_item'),
    (13, N'proc.purchase_order'),
    (14, N'proc.purchase_order_line'),
    (15, N'proc.goods_receipt'),
    (16, N'proc.goods_receipt_line'),
    (17, N'mfg.bom'),
    (18, N'mfg.production_order'),
    (19, N'mfg.production_issue'),
    (20, N'inv.item_location_policy'),
    (21, N'inv.stock_transfer'),
    (22, N'sales.customer'),
    (23, N'sales.sales_order'),
    (24, N'sales.sales_order_line'),
    (25, N'sales.shipment'),
    (26, N'inv.inventory_transaction'),   -- after all five referenced parent tables
    (27, N'fin.supplier_invoice'),
    (28, N'fin.supplier_invoice_line'),
    (29, N'fin.supplier_payment'),
    (30, N'fin.customer_invoice'),
    (31, N'fin.customer_receipt'),
    (32, N'fin.budget'),
    (33, N'fin.operating_expense');

DECLARE @seq INT, @name SYSNAME, @target NVARCHAR(300), @file NVARCHAR(600), @sql NVARCHAR(MAX);
DECLARE @msg NVARCHAR(2048);

-- 0. Check that every file can be read BEFORE anything is deleted, so a wrong path or a missing
--    file never leaves you with an empty database. Reads only the header line of each file.
CREATE TABLE #probe (line NVARCHAR(MAX));
DECLARE probe_cur CURSOR LOCAL FAST_FORWARD FOR SELECT table_name FROM @tables ORDER BY seq;
OPEN probe_cur;
FETCH NEXT FROM probe_cur INTO @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @file = @repo + N'\data\processed\truth\' + @name + N'.csv';
    SET @sql = N'BULK INSERT #probe FROM ''' + REPLACE(@file, N'''', N'''''') + N''''
             + N' WITH (LASTROW = 1, ROWTERMINATOR = ''0x0a'', FIELDTERMINATOR = ''0x01'', CODEPAGE = ''65001'');';
    BEGIN TRY
        EXEC sys.sp_executesql @sql;
    END TRY
    BEGIN CATCH
        SET @msg = CONCAT(
            N'Cannot read ', @file, N': ', ERROR_MESSAGE(),
            N' -- Nothing was changed. Check the @repo path, run `uv run dfgen generate --profile full --out data`,'
          + N' and make sure the SQL Server service account (for example NT Service\MSSQLSERVER) can read the'
          + N' repo folder: right-click the folder > Properties > Security > Edit > Add, then grant Read.');
        CLOSE probe_cur;
        DEALLOCATE probe_cur;
        THROW 50003, @msg, 1;
    END CATCH;
    FETCH NEXT FROM probe_cur INTO @name;
END;
CLOSE probe_cur;
DEALLOCATE probe_cur;
DROP TABLE #probe;

-- 1. Clear any earlier load, children first, so the script can be run again.
DECLARE clear_cur CURSOR LOCAL FAST_FORWARD FOR SELECT table_name FROM @tables ORDER BY seq DESC;
OPEN clear_cur;
FETCH NEXT FROM clear_cur INTO @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @target = QUOTENAME(PARSENAME(@name, 2)) + N'.' + QUOTENAME(PARSENAME(@name, 1));
    SET @sql = N'IF EXISTS (SELECT 1 FROM ' + @target + N') DELETE FROM ' + @target + N';';
    EXEC sys.sp_executesql @sql;
    FETCH NEXT FROM clear_cur INTO @name;
END;
CLOSE clear_cur;
DEALLOCATE clear_cur;

-- 2. Load every file.
DECLARE load_cur CURSOR LOCAL FAST_FORWARD FOR SELECT seq, table_name FROM @tables ORDER BY seq;
OPEN load_cur;
FETCH NEXT FROM load_cur INTO @seq, @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @target = QUOTENAME(PARSENAME(@name, 2)) + N'.' + QUOTENAME(PARSENAME(@name, 1));
    SET @file = @repo + N'\data\processed\truth\' + @name + N'.csv';
    SET @sql = N'BULK INSERT ' + @target + N' FROM ''' + REPLACE(@file, N'''', N'''''') + N''''
             + N' WITH (FORMAT = ''CSV'', FIRSTROW = 2, FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'','
             + N' CODEPAGE = ''65001'', KEEPNULLS, TABLOCK);';
    BEGIN TRY
        EXEC sys.sp_executesql @sql;
        PRINT CONCAT(RIGHT(CONCAT(N'0', @seq), 2), N'. ', @name, N': ', @@ROWCOUNT, N' rows');
    END TRY
    BEGIN CATCH
        SET @msg = CONCAT(
            N'Loading ', @name, N' from ', @file, N' failed: ', ERROR_MESSAGE(),
            CASE WHEN ERROR_NUMBER() IN (4860, 4861)
                 THEN N' -- Check that the file exists (run dfgen generate) and that the SQL Server service'
                    + N' account (for example NT Service\MSSQLSERVER) can read the repo folder:'
                    + N' right-click the folder > Properties > Security > Edit > Add, then grant Read.'
                 ELSE N'' END);
        CLOSE load_cur;
        DEALLOCATE load_cur;
        THROW 50002, @msg, 1;
    END CATCH;
    FETCH NEXT FROM load_cur INTO @seq, @name;
END;
CLOSE load_cur;
DEALLOCATE load_cur;

-- 3. BULK INSERT skips constraint checks and leaves the constraints marked untrusted; validate every
--    foreign key and CHECK constraint now so the data is proven clean and the optimizer can trust them.
DECLARE check_cur CURSOR LOCAL FAST_FORWARD FOR SELECT table_name FROM @tables ORDER BY seq;
OPEN check_cur;
FETCH NEXT FROM check_cur INTO @name;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @target = QUOTENAME(PARSENAME(@name, 2)) + N'.' + QUOTENAME(PARSENAME(@name, 1));
    SET @sql = N'ALTER TABLE ' + @target + N' WITH CHECK CHECK CONSTRAINT ALL;';
    EXEC sys.sp_executesql @sql;
    FETCH NEXT FROM check_cur INTO @name;
END;
CLOSE check_cur;
DEALLOCATE check_cur;

SELECT
    (SELECT COUNT(*) FROM sys.foreign_keys WHERE is_not_trusted = 1)
  + (SELECT COUNT(*) FROM sys.check_constraints WHERE is_not_trusted = 1) AS untrusted_constraints_expect_0;
GO

-- 4. Row-count verification query (compare against docs/data-model/oltp_data_dictionary.md section 1.1)
SELECT 'ref.state' AS table_name, COUNT(*) AS row_count FROM ref.state
UNION ALL SELECT 'ref.location', COUNT(*) FROM ref.location
UNION ALL SELECT 'ref.product_department', COUNT(*) FROM ref.product_department
UNION ALL SELECT 'ref.item_category', COUNT(*) FROM ref.item_category
UNION ALL SELECT 'ref.item', COUNT(*) FROM ref.item
UNION ALL SELECT 'ref.item_price_history', COUNT(*) FROM ref.item_price_history
UNION ALL SELECT 'ref.department', COUNT(*) FROM ref.department
UNION ALL SELECT 'ref.reason_code', COUNT(*) FROM ref.reason_code
UNION ALL SELECT 'ref.service_area', COUNT(*) FROM ref.service_area
UNION ALL SELECT 'ref.freight_rate', COUNT(*) FROM ref.freight_rate
UNION ALL SELECT 'proc.supplier', COUNT(*) FROM [proc].supplier
UNION ALL SELECT 'proc.supplier_item', COUNT(*) FROM [proc].supplier_item
UNION ALL SELECT 'proc.purchase_order', COUNT(*) FROM [proc].purchase_order
UNION ALL SELECT 'proc.purchase_order_line', COUNT(*) FROM [proc].purchase_order_line
UNION ALL SELECT 'proc.goods_receipt', COUNT(*) FROM [proc].goods_receipt
UNION ALL SELECT 'proc.goods_receipt_line', COUNT(*) FROM [proc].goods_receipt_line
UNION ALL SELECT 'mfg.bom', COUNT(*) FROM mfg.bom
UNION ALL SELECT 'mfg.production_order', COUNT(*) FROM mfg.production_order
UNION ALL SELECT 'mfg.production_issue', COUNT(*) FROM mfg.production_issue
UNION ALL SELECT 'inv.item_location_policy', COUNT(*) FROM inv.item_location_policy
UNION ALL SELECT 'inv.stock_transfer', COUNT(*) FROM inv.stock_transfer
UNION ALL SELECT 'inv.inventory_transaction', COUNT(*) FROM inv.inventory_transaction
UNION ALL SELECT 'sales.customer', COUNT(*) FROM sales.customer
UNION ALL SELECT 'sales.sales_order', COUNT(*) FROM sales.sales_order
UNION ALL SELECT 'sales.sales_order_line', COUNT(*) FROM sales.sales_order_line
UNION ALL SELECT 'sales.shipment', COUNT(*) FROM sales.shipment
UNION ALL SELECT 'fin.supplier_invoice', COUNT(*) FROM fin.supplier_invoice
UNION ALL SELECT 'fin.supplier_invoice_line', COUNT(*) FROM fin.supplier_invoice_line
UNION ALL SELECT 'fin.supplier_payment', COUNT(*) FROM fin.supplier_payment
UNION ALL SELECT 'fin.customer_invoice', COUNT(*) FROM fin.customer_invoice
UNION ALL SELECT 'fin.customer_receipt', COUNT(*) FROM fin.customer_receipt
UNION ALL SELECT 'fin.budget', COUNT(*) FROM fin.budget
UNION ALL SELECT 'fin.operating_expense', COUNT(*) FROM fin.operating_expense;
GO
