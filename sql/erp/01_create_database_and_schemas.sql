-- Run in SQL Server Management Studio (SSMS) on SQL Server 2022.
-- Creates the DF_ERP database and the six operational schemas.

IF DB_ID(N'DF_ERP') IS NULL
BEGIN
    CREATE DATABASE DF_ERP;
END;
GO

USE DF_ERP;
GO

IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'ref')   EXEC(N'CREATE SCHEMA ref');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'proc')  EXEC(N'CREATE SCHEMA [proc]');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'inv')   EXEC(N'CREATE SCHEMA inv');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'mfg')   EXEC(N'CREATE SCHEMA mfg');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'sales') EXEC(N'CREATE SCHEMA sales');
IF NOT EXISTS (SELECT 1 FROM sys.schemas WHERE name = N'fin')   EXEC(N'CREATE SCHEMA fin');
GO
