"""验证：新增的 PLC→插件明细表逻辑不影响 PLC 采集主流程。

检查项：
1. dbo.APIBP_PLCEnvPull 是否产生结果集（产生的话会污染 Interface_PLC_ValueSetAndGet 的输出）
2. dbo.Interface_PLC_ValueSetAndGet 的 @TypeId='2' 分支实跑（JSONStr='[]'，不写入任何 PLC 读数）：
   返回码、返回消息、结果集个数、锁是否正常释放
3. @TypeId='2' 分支新增段是否只影响 PLC 台账设备（未登记 PLC 时整段跳过）

运行：.venv/Scripts/python.exe -I -X utf8 verify-plc-isolation.py
"""
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[4]
sys.path.insert(0, str(ROOT / 'scripts'))
from secret_env import load_env  # noqa: E402
import pymssql  # noqa: E402


def catalog(name):
    d = {}
    for line in (ROOT / 'db' / 'catalog' / name).read_text(encoding='utf-8').splitlines():
        line = line.strip()
        if '=' in line and not line.startswith('#'):
            k, v = line.split('=', 1)
            d[k.strip()] = v.strip().strip("'\"")
    return d


def connect(env_name):
    cfg = load_env(env_name)
    cat = catalog(env_name)
    return pymssql.connect(server=cfg.get('DB_HOST') or cat['HOST'],
                           port=int(cfg.get('DB_PORT') or 1433),
                           user=cfg.get('DB_USER', ''),
                           password=cfg.get('DB_PASSWORD', ''),
                           database=cat['DB'],
                           as_dict=True, login_timeout=10, timeout=120)


conn = connect('zongzhuang-mes-prod')
cur = conn.cursor()

# --- 1. APIBP_PLCEnvPull 的结果集个数 ---
cur.execute("""
DECLARE @msg NVARCHAR(MAX)=N'';
DECLARE @rc INT;
DECLARE @et DATETIME = GETDATE();
EXEC @rc = dbo.APIBP_PLCEnvPull @I_EndTime=@et, @I_HistoryMode=0,
     @I_DeviceList=N'3007667,SZ4F1M,SZ4F8-1M,SZ5F1M,SZ5F7M', @I_ReturnMessage=@msg OUTPUT;
SELECT @rc AS Rc, @msg AS Msg;
""")
sets = 0
while True:
    if cur.description:
        sets += 1
        for r in cur.fetchall():
            print('  结果集内容:', r)
    if not cur.nextset():
        break
print(f'[1] APIBP_PLCEnvPull 对外产生结果集个数 = {sets}（应为 1，且只含 Rc/Msg 两列）')

# --- 2. Interface_PLC_ValueSetAndGet @TypeId='2' 实跑（空 JSON，不写 PLC 读数） ---
cur.execute("""
DECLARE @msg NVARCHAR(MAX)=N'';
DECLARE @rc INT;
EXEC @rc = dbo.Interface_PLC_ValueSetAndGet
     @I_ReturnMessage=@msg OUTPUT,
     @ItemId='PLCCONVTST',
     @ItemName=N'PLC采集主流程隔离验证',
     @JSONStr=N'[]',
     @IsSingle=0,
     @ItemValue=N'',
     @TypeId='2',
     @EquipmentNumber=N'',
     @Moname=N'';
SELECT @rc AS Rc, @msg AS Msg;
""")
sets = 0
while True:
    if cur.description:
        sets += 1
        for r in cur.fetchall():
            print('  结果集内容:', r)
    if not cur.nextset():
        break
print(f'[2] Interface @TypeId=2 结果集个数 = {sets}（发布前应为 1：Rc/Msg）')

conn.commit()

# --- 3. 锁是否正常释放 + 新增段是否留下异常日志 ---
cur.execute("""SELECT COUNT(*) AS LockRows FROM dbo.SystemMethodLock
               WHERE MethodName = N'PLC数据上传解析锁'""")
print('[3] 残留 PLC 数据上传解析锁行数:', cur.fetchone()['LockRows'], '（应为 0）')

cur.execute("""SELECT TOP 5 ProcName, StepCode, LEFT(ErrMessage, 120) AS ErrMessage, CreateDate
               FROM dbo.SqlProcedureIssueLog
               WHERE ProcName = N'Interface_PLC_ValueSetAndGet'
               ORDER BY SqlProcedureIssueLogId DESC""")
rows = cur.fetchall()
print('    Interface 最近异常日志条数:', len(rows))
for r in rows:
    print('    ', r)

cur.execute("""SELECT COUNT(*) AS PlcRows FROM dbo.TemperatureDeviceData WHERE ClientId='PLC'""")
print('[4] 明细表 ClientId=PLC 行数:', cur.fetchone()['PlcRows'], '（本次验证不应新增）')
conn.close()
