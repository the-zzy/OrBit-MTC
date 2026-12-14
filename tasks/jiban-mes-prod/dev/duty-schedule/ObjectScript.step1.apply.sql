SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'using System;
using System.Collections.Generic;
using System.Reflection;
using System.Text;
using System.Windows.Forms;

namespace ScriptProj
{
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        // 形态与已验证可执行的 ObjectScript.probe.cs 完全一致：
        // 只用 ShowMessage / MESTxnPanel / 反射，不直接引用 Infragistics 类型，
        // 不调用 RunMethod / GetParameterDataSet / GetParameterValue / SetParameterValue。
        // 这一版要回答三件事：
        //   ① 客户端这次到底取没取到新脚本（底部有 [排班 step1] 就是取到了）
        //   ② 客户端的 OrBitAPI 到底有没有 GetParameterValue / SetParameterValue /
        //      GetParameterDataSet / RunMethod（v4 用到，没验证过）
        //   ③ 网格 DataSource 是什么类型（DataSet / DataTable / null）

        public void ScriptLoad()
        {
            Say("ScriptLoad 到达");
            Probe();
        }

        public void TabActive()
        {
            Say("TabActive 到达");
            Probe();
        }

        private void Say(string s)
        {
            try { Scripter.ShowMessage("[排班 step1] " + s, false); }
            catch (Exception) { }
        }

        private void Probe()
        {
            try
            {
                Type t = typeof(OrBitScript.OrBitAPI);
                string[] names = new string[]
                {
                    "MESTxnPanel", "ShowMessage", "GetParameterValue",
                    "SetParameterValue", "GetParameterDataSet", "RunMethod"
                };

                StringBuilder sb = new StringBuilder();
                for (int i = 0; i < names.Length; i++)
                {
                    bool ok = false;
                    MemberInfo[] mi = t.GetMember(names[i]);
                    if (mi != null && mi.Length > 0) ok = true;
                    sb.Append(names[i]).Append(ok ? "=有 " : "=无 ");
                }
                Say(sb.ToString());

                Panel p = Scripter.MESTxnPanel;
                Say("面板控件数=" + (p == null ? -1 : p.Controls.Count));

                if (p != null)
                {
                    foreach (Control c in p.Controls)
                    {
                        if (c == null) continue;
                        string tn = c.GetType().Name;
                        if (tn != "UltraGrid") continue;

                        object src = null;
                        try
                        {
                            PropertyInfo pi = c.GetType().GetProperty("DataSource");
                            if (pi != null) src = pi.GetValue(c, null);
                        }
                        catch (Exception) { }

                        string ds = (src == null ? "null" : src.GetType().Name);
                        Say("网格 " + c.Name + " 类型=" + tn + " DataSource=" + ds);
                    }
                }
            }
            catch (Exception ex)
            {
                Say("探针异常：" + ex.Message);
            }
        }
    }
}
';

IF NOT EXISTS (SELECT 1 FROM dbo.MESTxnObject WITH(NOLOCK) WHERE MESTxnObjectName = @ObjectName)
BEGIN
    RAISERROR(N'找不到事务对象 %s，未写入脚本', 16, 1, @ObjectName);
    RETURN;
END;

UPDATE dbo.MESTxnObject
SET    ObjectScript = @Script
WHERE  MESTxnObjectName = @ObjectName;

SELECT RTRIM(MESTxnObjectName) AS ObjectName,
       LEN(ISNULL(ObjectScript, N'')) AS ScriptLen
FROM dbo.MESTxnObject WITH(NOLOCK)
WHERE MESTxnObjectName = @ObjectName;
GO