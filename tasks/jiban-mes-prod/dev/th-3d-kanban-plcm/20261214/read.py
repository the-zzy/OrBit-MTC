from pathlib import Path
import sys,pymssql
sys.path.insert(0,'scripts')
from secret_env import load_env
cfg=load_env('jiban-mes-prod')
assert cfg['DB_HOST']=='172.16.9.111'
with pymssql.connect(server=cfg['DB_HOST'],port=int(cfg.get('DB_PORT',1433)),user=cfg['DB_USER'],password=cfg['DB_PASSWORD'],database='OrBitXIZC',charset='UTF-8',autocommit=True,login_timeout=5,timeout=10) as conn:
 c=conn.cursor()
 c.execute("SELECT name,modify_date,OBJECT_DEFINITION(object_id) FROM sys.procedures WHERE schema_id=SCHEMA_ID('dbo') AND name IN ('WebAPI_THKanbanFlash','WebAPI_THKanbanAll')")
 for name,dt,s in c.fetchall():
  print(name,dt,len(s))
  (Path(__file__).parent/(name+'.before.sql')).write_bytes(s.encode('utf8'))
