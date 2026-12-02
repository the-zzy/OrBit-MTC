/*



EXEC dbo.QMS_GetScrnCheckList

    @I_ReturnMessage = N'' , -- nvarchar(max)

    @BeginDate = '2023-10-11' , -- datetime

    @EndDate = '2023-10-11' -- datetime



*/



-- =============================================

-- Author:		<1003351>

-- Create date: <2026-7-1>

-- Description:	<退料不良统计>

-- Rev: 1.00    

-- =============================================

CREATE PROCEDURE [dbo].[QMS_GetLineMatReturnData_remote]

    @I_ReturnMessage NVARCHAR(MAX) = '' OUTPUT ,   --返回的信息,支持多语言 

	@StartDate DATETIME=NULL,

	@EndDate DATETIME=NULL 

AS

BEGIN

	

    SET NOCOUNT ON;

    SET TRANSACTION ISOLATION LEVEL READ UNCOMMITTED;



	IF ISNULL(@StartDate, '') = '' AND ISNULL(@EndDate, '') = '' 

    BEGIN

        SET @I_ReturnMessage = 'ServerMessage:查询条件不能为空!';

        RETURN -1;

    END;



    IF @StartDate > @EndDate

    BEGIN

        SET @I_ReturnMessage = 'ServerMessage:开始日期不能大于结束日期!';

        RETURN -1;

    END;



	-- 统计制程不良数据

	EXEC [10.250.9.38].TV.dbo.QMS_GetLineMatReturnData_B @I_ReturnMessage = '',     

														@StartDate = @StartDate , -- datetime    

														@EndDate = @EndDate -- datetime    

	 

    RETURN 0;

	

END;



