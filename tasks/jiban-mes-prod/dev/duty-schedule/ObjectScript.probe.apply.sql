SET NOCOUNT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;

DECLARE @ObjectName NVARCHAR(200) = N'DutySchedule';
DECLARE @Script NVARCHAR(MAX) = N'using System;
using System.Collections.Generic;
using System.Reflection;
using System.Text;
using System.Windows.Forms;
using Infragistics.Win;
using Infragistics.Win.UltraWinGrid;
using ColumnStyleEnum = Infragistics.Win.UltraWinGrid.ColumnStyle;
using UltraGridActionEnum = Infragistics.Win.UltraWinGrid.UltraGridAction;

namespace ScriptProj
{
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        private static bool _done = false;

        public void ScriptLoad()
        {
            Report("ScriptLoad");
        }

        public void TabActive()
        {
            Report("TabActive");
        }

        public void ButtonClick(string ButtonName)
        {
        }

        public bool ButtonClickBefore(string ButtonName)
        {
            return true;
        }

        private void Report(string stage)
        {
            if (_done) return;
            _done = true;

            StringBuilder sb = new StringBuilder();
            sb.Append("[DutySchedule能力探测 ").Append(stage).Append("] ");

            try
            {
                sb.Append("GridAsm=").Append(typeof(UltraGrid).Assembly.GetName().Name)
                  .Append("/v").Append(typeof(UltraGrid).Assembly.GetName().Version.ToString()).Append("; ");
            }
            catch (Exception) { sb.Append("GridAsm=err; "); }

            try
            {
                string[] names = Enum.GetNames(typeof(ColumnStyleEnum));
                sb.Append("ColumnStyle(").Append(names.Length).Append(")=").Append(Join(names)).Append("; ");
            }
            catch (Exception ex) { sb.Append("ColumnStyle=err:").Append(ex.Message).Append("; "); }

            try
            {
                sb.Append("GridAsmNames=").Append(Join(GetAsmNames(typeof(UltraGrid).Assembly))).Append("; ");
            }
            catch (Exception ex) { sb.Append("AsmNames=err; "); }

            try
            {
                PropertyInfo pHeader = typeof(UltraGridColumn).GetProperty("Header");
                PropertyInfo pCaption = typeof(UltraGridColumn).GetProperty("Caption");
                sb.Append("Col.Header=").Append(pHeader == null ? "null" : pHeader.PropertyType.Name)
                  .Append("; Col.Caption=").Append(pCaption == null ? "null" : pCaption.PropertyType.Name).Append("; ");
            }
            catch (Exception) { sb.Append("ColProps=err; "); }

            try
            {
                PropertyInfo p = typeof(UltraGridOverride).GetProperty("AllowAddNew");
                sb.Append("Ov.AllowAddNew=").Append(p == null ? "null" : p.PropertyType.Name)
                  .Append("; Ov.AllowUpdate=").Append(typeof(UltraGridOverride).GetProperty("AllowUpdate") == null ? "null" : "ok")
                  .Append("; Ov.AllowDelete=").Append(typeof(UltraGridOverride).GetProperty("AllowDelete") == null ? "null" : "ok")
                  .Append("; Ov.RowSelectors=").Append(typeof(UltraGridOverride).GetProperty("RowSelectors") == null ? "null" : "ok")
                  .Append("; Ov.CellClickAction=").Append(typeof(UltraGridOverride).GetProperty("CellClickAction") == null ? "null" : "ok").Append("; ");
            }
            catch (Exception) { sb.Append("OvProps=err; "); }

            try
            {
                string[] acts = Enum.GetNames(typeof(UltraGridActionEnum));
                bool hasEnter = false;
                bool hasDrop = false;
                for (int i = 0; i < acts.Length; i++)
                {
                    if (acts[i] == "EnterEditMode") hasEnter = true;
                    if (acts[i] == "EnterEditModeAndDropdown") hasDrop = true;
                }
                sb.Append("Action.EnterEditMode=").Append(hasEnter ? "y" : "n")
                  .Append("; Action.EnterEditModeAndDropdown=").Append(hasDrop ? "y" : "n").Append("; ");
            }
            catch (Exception) { sb.Append("Action=err; "); }

            try
            {
                sb.Append("ValueList=").Append(typeof(ValueList).FullName)
                  .Append("; VLI.Add=").Append(typeof(ValueListItemsCollection).GetMethod("Add") == null ? "null" : "ok").Append("; ");
            }
            catch (Exception) { sb.Append("ValueList=err; "); }

            try
            {
                Type t = Type.GetType("Infragistics.Win.UltraWinGrid.UltraGrid, Infragistics2.Win.v9.1", false);
                sb.Append("v9.1=").Append(t == null ? "null" : "found").Append("; ");
            }
            catch (Exception) { sb.Append("v9.1=err; "); }

            Scripter.ShowMessage(sb.ToString(), false);
        }

        private string Join(string[] arr)
        {
            if (arr == null || arr.Length == 0) return "";
            string s = "";
            for (int i = 0; i < arr.Length; i++)
            {
                if (i > 0) s += ",";
                s += arr[i];
            }
            return s;
        }

        private string Join(AssemblyName[] arr)
        {
            if (arr == null || arr.Length == 0) return "";
            string s = "";
            for (int i = 0; i < arr.Length; i++)
            {
                if (i > 0) s += ",";
                s += arr[i].Name;
            }
            return s;
        }

        private AssemblyName[] GetAsmNames(Assembly asm)
        {
            try
            {
                return asm.GetReferencedAssemblies();
            }
            catch (Exception)
            {
                return new AssemblyName[0];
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