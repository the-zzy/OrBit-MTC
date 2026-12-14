
--**==================================================------
--****************************************************------
--**注意:元对象 Old存储过程将被覆盖，存储过程更新包括 ViewList过程的更新
--****************************************************------
--**==================================================------

-- =============================================
-- Author:      <工号>
-- Create date: 2026-05-19
-- Description: LineException 线体异常记录 - 树视图列表
-- Revision: 1.00
-- Update comment:
-- Update date:
-- =============================================
CREATE PROCEDURE [dbo].[LineExceptionTreeView]
    @I_PlugInCommand VARCHAR(5)     = '',
    @I_OrBitUserId   CHAR(12)       = '',
    @I_OrBitUserName NVARCHAR(100)  = '',
    @I_ResourceId    CHAR(12)       = '',
    @I_ResourceName  NVARCHAR(100)  = '',
    @I_FiltCondition NVARCHAR(MAX)  = '',
    @I_PKId          CHAR(12)       = '',
    @I_ParentPKId    CHAR(12)       = '',
    @I_Parameter     NVARCHAR(100)  = ''
AS
BEGIN
    BEGIN TRY
        SET NOCOUNT ON;
        SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;
        
        -- 根据主键查询单条
        IF @I_PKId <> ''
        BEGIN
            SELECT
                a.LineExceptionId AS Id,
                a.WorkcenterId,
				a.UniqueCode,
                b.WorkcenterName,
                a.LineExceptionConfigId,
                a.ExceptionStatus,
                CASE a.ExceptionStatus
                    WHEN '01' THEN N'已发布'
                    WHEN '02' THEN N'处理中'
                    WHEN '03' THEN N'完成'
                    ELSE N'未知'
                END AS ExceptionStatusName,
                a.ExceptionReason,
                a.HandleMeasure,
                a.ExceptionEndDate,
                a.CreateDate,
                a.ModifyDate
            FROM dbo.LineException a WITH(NOLOCK)
            LEFT JOIN dbo.Workcenter b WITH(NOLOCK) ON b.WorkcenterId = a.WorkcenterId
            WHERE a.LineExceptionId = @I_PKId
              AND a.IsCancel = 0;
            
            RETURN 0;
        END;
        
        -- 根据 ParentPKId（ConfigId）筛选数据
        IF @I_ParentPKId <> ''
        BEGIN
            SELECT
            a.LineExceptionId AS Id,
            a.WorkcenterId,
			a.UniqueCode,
            b.WorkcenterName,
			a.ConfigType AS 异常类型,
            a.LineExceptionConfigId,
            a.ExceptionStatus,
            CASE a.ExceptionStatus
                WHEN '01' THEN N'已发布'
                WHEN '02' THEN N'处理中'
                WHEN '03' THEN N'完成'
                ELSE N'未知'
            END AS 状态 ,
            a.ExceptionReason,
            a.HandleMeasure,
            a.ExceptionEndDate,
            a.CreateDate,
            a.ModifyDate
        FROM dbo.LineException a WITH(NOLOCK)
            LEFT JOIN dbo.Workcenter b WITH(NOLOCK) ON b.WorkcenterId = a.WorkcenterId
            WHERE a.LineExceptionConfigId = @I_ParentPKId
              AND a.IsCancel = 0
            ORDER BY 
                CASE a.ExceptionStatus
                    WHEN '01' THEN 1
                    WHEN '02' THEN 2
                    WHEN '03' THEN 3
                    ELSE 4
                END,
                a.CreateDate DESC;
            
            RETURN 0;
        END;
        
        -- 查询列表（按状态和时间排序）
        SELECT
            a.LineExceptionId AS Id,
            a.WorkcenterId,
			a.UniqueCode,
            b.WorkcenterName,
			a.ConfigType AS 异常类型,
            a.LineExceptionConfigId,
            a.ExceptionStatus,
            CASE a.ExceptionStatus
                WHEN '01' THEN N'已发布'
                WHEN '02' THEN N'处理中'
                WHEN '03' THEN N'完成'
                ELSE N'未知'
            END AS 状态 ,
            a.ExceptionReason,
            a.HandleMeasure,
            a.ExceptionEndDate,
            a.CreateDate,
            a.ModifyDate
        FROM dbo.LineException a WITH(NOLOCK)
        LEFT JOIN dbo.Workcenter b WITH(NOLOCK) ON b.WorkcenterId = a.WorkcenterId
        WHERE a.IsCancel = 0
        ORDER BY 
            CASE a.ExceptionStatus
                WHEN '01' THEN 1
                WHEN '02' THEN 2
                WHEN '03' THEN 3
                ELSE 4
            END,
            a.CreateDate DESC;
        
        RETURN 0;
    END TRY
    BEGIN CATCH
        DECLARE @ErrNum  INT            = ERROR_NUMBER();
        DECLARE @ErrLine INT            = ERROR_LINE();
        DECLARE @ErrMsg  NVARCHAR(4000) = ERROR_MESSAGE();
        
        INSERT INTO dbo.SqlProcedureIssueLog (
            ProcName, IssueType, StepCode, Message,
            ErrNumber, ErrLine, ErrMessage, OrBitUserId
        )
        VALUES (
            'LineExceptionEntryTreeView', N'SQL_EXCEPTION', N'CATCH',
            N'线体异常列表查询异常', @ErrNum, @ErrLine, @ErrMsg, @I_OrBitUserId
        );
        
        RETURN -1;
    END CATCH
END;
