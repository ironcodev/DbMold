if exists (select 1 from sys.all_objects where name = 'server_version' and schema_id = schema_id('$(SchemaName)'))
	drop function $(SchemaName).server_version
go
-- =============================================
-- $(SchemaName).server_version
-- =============================================
-- returns Sql Server version info as a row.
--
create function $(SchemaName).server_version()
returns table
as
    return
    (
        with version_info as
        (
            select
                serverproperty('ProductVersion')		as [product_version],
                serverproperty('ProductLevel')			as [level]			,
                serverproperty('ProductMajorVersion')	as [major_version]	,
                serverproperty('ProductMinorVersion')	as [minor_version]	,
                serverproperty('ProductUpdateLevel')	as [update_level]	,
                serverproperty('Edition')				as [edition]		,
                SERVERPROPERTY('EditionID')				as [edition_id]		,
                SERVERPROPERTY('EngineEdition')			as [engine_edition]	,
                SERVERPROPERTY('IsLocalDB')				as [is_localdb]
        ),
        version_processed as
        (
            select
				vi.[product_version],
                isnull(vi.[major_version], PARSENAME(CAST(vi.[product_version] AS varchar(20)), 4)) AS major,
                isnull(vi.[minor_version], PARSENAME(CAST(vi.[product_version] AS varchar(20)), 3)) AS minor,
                vi.[level],
                vi.[update_level],
                vi.edition,
                vi.edition_id,
                vi.engine_edition,
                vi.is_localdb
            from version_info as vi
        ),
        version_parsed as
        (
            select
                vp.[product_version],
                case vp.major
                    when '8'  then 2000
                    when '9'  then 2005
                    when '10' then 2008
                    when '11' then 2012
                    when '12' then 2014
                    when '13' then 2016
                    when '14' then 2017
                    when '15' then 2019
                    when '16' then 2022
                    when '17' then 2025
                    else -1
                end as [version],
                vp.major,
                vp.minor,
                vp.edition,
                vp.edition_id,
                vp.is_localdb,
                vp.[level],
                vp.[update_level],
                case when cast(vp.edition as nvarchar(100)) like '%64-bit%' then 'x64' else 'x32' end as cpu_architecture,
                case vp.engine_edition
                    when 1 then 'Personal/Desktop'
                    when 2 then 'Standard'
                    when 3 then 'Enterprise'
                    when 4 then 'Express'
                    when 5 then 'SQL Database'
                    when 6 then 'Azure Synapse Analytics'
                    when 8 then 'Azure SQL Managed Instance'
                    when 9 then 'Azure SQL Edge'
                    when 11 then 'Azure Synapse serverless SQL pool'
                    when 12 then 'Microsoft Fabric SQL database'
                    else 'Unknown'
                end as engine_edition_name,
                case vp.edition_id
                    when 1804890536		then 'Enterprise'
                    when 1872460670		then 'Enterprise Edition: Core-based Licensing'
                    when 610778273		then 'Enterprise Evaluation'
                    when 284895786		then 'Business Intelligence'
                    when -2117995310	then 'Developer or Developer Enterprise'
                    when -1785266663	then 'Developer Standard'
                    when -1592396055	then 'Express'
                    when -133711905		then 'Express with Advanced Services'
                    when -1534726760	then 'Standard'
                    when 1293598313		then 'Web'
                    when 1674378470		then 'SQL Database or Azure Synapse Analytics'
                    when -1461570097	then 'Azure SQL Edge Developer'
                    when 1994083197		then 'Azure SQL Edge'
                    else 'Unknown'
                end as edition_name
            from version_processed as vp
        ),
        version_final as
        (
            select
                vp.[product_version],
                vp.[version],
                case
                    when vp.[major] = 10 and vp.[minor] = 5 then '2008 R2'
                    else cast(vp.[version] as varchar(5))
                end as [version_name],
                vp.major,
                vp.minor,
                vp.edition,
                vp.edition_id,
                vp.edition_name,
                vp.engine_edition_name,
                vp.is_localdb,
                vp.[level],
                vp.[update_level],
                vp.cpu_architecture
            from version_parsed as vp
        )
        select
            *
        from version_final
    );

GO
