SELECT A.MOName AS workOrder, COUNT_BIG(*) AS oversizedSegments,
       MAX(Bad.positionBytes) AS maxPositionBytes
FROM (
    SELECT X.BOMId, DATALENGTH(CONVERT(varchar(max), RTRIM(y.value))) AS positionBytes
    FROM dbo.BOMItem X
    CROSS APPLY STRING_SPLIT(X.LTEXT, ',') y
    WHERE DATALENGTH(CONVERT(varchar(max), RTRIM(y.value))) > 50
) Bad
JOIN dbo.BOM D ON D.BOMId = Bad.BOMId
JOIN dbo.BOMRoot C ON C.BOMRootId = D.BOMRootId
JOIN dbo.Product B ON B.prdname = C.BOMName
JOIN dbo.MO A ON A.ProductId = B.ProductId AND A.FactoryId = C.FactoryId
WHERE A.MOName = '00' + RIGHT(A.MOName, 10)
GROUP BY A.MOName
ORDER BY A.MOName
