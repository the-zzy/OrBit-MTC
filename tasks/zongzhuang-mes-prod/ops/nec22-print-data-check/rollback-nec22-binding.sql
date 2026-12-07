UPDATE dbo.Label
SET LabelDataSource = N'LabelDS_TVPrint_ZHONGDONG_PalletPrint'
WHERE LabelId = 'LAB100000N7O'
  AND LabelName = N'NEC显示器22寸(最新).btw'
  AND IsActivity = 1
  AND LabelDataSource = N'LabelDS_NECDisplayer22Bybtw_PalletPrint';

IF @@ROWCOUNT <> 1
    THROW 51003, N'22寸标签绑定与预期不一致，已停止回滚。', 1;
