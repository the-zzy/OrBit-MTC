SELECT CONVERT(varchar(19), GETDATE(), 126) AS captured_at,
       w.WorkflowId AS workflow_id, r.WorkflowRootId AS root_id,
       r.WorkflowName AS workflow_name, w.WorkflowRevision AS revision,
       w.WorkflowType AS workflow_type, w.IsActivity AS is_active,
       w.IsMetadataflow AS is_collaboration, ISNULL(r.istestflow, 0) AS is_test,
       w.IsDefaultWorkflow AS version_default_flag, r.DefaultWorkflowId AS root_default_id,
       ISNULL(s.step_count, 0) AS step_count, ISNULL(p.path_count, 0) AS path_count
FROM dbo.WorkflowRoot AS r
FULL OUTER JOIN dbo.Workflow AS w ON w.WorkflowRootId = r.WorkflowRootId
LEFT JOIN (
    SELECT WorkflowId, COUNT_BIG(*) AS step_count FROM dbo.WorkflowStep GROUP BY WorkflowId
) AS s ON s.WorkflowId = w.WorkflowId
LEFT JOIN (
    SELECT WorkflowId, COUNT_BIG(*) AS path_count FROM dbo.WorkflowPath GROUP BY WorkflowId
) AS p ON p.WorkflowId = w.WorkflowId
ORDER BY r.WorkflowName, w.WorkflowRevision
OPTION (MAXDOP 1);
