from pathlib import Path
folder=Path(__file__).parent
source=Path('library/zongzhuang/_procedures/WebAPI_THKanbanFlash.sql')
sql=source.read_text(encoding='utf-8')
name='PROCEDURE dbo.WebAPI_THKanbanFlash'
assert sql.count('CREATE '+name)==1
(folder/'deploy.sql').write_text(sql.replace('CREATE '+name,'ALTER '+name),encoding='utf-8')
