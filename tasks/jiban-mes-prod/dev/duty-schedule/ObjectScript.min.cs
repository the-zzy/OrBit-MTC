using System;
using System.Windows.Forms;

namespace ScriptProj
{
    public class OrBitClass
    {
        public OrBitScript.OrBitAPI Scripter = new OrBitScript.OrBitAPI();

        public void ScriptLoad()
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] ScriptLoad 已执行 OK", false);
        }

        public void TabActive()
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] TabActive 已执行 OK", false);
        }

        public void ButtonClick(string ButtonName)
        {
            Scripter.ShowMessage("[DutySchedule最小脚本] ButtonClick=" + ButtonName, false);
        }

        public bool ButtonClickBefore(string ButtonName)
        {
            return true;
        }
    }
}
