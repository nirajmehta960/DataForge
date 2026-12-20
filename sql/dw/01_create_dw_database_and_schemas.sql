-- Run in SQL Server Management Studio (SSMS) on SQL Server 2022.
-- Prerequisites: DF_ERP must be created and loaded (sql\erp\01 through 05).
-- Creates the DF_DW star-schema warehouse database and schemas (dw, rpt, etl).

IF DB_ID(N'DF_DW') IS NULL
BEGIN
    CREATE DATABASE DF_DW;
END;
GO

USE DF_DW;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'dw')  EXEC(N'CREATE SCHEMA dw');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'rpt') EXEC(N'CREATE SCHEMA rpt');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'etl') EXEC(N'CREATE SCHEMA etl');
GO

-- Configurable three-way-match tolerances (KPI-PRO-11)
IF OBJECT_ID(N'etl.match_tolerance', N'U') IS NULL
BEGIN
    CREATE TABLE etl.match_tolerance (
        tolerance_id         INT            NOT NULL PRIMARY KEY,
        qty_tolerance_units  DECIMAL(18, 3) NOT NULL,
        price_tolerance_pct  DECIMAL(10, 4) NOT NULL,
        effective_note       NVARCHAR(200)  NOT NULL,
        updated_at           DATETIME2(0)   NOT NULL DEFAULT SYSDATETIME()
    );

    INSERT INTO etl.match_tolerance (tolerance_id, qty_tolerance_units, price_tolerance_pct, effective_note)
    VALUES (1, 0.000, 0.0100, N'Default: 0 units quantity tolerance, 1% price tolerance');
END;
GO

-- Lightweight load audit log
IF OBJECT_ID(N'etl.load_run', N'U') IS NULL
BEGIN
    CREATE TABLE etl.load_run (
        run_id      INT IDENTITY(1, 1) NOT NULL PRIMARY KEY,
        step_name   VARCHAR(100)       NOT NULL,
        rows_loaded INT                NOT NULL,
        ran_at      DATETIME2(0)       NOT NULL DEFAULT SYSDATETIME()
    );
END;
GO
